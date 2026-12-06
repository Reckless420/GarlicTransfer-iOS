#!/usr/bin/env python3
"""Read-only planning of a same-tag release and README changelog."""
import base64
import json
import os
import re
import subprocess
from pathlib import Path

VERSION = re.compile(r"(?:0|[1-9][0-9]*)\.(?:0|[1-9][0-9]*)\.(?:0|[1-9][0-9]*)")
START = "<!-- garlic-release-history:start -->"
END = "<!-- garlic-release-history:end -->"
ENTRY = re.compile(r"^### Build ([1-9][0-9]*)(?: [-—] Initial release)?$", re.M)

def gh(path):
    result = subprocess.run(["gh", "api", path], capture_output=True, text=True, check=True, timeout=30)
    return json.loads(result.stdout)

def validate(version, build, notes):
    if not VERSION.fullmatch(version) or len(version) > 29 or not re.fullmatch(r"[1-9][0-9]{2,8}", build) or int(build) < 108:
        raise ValueError("Invalid version or build number")
    if len(notes.encode()) > 4000 or "<!--" in notes or "-->" in notes:
        raise ValueError("Invalid release notes")

def bullets(notes):
    lines = []
    for line in notes.splitlines():
        line = re.sub(r"^\s*[-*]\s+", "", line).strip()
        if line:
            # Treat notes as plain text, not structural Markdown or HTML.
            line = line.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;").replace("[", r"\[").replace("]", r"\]")
            lines.append("- " + line)
    return "\n".join(lines) or "- Maintenance and stability improvements."

def history(version, build, notes, previous=""):
    entries = list(ENTRY.finditer(previous))
    if previous.strip() and not entries:
        raise ValueError("Existing release description is not managed; review manually")
    if entries and int(build) <= max(int(x.group(1)) for x in entries):
        raise ValueError("Build must increase within the selected version")
    tail = previous[entries[0].start():].strip() if entries else ""
    tail = tail.replace(" — Initial release", " - Initial release")
    suffix = "" if entries else " - Initial release"
    return f"## v{version}\nLatest build: {build}\n\n### Build {build}{suffix}\n{bullets(notes)}" + ("\n\n" + tail if tail else "")

def simulate_history(version, build, notes):
    """Three synthetic builds, with the same formatter used for real history."""
    n = int(build)
    if n < 110:
        raise ValueError("Multi-build preview requires build 110 or higher")
    first = history(version, str(n - 2), "Sample: Initial release")
    second = history(version, str(n - 1), "Sample: Improved save grouping", first)
    return history(version, build, notes or "Sample: Updated queue display", second)

def readme_with_history(readme, version, text):
    if readme.count(START) != readme.count(END) or readme.count(START) > 1:
        raise ValueError("Malformed README history markers")
    if START not in readme:
        return readme.rstrip() + f"\n\n## Release History\n\n{START}\n{text}\n{END}\n"
    prefix, block = readme.split(START)
    previous, suffix = block.split(END)
    if not previous.startswith("\n"):
        raise ValueError("Malformed history")
    # Version sections are isolated from build headings; retain other versions.
    sections = re.split(r"(?m)(?=^## v[0-9]+\.[0-9]+\.[0-9]+$)", previous.strip())
    retained = [s.strip() for s in sections if s.strip() and not s.startswith(f"## v{version}\n")]
    return prefix + START + "\n" + "\n\n".join([text] + retained) + "\n" + END + suffix

