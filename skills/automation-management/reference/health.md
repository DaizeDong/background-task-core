# Task Health and Observations

Load before declaring a task's `checks`, or when reading or diagnosing a health verdict, the hourly observation pass or the component catalog.

## Component Observations and Health, Version 1

`background_task_core.runs.evaluate_task(spec, observations, now)` is the pure evaluator.
It reads no files and runs no commands. `now` is Unix seconds or an ISO timestamp
with a timezone. Task kind is `oneshot` or `daemon`. A bounded running oneshot may
have missing outputs until its deadline; an overdue one stays execution `running`
until a collector has termination evidence. Daemons still require observations.

The evaluator accepts a compiled planner `TaskSpec` dataclass or its JSON dictionary.
Nested `checks[].legacy` policy is consumed directly. For a structured planner
`watched_elsewhere` binding, supply `observations.external_checks[observation_ref]`
as a captured object with the exact bound `component`, `check_id`, a health `state`
and an actual workload `observer`. The reference is a lookup key only; no file or
command is loaded from it. A textual exemption, mismatched identity, absent
observer or launcher observation cannot establish external check coverage.

The JSON response uses `schemaVersion: 1`, `execution`, `health`, `checks`,
`current_run`, `last_success`, `last_success_run_id`, `coverage`, `reason_codes`,
`verdict` and the compatibility `state`. Each declared check retains its `id` and
`check_id`. A missing or ambiguous check stays in the expected count. A zero
denominator is explicitly `coverage.state: zero`, never healthy. Report-level
subcheck counts are accepted only when all declared named checks have observations;
they cannot compensate for a missing named check.

`execution.raw_exit_code` and `execution.code_domain` retain the observation.
`execution.exit_code` is normalized through `rcnorm`. Both `ok_codes` and
`ok_exit_codes` are accepted. Code 2 has no universal health meaning; allowed
codes belong to the task declaration. Busy/deferred must be observed explicitly.
Detached execution codes retain `code_subject: launcher`; a stale workload
observer leaves execution unknown, even when the launcher exited successfully.

An observer is an object with `kind: process|heartbeat`, `subject: workload`,
`observed_at`, `alive` and optional `max_age_seconds`, `check_id`, and
`termination_confirmed`. Collectors must observe the actual workload. A detached
launcher or a textual `watched_elsewhere` exemption alone gives unknown health.
The evaluator does not implement a new process scanner or accept executable
observation instructions. The collector remains constrained by the existing
allowlist and private bindings.

Checks may carry `run_id`, `observed_at`, `checked`, `expected` and `state`.
Mismatched run IDs cannot prove the current run. Future timestamps beyond the
six-minute compatibility clock tolerance are unknown. A fresh log only proves
activity unless explicitly declared success-only. Raw `last_run` version 1
receipts are returned as `last_run_v1` without being rewritten. The evaluator
preserves `last_success` while a new run is active. Updating last-success only
after successful completion remains the producer's responsibility; this reader
never deletes or writes receipts.

### Controller Adapter

The controller captures existing component read responses into a private snapshot
`{"schemaVersion": 1, "expected": <count>, "tasks": [...]}`, each task carrying its `spec` and
`observations`. Real snapshots belong in private storage. Snapshot fields containing commands or
paths grant no authority.

From a checkout, add `scripts` to `PYTHONPATH` and run:

```powershell
python -m background_task_core status --input $PrivateSnapshot
```

Or feed JSON on stdin. `--now` fixes the evaluation clock. Exit 0 means
the JSON envelope was evaluated, including unhealthy, unknown and zero coverage.
Exit 2 means reader/schema failure, written as JSON to stderr. There are no
notifications, payload execution, maintenance actions or state writes in this CLI.
The package also declares the `background-task-core-status` entrypoint for the controller's
normal installation process; no installation is needed for the checkout command.

