# Contribute as a Worker

This experimental controller is separate from personal save processing. It
downloads the official upstream PS5 release v1.7.5 only when the user consents
to launch, verifies its published byte size and SHA-256, and sends it to the
configured JB PS5 on the same private subnet via port 9021. No payload is
bundled or modified, and no iOS account key or save archive is transmitted
by the controller. The worker uses its own existing console config or its
upstream defaults, including its own worker identifier. The user must confirm
GarlicSaves configuration and stop any existing worker. The app cannot inspect
the console's config, and does not configure the worker automatically.

The official v1.7.5 source starts its own polling loop and a configurable
TCP kill switch (default 8088). The default connection uses HTTP; the worker
does not expose authenticated identity, job status, or a graceful shutdown
API. The app only supports the default kill port. Port checks do not establish
server registration. The stop command is an emergency SIGKILL, not a drain;
it is sent only after explicit confirmation for an app-delivered session.
Use a trusted private network and prefer stopping after work finishes via
console controls. Closing or uninstalling iOS does not stop the worker.

Before sending bytes the controller checks that the personal helper ports and
default kill port refuse connections. It rejects unknown/timeout states, not
just occupied ports. These checks cannot detect a worker on a custom port or
guarantee that no other device races deployment. The user is responsible
for verifying the console and current processes. A persisted launch receipt
blocks repeat deployment, personal helper configuration and local processing
and transfers to the recorded console until the user confirms actual stop or
console reboot. Remote processing and transfers to a distinct console remain
available. No automatic launch, automatic kill or silent backend switching.

Test with an owned disposable JB console and backups. Verify consent cancel
does not launch; invalid release checksum refuses delivery; occupied ports
block launch; interrupted delivery retains receipt; app relaunch preserves
the receipt; personal operations are blocked while the receipt exists; server
registration is verified independently through official contribution tools;
closing the app does not stop the console worker; stop after jobs finish,
then confirm actual shutdown. Test both Sony discovery and direct-IP selection.
The upstream contribution page could not be read during implementation, so
server registration/eligibility requirements still need confirmation. Native
hardware tests and the official worker's firmware compatibility are not
established by this integration.

Volunteer Worker Logs are available from the contribution settings page. The
app retains up to 500 redacted local entries across restarts, separately from
personal worker/activity logs, with copy, share and clear controls. Download,
size/digest/ELF validation, console preflight, transmission completion, port
checks, errors and shutdown requests are recorded. Transmission completion
is not a loader acknowledgement, startup confirmation or server acceptance;
no job-status API is added and the official payload is unchanged.

The contribution screen links to JB PS5 selection and a local configuration draft. Copy or export the credential-free settings snippet for /data/garlic/config.ini and merge it into a backed-up existing config while the worker is stopped. Keep workerKey and other settings. The server, HTTP mode and emergency stop port use the official defaults. The draft supports polling every 60 to 600 seconds and 1 to 8 HTTP workers (default 1). The app cannot apply or verify configuration. Export requires acknowledgement and every launch still requires fresh contribution consent.

Experimental FTP configuration is opt-in. It connects only to the selected private-subnet PS5, with explicit consent and all supported worker ports checked free. It uses anonymous FTP on the user-selected port (default draft 2121), binary passive transfers, and the existing config.ini only. It refuses missing, oversized, ambiguous or unsupported configuration and preserves the existing worker key. Changes affect polling and HTTP concurrency only. It uploads and verifies a uniquely named backup and staging file, checks the original again, requests rename replacement without deleting the original, then verifies read-back. No worker is started. If the server rejects replacement or the final state is uncertain, inspect the PS5 and retained backup manually. FTP is unencrypted and must never be exposed publicly. FTP server compatibility and device testing are pending.
