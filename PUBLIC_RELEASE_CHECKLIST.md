# Stable public release checklist

Target: stable 0.4.23. No public promotion has been approved by this checklist. Historical audit and hardware evidence applies to the identified builds, not automatically to the final prepared IPA.

This is the standalone iOS distribution repository. The initial upstream iOS contribution was merged in [GarlicTransfer PR #70](https://github.com/earthonion/GarlicTransfer/pull/70) on December 6, 2026. Latest standalone synchronization is separate. Historical private development data and builds must not be copied into the public project.

## Public source gate

- [x] Clean source-only migration to a new repository, without the old development commit history, tags or releases.
- [x] Remove obsolete databases and block database and credential files from the build source and IPA.
- [x] Review current text files using targeted credential and personal-data pattern checks.
- [x] Inspect bundled image metadata, font attribution and embedded ZIP test fixtures.
- [x] Replace realistic account and job identifier examples with explicitly synthetic values.
- [x] Preserve the GPL-3.0 license, upstream source attribution and third-party notices.
- [x] Exclude bundled game cover artwork files and third-party EBT logo artwork from default builds.
- [ ] Review rights for the bundled game-cover URL index and opt-in runtime artwork requests before official upstream distribution. The build can exclude the index with ENABLE_GAME_COVER_INDEX=false.
- [x] Use pinned GitHub Actions, minimal job permissions and gated, exact-artifact public promotion.
- [ ] Verify that all public commit author and committer identities are intentional. Review the history of replaced examples and sanitize any private identifiers before making the repository public.
- [x] Run a dedicated secret scanner against the full reachable history. See the December 7 [security audit](SECURITY_AUDIT.md) for the fresh redacted reachable-history scan.
- [ ] Confirm remaining branding permissions with the upstream maintainer, including origin and redistribution rights for Angel Garlic and Enhanced Garlic artwork.
- [ ] Configure branch protection before promotion. December 8 GitHub checks confirmed both main and RC report `protected: false` and the repository rulesets list is empty. Verify private vulnerability reporting, environment approvals and repository secrets separately. Keep the private development archive separate.
- [x] Initial upstream PR #70 merged. Latest standalone synchronization and any additional branding/distribution permissions remain separate.
- [x] December 8 distribution preflight: release list empty, `v0.4.23` tag absent, `promote-public.yml` workflow active. This does not establish owner gate state or live promotion authorization. Recheck at publication.

## Binary release gate

- [x] RC run 414 on `fc648f4c32c1c868e02f653542f2526566c110b1` passed the Swift core, localization, IPA validation, renamed personal-helper and native iOS build steps. See [CI](https://github.com/jxz4y/GarlicTransfer-iOS/actions/runs/48202954778) and [candidate artifact](https://github.com/jxz4y/GarlicTransfer-iOS/actions/runs/48202954778/artifacts/16237925242). Stable preparation, source generation and promotion were skipped. This is not the final schema-2 prepared IPA.
- [x] Maintainer reported that everything tested on the latest candidate worked on December 8, 2026. The specific device, firmware, operations and edge cases were not enumerated. Retain this evidence and avoid repeating unchanged successful workflows unnecessarily.
- [ ] Record the exact stable preparation run, raw IPA SHA-256, source commit and focused hardware sign-off. Verify the rebuilt personal helper on hardware if exposed in the release, or restrict it appropriately. Preserve corresponding modified source and build instructions.
- [ ] Resolve final public IPA filename policy before preparation. Current promotion requires a build-specific asset name; a version-only name requires coordinated workflow/updater/source validation.

- [x] Successful Swift core tests and native iOS build on clean candidate source `6268da7`. See [native CI](https://github.com/jxz4y/GarlicTransfer-iOS/actions/runs/47766629394) and [validated 0.4.23 build 446](https://github.com/jxz4y/GarlicTransfer-iOS/actions/runs/47766629394/artifacts/16036716619).
- [x] Physical testing confirmed an Ethernet-connected PS5 with an iPhone on Wi-Fi.
- [ ] USB-C Ethernet on iPhone and iPad remains untested. Validate device-side Ethernet separately before claiming support.
- [ ] On the exact candidate IPA, verify the “Locating PS5…” heading and the Upload Saves waiting label and spinner.
- [ ] Test clean installation, data-preserving upgrades, pairing, downloads, decrypt, encrypt, resign, supported uploads, destination selection, group deletion, interrupted queue recovery and actual supporter status using disposable backups.
- [ ] Run the GarlicSaves review checks in [the roadmap](RELEASE_ROADMAP.md#independent-review-of-the-garlicsaves-follow-up) on the exact IPA. Verify confirmed revocation stops hosted processing, clears affected local job records while retaining saved inputs and results, and permits fresh authorization for new jobs. Verify timed-out result and queue checkpoint recovery with valid credentials. Cross-installation job recovery is not a release gate.
- [ ] Recheck the [build 357 device findings](RELEASE_ROADMAP.md#physical-testing-follow-up-for-0423-build-357) on the exact candidate IPA. Cover resign grouping and batch controls, hosted progress and Privacy Mode, default batch encryption with developer access off, and both upload confirmations.
- [x] Experimental helper host tests passed locally. The matching source cross-compiled with the pinned SDK in [native helper CI](https://github.com/jxz4y/GarlicTransfer-iOS/actions/runs/47683044852/job/146188259311).
- [ ] Verify variable-size original CoW on hardware using a separate opt-in build and disposable backups. Include growth, shrink, capacity rejection and in-game loading.
- [ ] Verify that transferred saves work in-game. Local JB Worker, ReRegion and LiveContainer remain experimental or require additional testing.
- [ ] Verify anonymous public update checks, IPA checksum validation and signer handoffs. Resolve the independent update signature and enforcement decision in [the security audit](SECURITY_AUDIT.md).
- [ ] Publish the exact tested, ad-hoc signed stable IPA, SHA-256 checksum and stable sideload sources from the reviewed source commit after explicit digest approval.

GitHub Actions builds candidate IPAs without publishing. Live promotion stays disabled until explicitly approved and requires a separate main-branch dispatch confirming the exact prepared IPA digest.

Source publication and a verified binary release are separate milestones. The candidate has passed native CI. Physical hardware validation and release approval remain open.

## Non-blocking experimental follow-up

- [ ] Cross-installation accepted-job recovery would require upstream support. No recovery or remote cancellation is promised after revocation.

## Legal, privacy and accessibility release gate

- [x] Client privacy policy, terms of use, security reporting guidance and third-party notices available in the candidate source and bundled legal screen.
- [x] Explain optional external payments, refund/provider responsibility and local versus server deletion; do not guarantee queue speed or unlimited service.
- [ ] Maintainer review and approval of policy text, intended audience, contact/private reporting route, actual jurisdictions and consumer/privacy obligations. Obtain legal review where needed. Do not claim compliance certification.
- [ ] Verify current GarlicSaves checkout pricing, renewal, cancellation and refund policy against displayed copy; verify all service links.
- [x] Compare the client data flows, credential stores and retention paths with the bundled privacy policy. See [SECURITY_AUDIT.md](SECURITY_AUDIT.md).
- [ ] Confirm live removal and revocation behavior, interrupted jobs and the private deletion-request route before public distribution.
- [ ] Verify native screens and external web views for cookies/tracking and consent requirements; no blanket native cookie banner assumed necessary. Review issue-draft consent and optional cover requests.
- [ ] Assess children's privacy applicability, including actual audience and third-party collection; implement required protections if applicable. No unnecessary birth-date collection added. See FTC COPPA guidance: https://www.ftc.gov/business-guidance/resources/complying-coppa-frequently-asked-questions.
- [ ] Audit all SDKs, native helper dependencies, generated IPA resources and privacy-sensitive APIs. Review Apple privacy manifest requirements for any intended distribution channel; do not invent required-reason declarations.
- [ ] Complete physical accessibility verification using [ACCESSIBILITY_AUDIT.md](ACCESSIBILITY_AUDIT.md). Test VoiceOver focus order, labels and selected values, Voice Control, Full Keyboard Access on iPad, large Dynamic Type, Increase Contrast, Differentiate Without Color, Reduce Motion, hit targets and custom skin contrast. Test critical pairing, selection, destructive confirmations, processing, update and legal paths. See https://developer.apple.com/documentation/accessibility/performing-accessibility-testing-for-your-app.
- [ ] Review README/app claims and disclosures (firmware, save compatibility, rates, signer support). Verify no misleading price or renewal messaging, forced donations, fake reviews or unexpected marketing messages. If marketing email is introduced, review consent and opt-out rules first.
- [ ] Finish game-cover URL/artwork and upstream branding review. Confirm font notices and exact corresponding source for each distributed IPA and helper, including build scripts and source SHA for same-tag replacement (GPL-3.0 section 6).
- [ ] Confirm a private security/privacy contact route and maintainer-approved public contact details. Test links on exact release IPA.
- [ ] Keep live promotion disabled until the legal/privacy/accessibility review and other release gates are approved. Candidate documentation is not legal clearance.

### Large save archive follow-up
- [ ] Verify the 1 GiB client-side hosted archive ceiling with a disposable large save batch, live server acceptance, result verification, low disk space and cancellation on supported hardware. Preserve the separate native image and local worker limits.