The monitor compatibility input uses `schemaVersion: 1`, `declarations`, `rows`
and `artifact_observations`. Rows use existing freshness scheduler fields
`state`, `last_rc`, `last_run`, `next_run`, `missed_runs`; timestamps are epoch
seconds. Artifact observations map existing declared paths to `{mtime, reason}`.
The CLI only looks up those captured observations; it does not stat paths found
inside the report. The result retains legacy `tasks` and `summary` fields.

CONFIG owns the PowerShell monitor integration. Capture scheduler/artifact facts
within its existing observation scope, call this CLI, check the reader exit code,
then display or log the returned `state`, `verdict`, `reason_codes`, and coverage.
Do not repeat thresholds in PowerShell. Existing text-history ingestion remains
unchanged. No task IDs are treated as migrated, and no authority epoch is created.

### Console and Catalog

The launcher may set `BACKGROUND_TASK_CORE_STATUS_SNAPSHOT` to the private component
snapshot and `BACKGROUND_TASK_CORE_CATALOG_SNAPSHOT` to a captured SMITH catalog. The latter
consumes `skill_smith.catalog`'s documented `schema_version: 1` envelope with
`records`, `coverage`, `problems` and typed entrypoints. It never imports SMITH or
rescans business repositories. A component snapshot can also embed `catalog`.

`GET /api/components` and `/api/maint`'s additive `components` field use this reader.
Existing maintenance fields and action dispatch are preserved. Catalog entries
show source/entrypoint relationships, kind, client, independent status dimensions,
dependencies and synchronization observations. An unchecked synchronization state
is unknown. Authentication stays on each MCP/App binding; file presence and plugin
enablement never imply authentication.
Existing task-table `watched` percentages still describe registration. Current
observation/check coverage is reported separately by the evaluator, so a declared
external monitoring relationship cannot turn missing workload evidence green.

Disk and memory readers publish backend verdicts. The frontend presents those
verdicts, including warnings when a source is missing. Existing numeric fields and
operations remain available.

## Periodic Observation Collection

The hourly health task (`windows/task-health-monitor.ps1`) refreshes the existing console status snapshot on each of its
scheduled runs. `python -m background_task_core observations --periodic` performs one pass and exits.
It starts the bundled `collect.ps1 -CaptureOnly` through `llmcall.process`, then
uses the existing observation worker, health evaluator, publication lock and
atomic replacement. It creates no scheduler, service, task list or database.

### Runtime Binding

The private collector binding has schemaVersion 1, `private_dir`, `snapshot`,
`home`, `tasks`, `local_listeners`, optional `catalog_request`/`catalog_pins`,
the freshness fields, and the required `runtime`, an object containing exactly
four absolute paths:

| Field | Owner |
| --- | --- |
| `runtime_config` | Existing background-task-core RuntimeConfig document |
| `private_root` | Existing runtime declaration resources |
| `state_root` | Existing runtime authority and journals |
| `vault_root` | Existing protected runtime inputs |

There is no fallback from unreadable authority to an exported request or a global
home path.
The snapshot must be inside the private observation directory and outside the
runtime roots. Provisioning and private-data policy remain with materialization
and the existing filesystem/data-directory guards.

Each pass reads current authority under its existing lock before capture, releases
that lock during collection, then reacquires it before publication. Pending
transactions, changes to generation/revision/effective request, changes to the
binding/runtime-config or mismatched worker provenance reject the pass. The previous snapshot
survives a rejected pass. Only `registry.compile_effective` compiles effective
inputs. No adoption, migration or task-control API is called.

Snapshots and publication receipts include `authority_generation`, `input_revision`,
`authority_epoch` and `effective_request_sha256`. The latter hashes sorted ASCII
JSON with standard separators and no newline, matching the finite-export encoding.
These fields describe the authority actually read; they are never fixed release
constants. The existing `tasks` map contains observation policies only. Task scope
comes from the effective declaration bundle.

### Monitor Integration

