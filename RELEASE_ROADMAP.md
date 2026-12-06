# GarlicTransfer iOS release roadmap

Candidate branch `release/public-candidate` starts at `3f67731` (`0.4.151`). The supplied audits reviewed `10939fb`. The only intervening change adds `AGENTS.md`. Sources are the Claude partial audit (`Pasted markdown.md`), the GT-001–GT-008 audit from the GitHub Audit Prompt discussion, and the follow-up save-integrity review from that discussion. The latter two are available here as discussion summaries.

## Release blockers in fix order

| Priority | Finding | Verification and next action |
| --- | --- | --- |
| P0.1 | Single-save result validation | Confirmed. `GarlicTransferApp.completeQueueItem` and `completeQueueFile` commit single results before validation. Validate the local and remote staged results before replacing output or setting `done`. Keep accepted remote jobs recoverable. |
| P0.2 | Processed restore destination account | Confirmed. `prepareUploadLibrary` takes the original-catalogue route without passing the known account to `UploadLibrary.prepare`. Require a match with the current destination catalogue for processed saves. |
| P0.3 | Encrypted restore image validation | Confirmed. `SaveOwner.encryptedImage` checks ZIP structure and CRC. Both processed restore routes use it without checking the PS5 image header. Previously completed items also need this check. |
| P0.4 | Downloaded-original checksum before processing | Partially resolved. `UploadLibrary.prepare` hashes staged unchanged originals and `NativeUpload` rechecks prepared files. `queueDownloaded` and the direct downloaded-original handoff still accept a same-length change. Verify the copied bytes against the stored SHA-256 before enqueueing. |
| P0.5 | Upload deadline (B2) | Confirmed. `NativeUpload.run` gives setup, command and payload operations one 900-second deadline. Separate setup time from payload idle time and verify interruption handling on PS5. |
| P1.1 | Download deadline (B1) | Confirmed. `NativeDownload.download` shares a 900-second deadline for the entire entry. Apply an idle limit to progressing payloads. |
| P1.2 | Remote result size and timeouts (GT-002, B3) | Confirmed. `WorkerClient.finishToFile` stages unbounded downloads before parsing, and its session and `UpdateIPADownload` have a 180-second resource cap. Bound bytes during result transfer, then distinguish idle time from the resource cap. Preserve the accepted-job retry behavior. |
| P1.3 | Size-limit mismatch | Confirmed at the processing-to-restore boundary. Remote processing and ZIP validation can reach 128 MiB while processed restore caps each image at 80 MiB. Treat the 512 MiB native entry cap as a separate transport limit. Confirm supported image sizes before aligning the handoff. |
| P1.4 | Credential redaction (GT-001) | Partial mitigation. Activity logs replace known secrets, but `PrivacyText` does not cover a full authorization value with a scheme and token. Trace each log and diagnostic sink and add redaction regressions. |
| P1.5 | Public IPA metadata (GT-005) | Partially resolved. The Actions artifact path validates expected version and build and release IPA delivery checks size and digest. `validateRawUpdateIPA` accepts app-shaped ZIP entries without validating the plist and executable contents. Verify those fields against release metadata. |
| P1.6 | Retry delay (GT-007) | Partially resolved. Known-job retries check the polling deadline and submission cooldown avoids long sleeps. `RetryPolicy.delay` still accepts unbounded numeric and date values, and other callers consume them differently. Bound wait or surface cooldown without retrying a submission early. |

## Hardware checks and follow-up findings

| Source | Current evidence and disposition |
| --- | --- |
| P1, P2, P3, P4 | Inspect on-device scheduling and lock behavior. Socket polling blocks cooperative tasks, upload staging uses complete protection, credentials use unlocked-only Keychain access, and lease expiry hops through a task. Reproduce on a supported iPhone or iPad before changing scheduler or storage policy. |
| B4, B5, P6, P7 | Typed clean EOF, authenticated padding checks, channel echo behavior and region-capture failures affect protocol handling. The upload close path compares error text. Confirm protocol expectations and hardware behavior before changes. |
| S1–S6 | Release updates rely on GitHub release metadata and digest, with no independently pinned signing key. Client publishing access, manual local-helper identity, build pinning, document sharing and third-party cover requests are hardening or product decisions. Preserve intentional compatibility and document tradeoffs separately. |
| GT-003, GT-006, P5 | `LANDiscovery` still sleeps 4 ms per target and has no cancellation checks in its scan loops. The preferred-IP path already returns early. Full scan tuning and Ethernet support follow transfer safety. |
| GT-004, performance notes | Disk extraction already streams with bounded CRC. In-memory ZIP paths, local-worker assembly and upload buffers still allocate large copies. Defer CRC, copy and scan optimization until transfer safety is established. |
| GT-008, maintainability and enhancements | Core Swift and Python CI tests exist. `project.yml` has no iOS test target. Defer restructuring, naming, linting, resumable transfers, background URLSession and transport migrations. Add targeted core tests for release fixes. |

## Release checklist

- [ ] Targeted regressions and existing automated checks pass.
- [ ] Candidate compiles with the supported Xcode/iOS toolchain.
- [ ] Physical PS5 and iOS checks cover disposable saves, checksum failures, wrong accounts, cancellation, interrupted and slow transfers, and in-game verification.
- [ ] Install and verify the exact candidate IPA, including the public update path.
- [ ] Obtain explicit approval before merging or publishing.

## Fix log

Resume at the first open blocker in the table. Record the verification and remaining release gates with each fix.
