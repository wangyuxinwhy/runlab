# Changelog

All notable public changes to RunLab are documented here.

## [0.2.1] - 2026-12-02

### Added

- The public SQL `runs` Relation now projects nine diagnostic fact columns directly from persisted completion records: `primary_signal`, `primary_create_status`, `primary_start_status`, `engine_error_kind`, `engine_error_path`, `engine_error_reason`, `error_count`, `first_error_stage`, and `first_error_message`.
- `runlab query run` now automatically reads bounded UTF-8 SQL from piped stdin when positional `SQL`, `--file`, and `--stdin` are all omitted, while keeping explicit `--stdin` support and failing immediately with an `invalid_input` usage hint when stdin is a terminal.

### Fixed

- `NativeEngine` OverlayFS snapshot unmounts now retry transient `EBUSY` errors with bounded backoff on the explicit `OverlayMount::unmount` path to tolerate brief host scanner inspection of newly materialized layers, while keeping `Drop` non-blocking.

### Compatibility

- The Run Protocol, database schema (version 6), existing public SQL columns, and macOS Managed VM protocol remain unchanged and backward compatible with 0.2.0.

## [0.2.0] - 2026-08-30

### Added

- macOS Managed VMs now support declarative, read-only VirtioFS shares through `vm config get`, `vm config check`, and `vm config apply`.
- Share checks derive stable Guest paths under `/mnt/runlab-shares/<name>`, detect case-insensitive Host filesystems, and verify active mounts as read-only VirtioFS.

### Changed

- The managed Lima profile now disables plain mode while continuing to pin containerd, additional networks, port forwarding, proxy propagation, and writable Host mounts off.
- macOS OCI bind sources must resolve inside a declared Guest share and explicitly contain `ro`; RunLab no longer guesses macOS paths or stages bind sources through tar archives.
- Share configuration changes require an explicitly stopped VM and never stop, start, or silently terminate Runs on the caller's behalf.

### Compatibility

- The Run Protocol, database schema, and native Linux execution contract remain unchanged from 0.1.1.
- macOS Runtime Configurations that use local Host paths as OCI bind sources must declare a VM share and replace the source with its derived Guest path.
- Share contents remain external mutable state: RunLab does not digest them, include them in Initial or Final Environments, or promise native Linux path portability.

## [0.1.1] - 2026-08-30

### Changed

- Linux GitHub Release archives now include the verified runc 1.5.1 binary as the private sibling executable `runlab-runc`; RunLab prefers it without replacing or depending on the system `runc`.
- Native execution now rejects cgroup v1 and hybrid layouts before starting a Program and reports the unified cgroup v2 requirement explicitly.
- Incompatible runc diagnostics now identify the selected executable, reported OCI specification, required `--pidfd-socket` capability, and tested runtime version.
- Installation guidance now states the Rust 1.95 MSRV, Linux egress prerequisites, IPv4 forwarding requirement, and a kernel UUID fallback for minimal Linux systems.

### Compatibility

- The Run Protocol, public CLI schemas, and database schema remain unchanged from 0.1.0.
- Native Linux execution requires the unified cgroup v2 hierarchy mounted at `/sys/fs/cgroup`; cgroup v1 and hybrid layouts remain unsupported.

## [0.1.0] - 2026-08-30

Initial public release.

### Added

- A pure OCI-based Run Protocol with explicit input validation, bounded standard streams, Secrets, timeout, cancellation, networking, multi-Program coordination, and optional Final Environment capture.
- A blocking Linux `NativeEngine` backed by `runc`, OverlayFS snapshots, process supervision, isolated and outbound-only networking, and content-addressed Final Images.
- Persistent caller-owned Run identities, idempotent acceptance, detached coordination, explicit cancellation and reconciliation, and immutable versioned Run Records.
- A local OCI content store and mutable Image Catalog with import, export, inspection, filesystem reading, and checked storage pruning.
- A bounded public SQL query plane for Runs, typed Observations, Observation retractions, and Run deletion tombstones.
- Ephemeral stderr NDJSON Live Events for execution progress and Program streams.
- An immutable Observation Type Registry shared by built-in and external Methods, with append-only correction and retraction history.
- Checked terminal-Run deletion with frozen asset fingerprints, stale-plan detection, retryable operation identities, and permanent Run identity tombstones.
- A fixed macOS Managed Linux VM that installs and verifies the same-version Linux RunLab binary and `runc` without introducing a second Engine.
- Version-matched bundled Markdown, public RSPress documentation, `llms.txt`, `llms-full.txt`, and per-page Markdown for Agent discovery.

### Compatibility

- RunLab database schema 6 is the first public storage contract. Earlier private development States are migrated where the implementation has direct evidence; newer schemas are rejected.
- The public CLI, JSON envelopes, Live Event shapes, Observation documents, Run deletion plans, and release manifest each carry their own explicit schema version.

[0.2.1]: https://github.com/wangyuxinwhy/runlab/releases/tag/v0.2.1
[0.2.0]: https://github.com/wangyuxinwhy/runlab/releases/tag/v0.2.0
[0.1.1]: https://github.com/wangyuxinwhy/runlab/releases/tag/v0.1.1
[0.1.0]: https://github.com/wangyuxinwhy/runlab/releases/tag/v0.1.0