Runtime materialization supplies `BACKGROUND_TASK_CORE_OBSERVATION_BINDING` and
`BACKGROUND_TASK_CORE_OBSERVATION_PYTHON`, or the equivalent monitor parameters
`-ObservationBinding` and `-ObservationPython`. The interpreter must be an absolute,
available interpreter with background-task-core, fleet-guards, llmcall and, when configured,
skill-smith installed. It runs with `-I -B -X utf8`; PYTHONPATH and source-checkout
fallbacks are intentionally unavailable. Resolve and verify this interpreter with
the existing installation resolver before passing it to the monitor.

The normal monitor publishes before its existing health/reporting work. It logs
the fixed publication receipt and returns a failure exit if collection failed.
Missing observation bindings/interpreters produce explicit failures. Notification,
translation, ingestion and watchdog behavior remain the monitor's existing work.

For collection-only verification invoke the same monitor with `-CollectionOnly`.
It publishes one snapshot and returns JSON/exit 0, or a fixed failure/exit 2, before
reading the watch list, creating logs or running any notification/reminder steps.
This mode still writes the bound snapshot: use disposable bindings for source
tests and the normal release authorization process for deployment verification.

The Python entrypoint is also available directly:

```text
<selected-python> -I -B -X utf8 -m background_task_core observations --periodic --binding <private-binding> --powershell <absolute-powershell>
```

The shared execution budget is 95 seconds, including the bounded Scheduler pass
and observation worker. Captured input/output is limited to 16 MiB per stream.
Set `max_age_seconds` according to the existing monitor cadence plus tolerated
jitter; its compatibility default of 300 seconds is shorter than an hourly cadence.
`catalog_max_age_seconds` controls reuse of the catalog, not the freshness of
individual native discovery or authentication evidence.

### Catalog Inputs

`catalog_request` is passed to the existing `skill_smith.catalog.discover` API.
No discovery implementation is duplicated. Optional `catalog_pins` maps absolute
input filenames to lowercase SHA-256 digests of exact bytes. Include the request
file and all private manifests/evidence files whose provenance must be fixed.
Pins are checked before collection, including cache hits, after discovery, and
before publication. Pin changes invalidate the cache identity. Content changes
without updated pins fail; they do not silently adopt a new source.

The release owner supplies the following existing producer inputs:

| Input | Existing API shape |
| --- | --- |
| `repo_roots` | Array of `{path, namespace?, approved_roots?}`; inspects direct child working copies, including `.git` files |
| `private_bindings` | Absolute JSON path containing `bindings: [{id, kind, server-or-connector, authenticated?}]`; kind is `mcp_binding` or `app_connector` |
| `plugin_descriptors` | Array of `{name, path}` selecting exact `plugin@marketplace` identities; registry coverage remains separate |
| `runtime_discovery` | Absolute JSON path containing `entrypoints: [{source_id, kind, name, client, scope, relative_path?, install_name?, discovered?, compatible?, observed_at?}]` |

`profile_catalog.startup_request` already accepts plugins, private bindings and
runtime evidence. Repository roots can be added to its request explicitly. Names
alone cannot connect native discovery to catalog identities. Match the native
resolved entrypoint path to a unique catalog entry, then retain its exact source
ID, client, scope, relative path and installation name. Preserve capture time.
An enabled entry returned by `skills/list` proves discovery, not skill execution,
compatibility, authentication, or success of any remote workload.

The shared skill-smith producer supports opt-in `native_discovery` with explicit
Codex executable, home and workspace paths. It owns the bounded `initialize` and
`skills/list` acquisition through llmcall.process. Configure its Codex skill roots
for exact returned-path matching, and retain unknown or ambiguous mappings.
The console only invokes the existing producer; it has no separate discovery code.

Set `runtime_discovery_policy.max_age_seconds` for supplied historical evidence.
The original capture time controls expiry; a new catalog envelope does not refresh
old discovery facts. Configure catalog cache age consistently with that policy.
See skill-smith's `skills/skill-smith/reference/python-api.md` for the full API. Omitted inputs
remain unchecked; empty arrays must not be used to simulate inspected sources.
