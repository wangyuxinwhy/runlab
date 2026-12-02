# RunLab

RunLab executes programs from OCI Images. `run start` preserves an execution as a local Run asset; `exec` performs the same protocol invocation for immediate inspection without creating a Run.

[Documentation](https://wangyuxinwhy.github.io/runlab/) · [Start Here](https://wangyuxinwhy.github.io/runlab/start-here) · [Releases](https://github.com/wangyuxinwhy/runlab/releases)

## Install

Install the latest GitHub Release on macOS or Linux:

```bash
curl --proto '=https' --tlsv1.2 -fsSL \
  https://github.com/wangyuxinwhy/runlab/releases/latest/download/install.sh \
  -o install-runlab.sh
sh install-runlab.sh
```

On macOS, the complete bundle includes the same-version Linux RunLab binary and `runc` required by the Managed VM. On Linux, the installer provides a prebuilt RunLab binary and its private, pinned `runlab-runc`; it does not replace the system `runc`. Rust users can also install from crates.io with Rust 1.95 or newer:

```bash
cargo install runlab --version 0.2.1 --locked
```

See the [installation guide](https://wangyuxinwhy.github.io/runlab/how-to/install) for the verified installer, platform prerequisites, and Managed VM setup.

The repository is a Rust workspace with exactly three packages:

```text
runlab -> run_engine -> run_protocol
   |                       ^
   +-----------------------+
```

- `run_protocol` defines the execution input, output, errors, and structural invariants. It does not own identities, records, persistence, or execution.
- `run_engine` executes the protocol. Its current implementation is the Linux `NativeEngine` backed by `runc`.
- `runlab` owns the local OCI content store, Image catalog, Run records, and command-line product surface.

Versioned product, protocol, and architecture contracts are published with the [RunLab design documentation](https://wangyuxinwhy.github.io/runlab/design/). This README describes the implemented repository surface.

## Commands

RunLab's State-dependent execution and read commands are:

```text
runlab image import
runlab image list
runlab image get
runlab image export
runlab filesystem get
runlab filesystem changes
runlab observation type register|list|get
runlab exec
runlab observation submit|retract
runlab run config generate
runlab run start
runlab run cancel
runlab run delete check|apply
runlab run get
runlab run list
runlab schema list|get
runlab query run
runlab storage status
runlab storage prune check|apply
```

Version-matched operational guidance is bundled with the binary and does not open State or start the Managed VM:

```text
runlab docs list
runlab docs get how-to/build-images
runlab docs get how-to/query-runs
runlab docs get how-to/delete-runs
runlab docs get how-to/observe-runs
```

`docs get` writes Markdown by default; `--output json` returns the same document in a compact JSON envelope. The bundled guides cover standard OCI Image authoring and bounded read-only Run queries.

On macOS, RunLab also exposes explicit lifecycle commands for the fixed local Linux VM:

```text
runlab vm create
runlab vm start
runlab vm install
runlab vm stop
runlab vm status
runlab vm config get
runlab vm config check --document shares.json
runlab vm config apply --document shares.json
```

`vm status` and `vm config get/check` are read-only. `vm config apply` replaces the complete share declaration and only operates while the VM is stopped; it never stops or starts the VM. The other lifecycle commands are idempotent and never expose a general VM shell or command executor. `vm install` verifies and atomically installs the bundled, architecture-matched Linux `runlab` and `runc`, then checks the minimal NativeEngine reference profile. Release bundles place these files beside the macOS executable as `runlab-linux-<arch>` and `runc-linux-<arch>`; development builds can select them with `RUNLAB_GUEST_BINARY` and `RUNLAB_GUEST_RUNC`.

An existing plain-mode VM is migrated explicitly: confirm that no Run is active, run `runlab vm stop`, then apply a complete document (use `{"schema_version":1,"shares":[]}` when no shares are wanted) before `runlab vm start`. The migration preserves the VM disk and `/var/lib/runlab`. `vm status` verifies both the effective Lima declaration and, while running, that every declared Guest path is an actual read-only VirtioFS mount.

On macOS, the ordinary `exec`, `image`, `run`, `filesystem`, `schema`, and `query` commands execute the same-version Linux `runlab` inside the ready VM. State remains fixed at `/var/lib/runlab`; macOS rejects `--state` and `RUNLAB_STATE` rather than treating a host path as a guest path.

Input files cross the VM boundary as explicit bytes and are checked by size and SHA-256 before use. `run start` is owned by a transient systemd service, so an unexpected macOS control-connection loss does not cancel the Run; reconnect with `run get RUN_ID` or explicitly request cancellation with `run cancel RUN_ID`. A foreground `SIGINT` or `SIGTERM` is forwarded to the exact Guest invocation and RunLab waits for its bounded termination result. `filesystem get` transfers a file, directory, or symlink through one checked archive and publishes it to a new macOS path without overwriting an existing node.

A macOS VM share document contains only `schema_version: 1` and an array of `{name, host_path}` entries. `host_path` must resolve to a unique macOS directory. RunLab derives the read-only VirtioFS Guest path `/mnt/runlab-shares/<name>`; OCI Runtime Configuration bind sources must use that Guest path or a child and must contain `ro`. Other bind sources are rejected before acceptance. RunLab does not tar, copy, rewrite, version, or digest share contents. A case-insensitive Host filesystem produces an explicit warning, and the same Runtime Configuration is not portable to native Linux unless that path exists there.

Command failures write one JSON object to stderr with `kind: "runlab.error"`, a stable category and stage, optional Run identity, explicit acceptance and creation facts when known, retryability, and an optional recovery command. A `null` acceptance fact means RunLab could not prove the state, not `false`. Program stdout/stderr Live Events are not converted into command errors.

Image building and registry transport belong to external OCI tools. `image import` accepts a standard OCI Image Layout directory or an uncompressed tar archive containing one Image Manifest.

```bash
cargo build --release --locked
runlab=./target/release/runlab
state=./runlab-state

$runlab --state "$state" image import ./image-layout \
  --name agent-base \
  --description "Python 3.12 + uv; no Agent installed" \
  --label runtime=python \
  --label package_manager=uv
$runlab --state "$state" image list
$runlab --state "$state" image get agent-base
$runlab --state "$state" image export --image agent-base --output ./agent-base.oci.tar
$runlab --state "$state" filesystem get --image agent-base /workspace/result.patch --output ./result.patch
```

`filesystem get` can also resolve the Final Environment of one Run Program. It copies a regular file, directory, or symlink to a new local path and never merges with or overwrites an existing path:

```bash
$runlab --state "$state" filesystem get \
  --run <run-id> \
  --program primary \
  /artifacts/solution.patch \
  --output ./solution.patch
```

`run config generate` writes a complete OCI Runtime Configuration 1.3.0 to stdout. It combines the Image Config execution defaults with RunLab's fixed Linux execution scaffold, so ordinary JSON tools can inspect or change the result without a RunLab-specific configuration language:

```bash
$runlab --state "$state" run config generate --image agent-base >base-config.json
jq '.process.args = ["python", "-m", "agent"]' base-config.json >config.json
```

The generated configuration always creates a new network namespace and is compatible with both Run network modes. Network policy is not an OCI Runtime Configuration field.

`exec` is the non-persistent execution surface. It resolves the same Image, Runtime Configuration, stdin, Secrets, timeout, and network controls as `run start`, but it has no `run_id` or metadata, does not insert a Run record, and asks the Engine not to capture a Final Environment. Program and external side effects are real, so it is useful for preflight inspection but is not a dry run:

```bash
$runlab --state "$state" exec \
  --image agent-base \
  --runtime-config ./config.json \
  --stdin ./prompt.txt \
  --network isolated >execution.json
```

stderr uses the same NDJSON Live Event shapes as `run start`, beginning with `{"kind":"run.stream","schema_version":1,"run_id":null}`. stdout contains the complete bounded `RunOutput` or `EngineError`, including retained stdout and stderr, because there is no later `run get`. The Final Environment field is explicitly `not_requested`.

`run start` is Linux-only. An installed Release prefers its sibling `runlab-runc`; Cargo and source builds use a compatible `runc` from `PATH`. The caller supplies a canonical lowercase UUID v4 and an imported Image. On Debian and Ubuntu, `uuidgen` is provided by `uuid-runtime`; the version-matched Start Here guide includes a Linux fallback. When `--runtime-config` is omitted, RunLab uses the same bytes produced by `run config generate`:

```bash
$runlab --state "$state" run start \
  --detach \
  --id "$(uuidgen | tr '[:upper:]' '[:lower:]')" \
  --image agent-base \
  --description "SWE-bench django__django-11099 with pi" \
  --label suite=swe-bench \
  --label task=django__django-11099

$runlab --state "$state" run start \
  --id "$(uuidgen | tr '[:upper:]' '[:lower:]')" \
  --image agent-base \
  --runtime-config ./config.json \
  --secret-env API_KEY \
  --secret-file ./auth.json=/run/secrets/auth.json \
  --network egress

$runlab --state "$state" run list
$runlab --state "$state" run get <run-id>
$runlab --state "$state" run cancel <run-id>
$runlab --state "$state" schema get runs --compact
$runlab --state "$state" query run \
  "SELECT run_id, initial_image_name, lifecycle, primary_exit_code, primary_signal, error_count FROM runs ORDER BY accepted_at DESC LIMIT 10"
```

`query run` accepts SQL as a positional argument, via `--file FILE`, via `--stdin`, or automatically from piped stdin when no input argument is provided. The public `runs` Relation exposes timing, process exit/signal, Engine error, and execution error diagnostic facts without depending on private SQLite tables.

`description` and repeatable `--label KEY=VALUE` store caller-provided metadata for Agent selection. Label keys and values are arbitrary strings that RunLab does not interpret. Image metadata belongs to the mutable Catalog entry and does not change the OCI digest; Run metadata and the Catalog name selected for the Initial Image are fixed when the Run is accepted and are not passed to the Engine. The combined metadata is limited to 8 KiB.

The same Run identity, semantically identical input, and identical accepted caller facts make `run start` idempotent. Reusing the identity with a different input, Initial Image name, or metadata fails.

Without `--detach`, `run start` streams Live Events and waits for its terminal summary. With `--detach`, RunLab waits only until acceptance is visible, then returns the Run ID and recovery command while an independent Coordinator continues. Use `run get` or `query run` for subsequent inspection; detached submission deliberately has no terminal-bound Program stream.

`run cancel RUN_ID` idempotently persists a cancellation request for a non-terminal Run. Its success confirms that the request is stored, not that the Program has already stopped. `run get RUN_ID` exposes `cancellation_requested_at`; the final `RunOutput` remains the source of truth for `cancelled`, stop actions, and the process result. A terminal Run is returned unchanged.

`--secret-env NAME` reads one variable from the caller environment. `--secret-file HOST_FILE=CONTAINER_PATH` reads one host file and exposes its exact bytes as a read-only regular file during execution. Secret values are part of the in-memory Run Protocol input, but RunLab does not serialize them from the Secret fields into the public Run record or Final Environment. A Program can still disclose a Secret by writing it to stdout, stderr, or its writable filesystem.

While `run start` is active, stderr emits an NDJSON Live Event stream beginning with `run.stream`, followed by `run.stage`, `program.stdout`, and `program.stderr` events. Its stdout remains reserved for one compact final JSON result containing the Run identity, lifecycle, execution facts, process results, final environments, and errors. It does not repeat the exact input or captured stdout/stderr. Use `run get RUN_ID` when the complete persisted Run record is required.

A Live Event is ephemeral execution progress. A persistent Observation is a separate, immutable typed record appended to a terminal Run by an external Method. Observation Types are immutable registered contracts; built-in and external Types use the same JSON Schema validation, generic `observations` query path, correction rules, and retraction history. Start with `runlab docs get how-to/observe-runs` for the exact JSON contracts and workflow.

For a foreground `exec`, `SIGINT` and `SIGTERM` cancel the current synchronous Engine invocation; no temporary public identity or follow-up command is created. `--state` can be replaced by `RUNLAB_STATE`. Otherwise RunLab uses `$XDG_DATA_HOME/runlab` or `$HOME/.local/share/runlab`.

`storage status` reports filesystem capacity, State component allocation, immutable asset references, missing referenced content, and safely reclaimable bytes. `storage prune check` reports the same facts without mutation and supports `--without-runs FILE` for a hypothetical terminal-Run root set. `storage prune apply` requires exclusive State access, fails closed when the reference graph is incomplete, and removes only unreferenced OCI blobs, unreachable snapshot cache entries, and stale invocation staging. Snapshot removal turns subsequent execution timing into cold-cache evidence.

Terminal Run assets are deleted separately with `run delete check --operation-id UUID --ids FILE` followed by `run delete apply --plan FILE`. The plan freezes each Run Record and its Observation history; any intervening Observation submission or retraction makes the plan stale. Apply is atomic and retryable by operation identity. Tombstones permanently prevent reuse of deleted Run UUIDs and remain queryable through `run_deletions`. Run deletion does not delete OCI content, does not VACUUM SQLite, and is storage lifecycle deletion rather than secure erasure. See `runlab docs get how-to/delete-runs`.

`assets.active_runs` counts Runs for which no terminal completion has been published. It is a persistent lifecycle count, not proof that a Coordinator or Program process is currently alive. `run reconcile RUN_ID` consults the private execution journal: it can publish a durably staged Engine result, or publish `interrupted` when the recorded owner is dead and the journal proves the Engine was never started. Once the Engine has started, the Run remains accepted with `evidence_incomplete` unless safe resource cleanup or an Engine result has been proved.

`image export` writes a Catalog Image or Run Final Image as a standard uncompressed OCI Image Layout archive. It verifies every exported blob while streaming, publishes atomically, and never overwrites an existing output path. RunLab still does not build Images or own registry transport.

## Development checks

```bash
cargo fmt --all -- --check
cargo test --workspace --all-targets --locked
cargo clippy --workspace --all-targets --all-features --locked -- -D warnings
cargo +1.95.0 check --workspace --all-targets --locked
npm ci
npm run docs:check
scripts/verify-packages.sh
scripts/test-installer.sh --dist-root DIST --version VERSION
```

`verify-packages.sh` verifies all three normalized Cargo packages before any registry publication. Linux completion additionally runs `scripts/verify-linux.sh` as root with `RUNLAB_NATIVE_E2E_OCI_LAYOUT` set to a small, digest-pinned Alpine OCI fixture that provides the commands used by the tests; the gate fails unless all six opt-in real-`runc` scenarios actually run.