def main():
    version = os.environ.get("PUBLISH_VERSION", "")
    build = os.environ.get("PUBLISH_BUILD", "")
    notes = os.environ.get("RELEASE_NOTES", "")
    kind = os.environ["RELEASE_TYPE"]
    if kind not in ("stable", "prerelease"):
        raise ValueError("Invalid release type")
    validate(version, build, notes)
    repo = os.environ["GITHUB_REPOSITORY"]
    sha = os.environ["GITHUB_SHA"]
    if not re.fullmatch(r"[a-f0-9]{40}", sha):
        raise ValueError("Invalid source commit")
    releases = gh(f"repos/{repo}/releases?per_page=100")
    if len(releases) == 100:
        raise ValueError("Release history exceeds preview limit; review manually")
    tag = f"v{version}"
    if kind == "prerelease":
        refs = gh(f"repos/{repo}/git/matching-refs/tags/{tag}-beta.")
        used = [int(m.group(1)) for r in refs if (m := re.fullmatch(re.escape("refs/tags/" + tag) + r"-beta\.([1-9][0-9]*)", r["ref"]))]
        tag += "-beta." + str(max(used, default=0) + 1)
    current = next((r for r in releases if r["tag_name"] == tag), None)
    if current:
        if current.get("immutable") or current.get("draft") or bool(current.get("prerelease")) != (kind == "prerelease"):
            raise ValueError("Existing release is immutable, draft or of a different type")
        for asset in current.get("assets", []):
            match = re.fullmatch(r"SHA-256 checksum \(build ([1-9][0-9]*), run [1-9][0-9]*\)", asset.get("label") or "")
            if match and int(build) <= int(match.group(1)):
                raise ValueError("Build must increase within the selected version")
    previous = (current or {}).get("body") or ""
    simulated = os.environ.get("PREVIEW_MULTIPLE_BUILDS") == "true"
    if simulated and (current or kind != "stable"):
        raise ValueError("Multi-build simulation requires an unused stable tag; no releases are modified")
    if not notes.strip() and not simulated:
        # Use the previous published source marker when available; initial
        # preview uses recent source commits, never guesses implementation details.
        previous_sha = re.search(r"<!-- garlic-source:([a-f0-9]{40}) -->", previous)
        if previous_sha:
            comparison = gh(f"repos/{repo}/compare/{previous_sha.group(1)}...{sha}")
            if comparison.get("status") not in ("ahead", "identical") or comparison.get("total_commits", 0) > len(comparison.get("commits", [])):
                raise ValueError("Incomplete or divergent commit comparison; supply custom notes")
            commits = comparison["commits"]
        else:
            commits = gh(f"repos/{repo}/commits?sha={sha}&per_page=20")
        messages = [c["commit"]["message"].splitlines()[0] for c in commits]
        notes = "\n".join(m for m in messages if not re.search(r"^(docs|ci|chore|merge|test|build)(?:[(: ]|$)|\[skip ci\]", m, re.I))
    # Only history content is rendered. Source markers are metadata for future comparisons.
    previous = re.sub(r"(?m)^<!-- garlic-source:[a-f0-9]{40} -->\n?", "", previous)
    description = simulate_history(version, build, notes) if simulated else history(version, build, notes, previous)
    description += f"\n\n<!-- garlic-source:{sha} -->\n"
    readme = gh(f"repos/{repo}/contents/README.md?ref=main")
    original = base64.b64decode(readme["content"]).decode("utf-8")
    updated = readme_with_history(original, version, description) if os.environ.get("UPDATE_README") == "true" else original
    name = f"GarlicTransfer-iOS-{version}-b{build}.ipa"
    out = Path("publishing-preview")
    out.mkdir(exist_ok=True)
    (out / "release-description.md").write_text(description, encoding="utf-8")
    (out / "README.md").write_text(updated, encoding="utf-8")
    summary = f"# Read-only publishing preview\n\nTag: {tag}\n\nSource: {sha}\n\nPlanned assets: {name}, {name}.sha256\n\nNo release, tag, asset or README was modified.\n\n" + description
    if simulated:
        summary = summary.replace("# Read-only publishing preview\n", "# Read-only publishing preview\n\n**Simulation: older builds are fictional examples.**\n", 1)
    (out / "summary.md").write_text(summary, encoding="utf-8")
    with open(os.environ["GITHUB_STEP_SUMMARY"], "a", encoding="utf-8") as f:
        f.write(summary)

if __name__ == "__main__":
    try:
        main()
    except (ValueError, OSError, KeyError, subprocess.SubprocessError) as exc:
        raise SystemExit("Publishing preview failed; review inputs and release history. No changes were published.") from exc
