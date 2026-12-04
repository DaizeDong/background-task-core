# Registration Authority

Load before calling the authority directly (`creation-check`, `plan`, `registration-plan`, `apply`, `control`, `retire`, delete, `reconcile-plan`, `runtime-status`) or when a registration refuses.

## Task Registration Producer Contract

The concrete Windows runtime is documented in
[task-registration-runtime.md](#concrete-task-runtime). This page records the
transaction engine's contract. `registry.plan` remains read-only.

### API and Private Inputs

`registry.build_plan(runtime, task_ids, operation="apply", migrate=False,
approve_enable=False, reason="")` reads inputs and validates an explicit mutation
plan. Operations are apply, enable, disable and retire. Full task IDs are opaque;
installation namespaces and structured identities retain the planner contract.
`apply(plan, expected_revision, runtime=...)` checks that exact plan again under
locks. `retire(task_id, expected_revision, reason=..., runtime=...)` and
`recover(transaction_id, runtime=...)` share the same engine. Recovery compensates
an incomplete transaction; it does not restore a retired task to active service.

The Runtime load callback supplies a private bundle with these fields:

- `request`: the planner request envelope, with the current migrated task IDs and
  authority epoch in machine. T12 checks authority before compiling a copy with
  an empty migrated set through the planner. This does not grant authority to planner output.
- `ownership`: full task ID to `{name, task_path, epoch, writer, identity}`.
  TaskPath must be the root path. Writer is `legacy` or `declarations`, determined
  by the migrated set. Identity must match the fresh Scheduler observation; an
  explicitly approved absent target uses null. Ownership evidence comes from a
  reviewed initial import or the previous committed receipt, not guessed names.
  A declared task with no proof may be created by `apply` only while the Scheduler
  observation of its name is absent; the receipt then records its first proof.
- `paths`: exact adapter keys for bindings, machine, task-health.json,
  TaskNames.ps1, categories.json and tombstones. All six must exist and parse.
  Bindings/machine are the published generation; only selected bindings change.
- `file_ownership`: resource key to the fingerprint of its last approved image,
  including identity and content hash. Drift refuses publication.
- `active_xml`: required for retirement, full task ID to an exported active XML
  resource key, or explicit null for a verified absence of an active export.
  Exported files need file ownership proof too. Retirement removes these files
  transactionally; the before-image stays behind the secure storage boundary.
- `linked_work_items`: task ID to caller-supplied linked work-item descriptors.
  The engine reports these verbatim and has no cancellation operation.

The load callback must be a strict, bounded reader of the *pinned desired input
generation*. Its revision covers declarations, namespaces, ownership and paths.
Publication targets must be distinct from that pinned input generation. It must
remain readable throughout recovery. The controller advances its input pointer
only after the journal is terminal, loading the resulting machine/bindings and
ownership receipts for the next operation. Pointing load at files being rewritten
by this same transaction causes `input_changed` and a conflict, intentionally.

An optional private task binding `description` stores category display text;
`machine.overrides[full_task_id].description` can override it. It is a string
(including empty or multiline text, excluding NUL), never an executable field.
Public component task manifests do not accept it. Compilation retains it in
TaskSpec and emits `categories[].taskDesc[OS_task_name]`, without changing argv,
Scheduler parity fields, task IDs or installation namespaces. Old bindings may
omit it. During initial import, the controller must explicitly map the approved
legacy taskDesc entries into these private bindings; the compiler does not adopt
baseline text as authority. T12 updates/removes only selected descriptions and
membership, retaining unselected taskDesc entries, category metadata and top-level
metadata. Omission clears a selected task's projected description; retirement
removes it. Existing category descriptor changes still require a separate reviewed
category migration.

No bundle is discovered from a user home or repository fallback. Real bundles,
journals, before-images and tombstones belong in controller-selected private
storage outside this public repository. The producer does not add a DATA writer
with a default repository path.

### Required Transport Guarantees

Runtime accepts `load, files, scheduler, journal, vault, locks, render, authority,
linked_work_items` plus an optional checkpoint callback. The adapters guarantee:

| Adapter | Required operations and guarantees |
| --- | --- |
| files / scheduler | `read(key)` returns exactly an absent observation or a present observation with stable identity and value. Unknown/error/missing replies are never absence. File values are bytes. Scheduler values retain XML, enabled, running and normalized spec with argv as an array. Running is a volatile observation, excluded from configuration comparison/fingerprints; it must still be checked separately and a running target is busy. |
| files / scheduler | `prepare(key, value, token)` stages an image and returns its *eventual published identity* without touching the active object. Null value means removal. Tokens are transaction-scoped and discoverable after interrupted preparation. |
| files / scheduler | `publish(key, expected, desired)` conditionally publishes only if the object still matches identity plus content/XML. New objects use OS no-replace creation. Running Scheduler objects refuse changes. A lost reply may follow a completed operation; recovery inspects the prepared identity. |
| files / scheduler | `cleanup(token)` is idempotent, checks token ownership, removes only private staging, and never removes the active object. Restore preparation uses token plus `:undo`. |
| journal | `create(id, record)` durably creates without replacement; `save` durably replaces; `load` validates/bounds the record; `pending(lock_keys)` enumerates all unresolved or uncleaned overlapping transactions. Missing enumeration is a hard error, never an empty result. Storage must enforce ownership/ACLs and reject arbitrary journal redirection. |
| vault | `put(key, snapshot)` durably stores through the existing encrypted boundary and returns an opaque reference; `get(ref)` verifies and returns it. All before/after/undo images use this adapter, including all XML. No plaintext fallback or new encryption format is implemented. Vault references are retained for recovery and retirement evidence. |
| locks | `hold(sorted_keys)` owns cross-process, crash-releasing authority and resource locks. All declaration writers and legacy dispatch share the authority lock. A currently held lock is busy; timestamps alone cannot establish a dead writer. |
| render | `render(spec, old_snapshot, enabled)` prepares the disabled Scheduler value using existing registration/XML and launcher behavior. It must be pure with respect to active resources and retain principal, power, timezone and exit propagation. Current core does not publish renderer-created launcher files. |

WindowsScheduler validates the structured query/prepare/publish/cleanup transport,
pins TaskPath to root, rejects wildcard/path-bearing TaskNames, retains argv arrays,
and verifies readback. It contains no shell interpolator or default subprocess
runner. A Python
check followed by replacement is not an atomic compare-and-swap against an
uncooperative writer. Existing-file and Scheduler replacement require the shared
lock protocol or a controller-enforced quiescent window; do not claim stronger
guarantees from this producer.

The ordinary journal contains phases, references, safe error codes and private
resource metadata, never snapshot XML or file bytes. Stage intent is persisted
before preparation; publish intent is persisted before mutation. All resources
are staged before publication. Scheduler registration is disabled, generated
files and binding/machine generations publish, readback runs, then explicit
enabled bindings enable. Each activation validates the complete expected file
generation, including relevant unchanged resources, and final readback repeats
that check before the commit marker. The same lock/quiescence boundary must cover
publication, readback and activation; readback cannot prevent an arbitrary editor
from changing a file immediately afterward. Retirement verifies disabled state before removing
monitoring/export membership and keeps a tombstone plus secure XML reference.
An approved absent task remains absent during retirement: no render, stage or
Scheduler publication occurs for it. Its projections/export membership are still
removed and a tombstone records the secure absent before-image.

Unfinished or uncleaned journals block overlapping apply and legacy dispatch
inside the authority lock. Compensation checks every selected Scheduler object
before restoring supporting files. If an object is enabled, running, unknown or
unreadable and cannot be safely undone, supporting restoration is deferred and
the journal retained. A disabled but still running task is also busy. Recovery
can proceed when execution ends; a durable identity/XML/configuration change
remains a conflict. Re-enabling an original Scheduler configuration requires
the complete supporting before-generation to pass readback, including unchanged
files. Journals retain secure references for all Scheduler/file baselines.
Cleanup after either terminal status is independently repeatable.

`concurrency.gate_budget` optionally supplies positive integer wait_seconds,
execution_seconds and cleanup_seconds plus held_by_payload=true. Their sum must
fit a finite effective timeout. No gate is inserted, acquired or run by validation.
The existing payload owns gate acquisition; absence of this optional metadata
does not prove an existing payload's internal budgets.

### CLI

The installed/source package exposes:

```text
background-task-core apply --request PRIVATE_PLAN.json --expected-revision REVISION
background-task-core retire --task-id FULL_ID --expected-revision REVISION --reason TEXT
background-task-core recover --transaction-id TRANSACTION_ID
```

An embedding calls `main(argv, runtime=runtime)` or explicitly configures the
registration Runtime in that process. Exit 2 is an input/contract refusal. Apply
or retire returns 0 only for committed; a compensated/conflicted result returns
3. Recover returns 0 for committed or rolled_back, 3 for conflict. The `plan` CLI stays
read-only. There is no runtime plugin loader from untrusted JSON.

### Creation Check

`background-task-core creation-check --task-id ID` takes the same four runtime/configuration roots as
`registration-plan` and returns `reuse`, `update` or `create` with the matching task IDs, their
enabled/running state and an inventory revision. It registers, runs and enables nothing. Two tasks
are equivalent when their executable, argument contents, working directory and principal match;
frequency is excluded, so a cadence change updates the existing definition. It covers declared
tasks only, not every unmanaged Scheduler entry.

Creating a missing task rechecks the declared inventory under the authority lock and raises
`equivalent_task_exists` before publication when an equivalent action is already declared, so a
renamed declaration cannot register the same command again. An unreadable inventory refuses
creation.

## Concrete Task Runtime

HTTP controls and standalone/registration delegates share the
[controller](#task-controller-integration).

### Trusted Configuration

`RuntimeConfig.read(config_path, private_root=..., state_root=..., vault_root=...)`
resolves bounded configuration under a caller-selected private root.
`create_runtime(config)` uses the bundled COM transport and DPAPI protector.
JSON cannot select modules, protectors, providers, scripts or executables.
Import/construction/status do not run tasks or provision locks/state.

The caller must establish private directory ownership, ACLs and backup policy.
No repository/home discovery or plaintext fallback exists. `vault_root` must name
the existing private directory for DPAPI-protected `*.cred` files. Its owner must
provide portable credential export and restore separately; this runtime does not
select a backup destination or make machine-bound DPAPI bytes portable.
State and vault roots must be disjoint; desired/adoption files and output paths
cannot alias runtime storage. Paths in this synthetic config resolve beneath the
supplied private root:

```json
{
  "schemaVersion": 1,
  "domain": "11111111111111111111111111111111",
  "desired": "desired.json",
  "adoption": "adoption.json",
  "paths": {
    "bindings": "generated/bindings.json",
    "machine": "generated/machine.json",
    "task-health.json": "generated/task-health.json",
    "TaskNames.ps1": "generated/TaskNames.ps1",
    "categories.json": "generated/categories.json",
    "tombstones": "generated/tombstones.json"
  },
  "active_xml": {"acme-maintenance/sync": null},
  "launchers": {"acme-maintenance/sync": "launchers/sync.vbs"},
  "launcher_root_reference": "%EXAMPLE_ROOT%\\private"
}
```

Submitted desired input is the planner request envelope, distinct from generated files
and immutable during compensation. All six main output files must already exist.
Launcher/export inventory is explicit; existing unmanaged launchers conflict.
A launcher newly added to `launchers` has no receipt entry yet: registration accepts it
only while the file is absent, publishes it, and records its fingerprint in the receipt.
The required `launcher_root_reference`, such as `"%EXAMPLE_ROOT%\\private"`, spells the
private root through an environment variable. Scheduled actions always run
`wscript.exe //B //Nologo <reference>\<launcher>`, so the registered task names no machine path.
The Scheduler expands the reference when the task starts; `//B` makes a reference
that names nothing exit 1 at once instead of opening a modal "cannot find script
file" box that holds the run until its time limit. `//B` also hides runtime errors
inside the launcher, so the launcher reports its own (see the renderer below).
The reference is not checked
against the private root at registration; a wrong one fails the first run.
`active_xml` must include an export path or explicit null for every retired task.

Adoption is reviewed ownership evidence, never inferred from matching names. Its
fields are schemaVersion=1, matching domain, 32-hex generation, authority with
authority_epoch/migrated_tasks, ownership, and file_ownership. Ownership maps full
task IDs to `{name, task_path, epoch, writer, identity}`. TaskPath is root; writer
is legacy/declarations. Identity is null only for verified absence, otherwise an
adapter `task-definition:<sha256>` observation. File ownership maps every resolved
absolute resource path to `registry.fingerprint` of its actual identity and
bytes, including approved absence of a new launcher. No implicit adoption command
exists. Unknown/lost evidence refuses mutation.

Each successful transaction or compensation writes an immutable receipt and
advances state/current.json under authority. Before publication, both effective
input generations are captured as immutable protected vault objects. Completion
references the resulting generation (the prior input on compensation), including
binding enabled flags and enabled machine overrides. Loading never derives desired
state from mutable generated files. Desired bytes never change. Subsequent source
edits are applied as changes against the previous submitted document, preserving
committed controls for fields the submission did not change. To change an enabled
flag whose submitted value is unchanged, use the explicit enable/disable control.
Current epoch/migrated membership comes from the receipt. Missing input objects,
or pointers after a terminal journal, fail closed; old completed receipts without
input generations require reviewed migration rather than guessing from projections.
The durable committing phase resumes receipt/pointer completion; it never
compensates across an ambiguously published authority pointer.

### CLI and Wrapper Contract

Every runtime command takes `--runtime-config CONFIG --private-root PRIVATE
--state-root STATE --vault-root SECRETS`. The following prefixes show command
arguments; append all four explicit root/config arguments:

```text
python -m background_task_core runtime-status
python -m background_task_core registration-plan --task-id FULL_ID --migrate
python -m background_task_core apply --request PLAN --expected-revision REVISION
python -m background_task_core retire --task-id FULL_ID --reason TEXT --expected-revision REVISION
python -m background_task_core recover --transaction-id ID
python -m background_task_core install-skill --skill-root SKILL [--companion-root COMPANION] [--enable keep|hold|declared] [--dry-run]
```

`install-skill` writes one skill's `automation/tasks.json` into the desired file and runs
the creation check, plan and apply for each of its tasks; see [skill-tasks.md](task-creation.md).

registration-plan supports --operation apply|enable|disable|retire,
--approve-enable, --reason and --replace-identity. It selects one task; the Python API supports
several. `--replace-identity task-definition:<sha256>` (apply only, with a reason) names a live
definition the operator reviewed: a declared task whose definition was edited outside the
authority is replaced by its declaration, and a declared task with no ownership proof yet
(an unmanaged job being adopted) is registered and gains its proof in the new receipt. Its
before-image is kept like any other, so compensation restores the reviewed definition. Exit 2 means refusal; exit 3 means incomplete/conflicted. Success requires
a terminal cleaned journal. Without an explicit runtime, standalone mutations refuse. The installed environment must
provide the existing fleet_guards and llmcall packages; packaging remains controller-owned.

The Controller calls `registry.dispatch(name, verb, reason=, runtime=)`.
Authority stays locked throughout; pending journals block dispatch. Unknown names,
missing proofs and changed definitions never fall back. Enable/disable/retire
transact; explicit run/stop use bounded literal COM control under authority/task
locks. See the controller outcome contract.

### Storage and Recovery Guarantees

`store.py` reuses GUARDS bounded reads, path validation, no-replace creation,
conditional Windows detach, hard-link publication, atomic replacement and sync.
File identities are actual device/inode pairs. Updates detach the observed file
to a retained entry, then fill the vacancy with no-replace publication. Recovery
can restore a proven detached image after a process exits in that vacancy. An
intervening creator remains a conflict. POSIX existing-file updates refuse because
the current shared conditional-detach primitive supports Windows only.

Locks use Windows kernel byte locks or POSIX flock. Authority and ordered
task/resource locks cover mutation and recovery. Files are never stolen by age or
deleted on release. Journals support exclusive create, update, list/get and
pending-overlap detection. Malformed/unknown entries are errors, not empty lists.
Stage/publish intents precede their side effects; cleanup is independently resumable.
Undo intent also precedes preparation. Repeating a preparation token resumes only
when its resource, bytes and durable filesystem identity match. A created stage
whose identity was never recorded remains a conflict and is retained for review.

Ordinary journals contain references, phases, resource metadata and safe codes.
All before/after/undo images use per-object
background-task-core-<domain>-<object>.cred files in the existing secrets domain. The
serializer explicitly encodes binary values inside the protected envelope.
ConvertFrom/To-SecureString matches CONFIG's current format. References bind
domain, object, transaction owner and plaintext-envelope digest; CONFIG DPAPI
rewrapping preserves them. Loss, wrong-domain restore or cross-transaction reuse
fails closed. Objects are retained; no automatic GC or real credential reads are
implemented. SecureString's size limit applies and protection failure stops writes.

Task identity is an observation of root path plus complete normalized XML, not an
OS incarnation identifier. Preparation describes expected configuration; query
readback establishes what was published. Running/queued/instance state is checked
separately. Identical external delete/recreate cannot be detected by this API.
All writers must cooperate with locks, or the controller must enforce quiescence
through readback and activation. Scheduler has no compare-and-swap; a COM check
followed by registration/removal cannot exclude an uncooperative editor. GUARDS
also does not promise Windows directory-entry power-loss durability or protection
against hostile ancestor-directory swaps.

Unknown/busy/enable/owner failures retain supporting resources and journal
evidence. Re-enabling an old task requires complete restored-file readback.
Receipt completion verifies expected files and tasks before refreshing ownership.
Death between staging-object creation and recording its identity leaves ambiguous
evidence and cleanup_required; ownership is never guessed. Interrupted GUARDS
temporary journal files similarly block discovery for controller inspection.

### Windows XML and Launchers

The fixed PowerShell source receives bounded JSON on stdin and returns bounded
JSON through private pipes. Names/XML/argv never become source code. COM uses root
GetFolder and literal GetTask, TASK_CREATE or TASK_UPDATE (not create-or-update),
and suppression of registration triggers. Observed owned XML and idle state are
checked immediately before mutation. Explicit run/stop control is described in
[task-control.md](#task-controller-integration); registration never starts a payload. CLI errors
never include XML, environment, child stdout/stderr or transport exception text.

Process containment uses the installed `llmcall.process.WindowsJob` primitive,
including suspended creation and kill-on-close cleanup of descendants. Execution,
pipe completion and cleanup share one deadline; each output stream is capped at
8 MiB plus one overflow byte. Timeout, cancellation and uncertain cleanup refuse
success. The higher-level `llmcall.process.run(cmd, prompt, timeout, context=...)`
supports stdin and structured results, but currently lacks an output byte-limit
or bounded capture API and accumulates `communicate()` output without a cap.
Until that API exists, this boundary retains limited pipe capture while reusing
the shared Job Object implementation. There is no local tree-killer fallback.

Preparation validates an unregistered COM definition. COM may materialize
defaults/reorder fields; supplied attributes/values and action/trigger/principal
collections must survive. Settings.Enabled, the snapshot flag and embedded spec
are reconciled. Extra XML settings remain. Task.Data stores the compiled spec and
preserves previous application data as original_data; consumers that interpret
Task.Data directly need review before adoption.
Observation treats omitted Settings/Enabled as the Scheduler schema default true.
It accepts XSD true/false/1/0 with XML whitespace, rejects empty/invalid/mismatched
values, and preserves the original query XML bytes for conditional publication.
Legacy argument observation uses native CommandLineToArgvW through the Windows
boundary, including doubled literal quotes and empty arguments. Platforms without
that parser refuse conversion instead of approximating it.

Daily/weekly/monthly/interval/logon declarations, including lists, render for UTC, or for
machine-local wall-clock time when the binding's timezone is `local` (boundaries
without an offset, which the Scheduler keeps across DST).
Supported trigger dictionaries reject unrecognized fields before compilation or
rendering. Daily accepts type/at; weekly adds unique days; monthly adds unique days of the
month (1-31, every month); interval accepts exactly
one of seconds/minutes; logon accepts type. Extra Scheduler trigger semantics
require reviewed XML passthrough, which retains the complete trigger collection.
Other named zones require reviewed full XML passthrough, retaining boundaries,
triggers, settings and principal details. Initial adoption without an embedded spec
also requires XML passthrough, preventing inferred schedule changes, unless the
declaration states a structured trigger, which then replaces the live triggers. Multiple
actions, unsupported principal shapes and ambiguous trigger forms refuse. Password
and InteractiveTokenOrPassword principals return auth_pending even when a reference
exists: a trusted credential-submission adapter is still needed. No account or
logon type is substituted and no password is read.

The pure launcher renderer reuses the helper's UTF-16LE BOM, hidden Run(...,0,True)
and WScript.Quit exit propagation, plus working directory. It handles disabled
tasks and never invokes the old helper. Launcher paths participate in locking,
staging, readback and compensation; retirement removes them only after idle and
disabled validation. WScript.Shell.Run expands `%NAME%` tokens, so a well-formed
reference in `argv`, `cwd` or `source_root` names a path through an environment
variable: `argv[0]`, `cwd` and `source_root` may start with one instead of an
absolute path, an argument holding one is quoted whole, and a `cwd` holding one is
set through `ExpandEnvironmentStrings`. Any other percent sign refuses, as do
newline/NUL arguments. An unset variable stays literal and nothing substitutes a
default. A reference that expands to nothing usable makes the statement raise a
runtime error ("file not found" when Run cannot start the program, for example),
and `wscript //B` swallows such an error and exits 0, which the Scheduler records
as success. A launcher whose `cwd` holds a reference therefore sets the directory
under `On Error Resume Next` and quits 1 when it fails, and one whose `argv` holds
a reference runs `rc = shell.Run(...)` the same way, quits 1 when Run raised and
otherwise quits with the payload's exit code. Registration never executes a launcher or payload.

## Task Controller Integration

The source HTTP actions and standalone CLI share `lifecycle.load_runtime`; the
Controller calls `registry.dispatch(name, verb, reason=, runtime=)` directly.

### Explicit Private Authority

Supply all four CLI arguments, or all four environment variables. Partial CLI
arguments do not merge with environment settings. Paths must be absolute.

| CLI argument | Environment variable |
|---|---|
| `--runtime-config` | `BACKGROUND_TASK_CORE_RUNTIME_CONFIG` |
| `--private-root` | `BACKGROUND_TASK_CORE_PRIVATE_ROOT` |
| `--state-root` | `BACKGROUND_TASK_CORE_STATE_ROOT` |
| `--vault-root` | `BACKGROUND_TASK_CORE_VAULT_ROOT` |

The config schema is [the concrete runtime contract](#concrete-task-runtime).
It cannot select modules, providers or executable adapters. The caller establishes
the private roots and their access/backup policy. Missing configuration returns
`runtime_not_configured`; partial configuration returns
`incomplete_runtime_configuration`. Missing declarations, adoption, effective input
objects and corrupt/stale receipts refuse control. There is no home/repository
discovery, automatic adoption, cached authority, or public legacy write bypass.

Explicit recovery uses the same loader with `for_recovery=True`, then validates
the existing journal and protected input references. This preserves recovery when
the submitted desired file or authority pointer is missing; it does not select a
legacy writer. Config validation remains mandatory. Read/status paths do not
provision locks/state or register tasks.

### Entry Points and Outcomes

With the four authority settings provided:

```text
python -m background_task_core control --name AcmeSync --verb stop
python -m background_task_core retire-plan --name AcmeSync --reason maintenance
python -m background_task_core control --name AcmeSync --verb retire --reason maintenance
```

`control` also accepts a JSON object on stdin (or `--request FILE`):
`{"name":"AcmeSync","verb":"stop"}`. The optional `reason` is required for retire.
Names remain data, including quotes, spaces and shell punctuation. Paths,
wildcards and control characters are rejected. The root COM folder and literal
`GetTask` target are fixed. HTTP retains its loopback binding, Host allowlist,
token authentication and fresh live-name membership check before dispatch.

All control results include `schemaVersion`, `ok`, `name`, `verb`, `message`,
`before` and `after`. Errors contain a safe `error.code`/`error.field`; transport
output, XML and exception text are not exposed. CLI exits: 0 acknowledged/applied,
2 refused, 3 incomplete or uncertain.
`BACKGROUND_TASK_CORE_PYTHON` selects the caller-installed interpreter, outside runtime JSON.

| Operation | Meaning of success |
|---|---|
| enable/disable, migrated task | Committed, cleaned registration transaction; effective binding input generation advances |
| run, idle enabled task | Scheduler accepted the request; `status=run_requested`, `payload_success=null` |
| run, already running | No new run requested; `status=already_running` |
| run, disabled task | Refused; no automatic enabling |
| stop, idle task | `status=scheduler_idle`; no stop issued |
| stop, running task | Stop requested and Scheduler became idle; payload cleanup remains unverified |
| uncertain control reply/cleanup | `ok=false`, `status=cleanup_uncertain`; no automatic retry |

Stop never claims a WorkItem is cancelled or that detached payload descendants
are gone. It returns `payload_cleanup=unverified`. The fixed COM stop readback
wait is bounded at two seconds inside the existing bounded process transport.
Only an explicit `run` request can call COM `Run`.
The controller uses `llmcall.process.execution_scope`; it implements no process
supervisor, cipher, lock or argument parser.

### Console Enable and Disable of a Skill's Task

`POST /api/act` with `enable` or `disable` calls `lifecycle.console_toggle`, not the controller
directly. When the task is owned by a skill (entrypoint `skill:<skill>`), the manifest still lists
it and the skill has a companion, the choice is first written to the companion's
`automation/tasks.local.json`, then applied by the same registration transaction. The file is put
back only when the transaction provably did not take effect: it raised a `ContractError` before
writing anything (`busy`, `recovery_required`, a malformed override file), or it ended
`rolled_back`. Every other outcome, including `ok=false` with a committed or committing journal,
keeps the choice, because the next `install-skill` converges forward to it. The reply carries
`companion_recorded`. A second press while one is running is refused as `busy`.

Any other task, a secondary machine, and the CLI `control` verb take the plain controller path, so
a hand-off that disables tasks through the CLI never writes the shared companion. If the companion
cannot be located (for example its environment variable names the skill's own repository), the
press still applies to the Scheduler, and the reply says `companion_recorded=false` with
`companion_skipped=<code>`; `install-skill` for that skill fails at the same lookup, so nothing
can undo the press later. The console uses the discovered companion only, never an explicit
`--companion-root` given to `install-skill`.

### Authority and Compatibility

Legacy and migrated enable/disable/retire use the existing registration transaction
engine. Legacy ownership stays legacy; full XML controls change only enabled state,
and retirement removes active projections with protected before-images. Verified
publication advances selected ownership receipts, so repeated controls remain
usable. Run/stop stay under authority/task locks. Pending journals, changed
ownership and malformed declarations refuse. No ownership is inferred or
refreshed from a matching task name.

Retirement exposes `recovery_transaction` for protected before-images rather than
creating plaintext XML backups. `retire_plan` returns the exact registration
proposal and the linked work items.

Linked work items are queried through a fixed optional installed
`reminder_linked_items.read_linked_items` accessor and the explicit absolute
`BACKGROUND_TASK_CORE_REMINDER_DB` path. Results distinguish available, unavailable and
error; unavailable/error carry null items. No store initialization, migration,
cancellation or task-name inference occurs. The reminder owner must deliver the
read-only accessor and attest its linkage schema.

### Deleting a Task

Delete means gone for good: absent from the Scheduler, from the console's category map, and,
through the private follow-up hook, from the health watch list, the backup and the migration
plan. The deletion section of `lifecycle.py` implements it behind two authenticated POST routes.

`POST /api/task/delete/plan {name, reason}` is read-only. The name passes the same
`scheduler.task_name` gate as the Controller (spaces allowed, paths, wildcards and control
characters refused), must appear in a fresh `collect.ps1` enumeration (root path, vendor tasks
excluded), and the task must not be running. A non-empty reason is required; it goes into the
Controller's tombstone or the archive receipt. The task's actions (execute, arguments, working
directory) and its exported XML digest are captured now, before anything is unregistered.

- **Managed** (the Controller's compiled declarations name the task, compared case-insensitively
  as dispatch does): the preview is the Controller's own `retire_plan` with the real reason, and
  its `plan_revision` is kept. Apply is `lifecycle.action(name, 'retire', reason)`; the step is
  done only when the transaction is committed and a fresh root enumeration no longer lists the
  task. Whatever the Controller returns, including an exception, a timeout or `ok: false`, the
  root enumeration decides whether the task is gone: a transaction that committed but could not
  clean its staging files (`status: committed`, `cleanup_error`) is a deletion with a failed
  `authority.cleanup` step that names the transaction for `recover`, and any other Controller
  failure after which the task is absent is a failed `authority.retire` step, but still a deletion,
  so the category edit and the hook still run and the result is `partial`. The journal is read back
  separately to collect the files the transaction wrote or removed; those files, plus the
  transaction's own `current.json`, `journals/<tx>.json` and `receipts/<tx>.json` under the state
  root (written as `../` paths relative to the private root), are what the hook receives in
  `authority.files`. An unreadable journal is its own failed step. A declared task whose ownership
  proof is missing is refused, never downgraded to the unmanaged path. Authority that is configured
  but broken refuses. A console with none of the four authority settings also refuses
  (`authority_not_configured`) unless
  `BACKGROUND_TASK_CORE_DELETE_WITHOUT_AUTHORITY=1` explicitly allows treating every task as unmanaged; the
  preview then says so in its notes.
- **Unmanaged**: requires `BACKGROUND_TASK_CORE_DELETED_ARCHIVE`, the existing absolute
  `deleted-tasks` node (`data/deleted-tasks`) of the PRIVATE companion. Unset or unusable is a
  blocking reason in the preview, so no token is issued. Apply writes `<safe name>-<UTC stamp>.xml`
  (UTF-16, as the export declares) and a JSON receipt (name, reason, original actions, XML digest),
  both exclusively created, flushed and read back byte for byte, then unregisters at the root path.
  The directory is checked during preview (it must exist, be absolute and lie outside this source
  tree). Partial archives are preserved and block unregister. The name
  travels as `TC_NAME` in the environment, never inside the command text, and the same PowerShell
  call re-exports the task and refuses if its digest differs from the preview. Absence is then
  verified by a separate root enumeration that throws rather than guesses. That enumeration also
  runs when the unregister call fails or times out: a task that is gone anyway is a deletion
  (a failed `scheduler.unregister` step, result `partial`), not "still there".

The console's own category map (`BACKGROUND_TASK_CORE_CATEGORIES`, the file the page reads) loses the
name from every category's `tasks`, `taskDesc` and `taskInfo`, compared case-insensitively as the
Controller and the hook compare it. Only a map that parsed and does not list the task counts as
"nothing to edit"; a missing path or file is a `skipped` step and an unreadable file, invalid UTF-8
JSON or a document without a `categories` array is a `blocked` step, each with a note in the preview
and the result, so the result can never be `ok`. Before editing, the untouched
document must re-serialise to the original bytes under some combination of BOM, `ensure_ascii`,
indent, separators, line ending and trailing newline; if none reproduces it, the automatic edit is
refused, because a reformat would bury the one real change. A map that lists the task and cannot be
rewritten is a blocking reason, so no token is issued: once the Scheduler step has run the task can
no longer be previewed, and the hook's apply refuses while the live map still lists it, so letting
the delete through would strand every later cleanup with no console path back. The reason asks for
the entry to be removed by hand and the delete to be previewed again. The write is atomic and read
back. It runs only after the Scheduler step succeeded.

The preview carries every step with its target and status, the hook's steps, `blocking` reasons,
`notes` for things a person must handle, and `warnings` (the pipeline list in `pipelines.js` could
not be read; the category map's verdict is not `remove`; linked todos exist; or linked todos were
not checked at all, because the task is unmanaged or the Controller's linked reader was unavailable,
which is never shown as zero). A task listed on the pipeline page (`PIPELINE_DEFS` in
`pipelines.js`, read from the page itself) is a blocking reason: those tasks are the backup itself,
and the page offers no delete button for them on any tab. When nothing blocks, it also returns a single-use token valid for 300 seconds. The
token is bound to a fingerprint of the XML digest, the managed flag, the Controller plan revision,
the category file's byte digest, the hook's plan digest and the archive binding.

`POST /api/task/delete/apply {token, name}` pops the token (one use, even when refused), requires
the same name, recomputes the whole preview, and refuses with `followup_blocked`, `blocked` or
`plan_changed` before anything irreversible. Only then does the Scheduler step run. If a fresh
enumeration still lists the task, nothing else runs and the status is `failed` (HTTP 500). If the
enumeration cannot be read after the attempt, the status is `unknown` (HTTP 500): the task may be
gone, so the result asks for a refresh and never says "not deleted". Once the task is confirmed
absent the category edit and the hook's apply run; the status is `ok` only when every step and the hook report `ok`, otherwise
`partial` (HTTP 200) with a `remaining` list. A missing hook binding is `partial`, never `ok`. One
delete runs at a time; a second concurrent apply is refused with `busy`.

`remaining` names what a person still has to do. For a hook that reported `failed` it lists only the
hook steps that are `failed`, `blocked` or still `planned`, each with the hook's detail; a `skipped`
step is one the hook judged not to apply and is never listed. A hook that blocks in apply mode
(exit 2) has refused after the task was already deleted, so the step and the hook message say the
task is gone and nothing was cleaned, never "nothing changed"; `remaining` lists the hook's
`blocking` reasons. Only in that case the result also carries `followupRetry`:
`{hook, request, command, howto}`, where `request` is the exact apply request the hook was given and
`command` runs the hook on it from cmd or Git Bash (`"<python>" -B -I "<hook>" < "<request file>"`,
naming `python.exe` even when the console runs under `pythonw.exe`). The delete dialog cannot preview
a task that is gone, and the hook's apply preflight requires the task to be gone and re-checks
everything, refusing with exit 2 and no change, so feeding it the same request again is the
supported re-run once its reasons are dealt with. A hook that failed part-way (exit 1) or whose
reply was unreadable gets no retry: it may have left changes that a blind re-run would trip over,
so a person reviews first.

The page (`static/task-operations.js`) asks for the reason before it calls `/plan`, and discards a
preview whose reason was edited afterwards. Its confirm button is enabled only while the preview is
applicable, carries a token that has not expired, lists no blocking reason, and the typed name
equals the task name exactly; the name field itself stays disabled until such a preview exists. The
reason and the name sit in two forms, so Enter in the reason requests the preview and Enter in the
name confirms, and neither does anything while its button is disabled. The button's tooltip and the
line under the field say what is missing. It sends the token once: any reply, including a refusal, sends the
person back to a new preview. It waits up to 20 minutes for `/apply` instead of the page's usual
360 seconds, because the Controller and the hook may legitimately take that long; if the wait
still runs out, it says the result is unconfirmed. Afterwards it re-reads the task list whatever
the status was.

#### Follow-Up Hook Protocol

`BACKGROUND_TASK_CORE_DELETE_FOLLOWUP` holds the absolute path of a private Python script. The console runs
`[sys.executable, '-B', '-I', script]` with `PYTHONDONTWRITEBYTECODE=1`, the script's directory as
the working directory, one UTF-8 JSON document on stdin, and a timeout of 60 seconds in plan mode
and 600 seconds in apply mode. `-I` ignores `PYTHONIOENCODING`, so the hook should read
`sys.stdin.buffer` and write `sys.stdout.buffer` as UTF-8. Exit 0 means ok, 1 failed or partial,
2 blocked by preflight with nothing changed.

```json
{"schema": 1, "mode": "plan|apply",
 "task": {"name": "AcmeSync", "managed": true,
          "actions": [{"execute": "C:\\Acme\\sync.exe", "arguments": "--daily", "workingDirectory": "C:\\Acme"}]},
 "reason": "replaced by AcmeSync2",
 "categories": {"path": "C:\\Acme\\categories.json", "edited": true},
 "authority": {"transaction_id": "<id or null>", "files": ["paths relative to the private root"]}}
```

`authority` is `null` in plan mode. In plan mode `categories.edited` says whether the console will
edit the file; in apply mode, whether it did. The console never issues a token while the map lists
the task and cannot be edited, so a plan request with `edited: false` means the console found no
entry to remove (or could not read the map, which is its own blocked step); `edited: false` in apply
mode can still happen when the write itself failed. The reply on stdout (at most 1 MB):

```json
{"schema": 1, "ok": true,
 "steps": [{"id": "health", "title": "移出健康监控清单", "target": "task-health.json",
            "status": "planned|ok|failed|skipped|blocked", "detail": "…"}],
 "blocking": [], "notes": []}
```

The console distinguishes five outcomes: `not_configured`, `ok`, `blocked`, `failed` and
`unreadable`. Bad JSON, a wrong schema, an unknown step status, oversize output, a timeout, an exit
code outside 0-2, or an exit code that contradicts the reply (0 with `ok: false`, 2 without
`blocking`) are all `unreadable`, never success. A configured hook whose plan is `failed` or
`unreadable` blocks the delete. The hook's plan output should be deterministic for an unchanged
machine: it is part of the token's fingerprint.

### Export and Restore

`python -P -m background_task_core export` queries the compiled backup scope under
authority/task/resource locks. It verifies projection ownership and returns exact
observed XML, enabled state, literal root identity and generation-bound receipts.
ABSENT and FAILED are separate; FAILED makes the batch INCOMPLETE. Retired and
backup-disabled tasks appear only in excluded, without executable XML. Export
does not register. The backup owner stages and publishes a completed snapshot.

`restore-plan --request FILE` accepts `{archive, task_ids, rebinding?}`. The task
selection is explicit and nonempty. It produces a private plan with operation
restore. `restore --request PLAN --approval-revision PLAN_REVISION` consumes that
exact reviewed plan; ordinary apply cannot bypass the restore approval. Legacy
XML is restored through the same staged Scheduler adapter and compensation engine.
Migrated tasks render reviewed declarations, preserving the full XML settings
through the existing renderer. Neither path silently enables disabled exports.
The output has COMPLETED per-task receipts or an incomplete transaction; it never
returns legacy XML for an installer to register after releasing locks.

Absent targets and changed principals require reviewed rebinding keyed by task ID:
`{task_id, source_revision, target_revision, target_principal, generation,
approved: true, reason}`. Target revision fingerprints the current Scheduler
configuration. Initial ownership/adoption must already be reviewed. Legacy
principal changes require declaration conversion; password principals remain
auth_pending until the credential owner provides the existing adapter prerequisite.

Interrupted restore uses `restore-recover --transaction-id ID --approval-revision
PLAN_REVISION`. The existing journal decides completion versus compensation.
Completed recovery can reproduce receipts; a rolled-back operation requires a
fresh export/restore plan and approval. Registration success does not assert
runtime_ready or payload success.

### Installer and Source-Owner Responsibilities

Install the reviewed background-task-core, fleet_guards and llmcall artifacts into the
selected interpreter before replacing legacy scripts with these delegates.
Supply the same four authority settings to HTTP and standalone processes. The
public declarations, actual private task IDs/bindings, adoption proof and launcher
inventory must be supplied and reviewed by their source owners. No actual task
ownership is inferred by this integration.

## Reviewed Authority Reconciliation

Ordinary registration refuses a managed file whose identity or content differs
from its authority receipt. `reconcile-plan` provides a separate, explicit review
path when an external change should become the accepted file baseline.

The request is private JSON with `schemaVersion: 1`, a nonempty `reason`, a
nonempty unique list of owned `task_ids` in the maintenance scope, and `files`.
Each file entry contains its exact managed `path`,
`expected_receipt_fingerprint`, `reviewed_fingerprint`, and a nonempty `reason`.
Both fingerprints come from observations reviewed by the operator. Unknown,
duplicate, absent, unchanged and reparse paths are refused. Every other managed
file must still match its receipt. Without the explicit Scheduler review described
below, every selected task must still match its stable Scheduler definition.
Nonselected task drift is reported in
`baseline.unselected_scheduler_drift` and remains unaccepted: its original task
proof is preserved verbatim and ordinary operations on that task still refuse
drift. All tasks' current definitions remain bound to the plan, so any concurrent
definition change invalidates approval. Task execution state can change without altering that
definition, so file-only reconciliation does not require a running task to stop.

An optional `scheduler_reviews` list can explicitly accept exactly one selected
task's current definition. Its entry contains `task_id`, `name`,
`expected_receipt_identity`, `reviewed_identity`, `reviewed_fingerprint`, and a
nonempty `reason`. The task must be selected, nonhistorical, present and idle. Its
literal name and previous definition identity must match the receipt, and its
enabled value must remain unchanged. The receipt must already record an observed
root task definition. The reviewed identity and complete stable snapshot
fingerprint must both match the current observation. Its specification and
execution fields must agree with the current effective desired declaration.
Omitting this review does not authorize accepting a changed selected definition.

When effective declarations have removed an initially adopted task, the optional
`historical_task_ids` list must name exactly the ownership proofs left without a
declaration. These IDs must be unselected and their current Scheduler objects must
be absent. Supply an independently reviewed `historical_receipt_chain` in current
to initial-adoption order, with each generation's `generation`, `receipt_digest`
and `journal_fingerprint`. The sequence must match exactly. Its records, protected
inputs and predecessor before-images must agree, and each historical proof must
match its original adoption identity and name, except for the authority epoch.
The original adoption approval and protected publication images provide separate
evidence for that origin. Duplicate names, missing history and declarations
without ownership proofs are refused. The supplied sequence is an explicit review
input; the tool cannot prove that editable predecessor links enumerate every past
transaction. This review preserves the original proofs and creates no retirement
record.

Run `reconcile-plan --request <private-review.json>` with the four explicit runtime
arguments. It only reads and returns a plan whose `approval_revision` binds the
review, existing receipt and pointer, parsed and raw runtime configuration,
desired file, effective inputs, managed files and Scheduler observations.
Historical review also binds the ancestry files and original protected inputs.
Review the complete result, then pass it to
`reconcile-apply --request <private-plan.json> --approval-revision <digest>`.
The CLI does not infer approval from the review's reasons.

Apply takes the existing authority and file locks, plus the explicitly reviewed
task's lock when present, and rechecks the approved
observations. It saves the actual current before-images in the protected vault,
then publishes a new immutable receipt and its conditional generation pointer.
The original effective-input contents, authority epoch and all existing managed
files remain unchanged. File-only reconciliation preserves every task proof.
An explicit Scheduler review updates only that task's definition identity in the
new receipt; all other fields and all unselected and historical proofs remain
unchanged. The reviewed task's protected before-image includes its full idle
observation, and the journal binds that exact evidence reference. Apply rechecks
the review at each completion checkpoint. It makes no Scheduler writes, stages no
launcher, and neither recreates nor enables a task. Any subsequent declaration
change requires an ordinary registration plan and its separate apply.

If interrupted, `runtime-status` and ordinary `recover` identify
`reconcile-resume`. Resume requires the transaction ID and the exact original
approval revision. It verifies the pinned evidence and derives the only allowed
completion receipt before continuing. It checks the complete ownership map and
the reviewed task's exact before-image reference when that review is present.
It never invokes ordinary compensation:
the recorded file images are the reviewed external edits, not earlier contents
that may be restored. A completed transaction can be queried again without
requiring later legitimate file changes to revert.

These guarantees use the same cooperative directory and locking assumptions as
the registration runtime. Protected objects may remain if a process dies after
a vault write but before its journal update; recovery does not delete objects
whose ownership was never journaled. Plans, receipts and diagnostic output
belong in private runtime storage and must not be added to the tool repository.

## Scheduler Preparation and Readback

Windows has two serializers here: an in-memory `ITaskDefinition.XmlText` and the
registered task's `Xml`. The latter can omit schema defaults, reorder schema
fields, shorten durations, and add an action context. A prepared definition's
bytes are therefore not a prediction of the registered task's bytes.

The Windows adapter reparses each scoped readback through the same in-memory COM
interface used in preparation. This supplies defaults and schema ordering for
the XML version on the installed OS. There is no Python table of default setting
values and no second task-schema implementation. An explicit-input preservation
check runs before accepting this result: COM must retain supplied fields,
attributes, principal details, comments, unknown content, and ordered action and
trigger collections. Unsupported XML or discarded comments cause a conflict
before publication. The caller's XML is kept unchanged.

The remaining representation rules are deliberately narrow:

* Fixed day/hour/minute/second duration spellings compare by exact decimal
  seconds, only in known Scheduler duration fields. Months and years remain
  distinct, as do duration-looking strings in unknown fields. Long fractional
  values are never rounded.
* Missing `Actions.Context` resolves to the sole principal's explicit ID. An
  explicit context or an ambiguous principal collection is retained.
* XML formatting whitespace and CDATA spelling do not distinguish definitions.
  Leaf data, comments, processing instructions and unknown element order do.

`UseUnifiedSchedulingEngine` is a semantic setting. False and true never compare
equal. The observed Windows registration path changed this flag on a newly
rendered v1.4 definition whose in-memory COM default was false. New definitions
explicitly request v1.4 with unified scheduling enabled. The registration
plan must display that choice. Existing and passthrough definitions retain their
version and engine setting. A later native non-equivalent change causes conflict;
it cannot be explained away as a missing default. In particular, this observation
does not establish a rule for all v1.2/v1.3 tasks or all Windows releases.

Prepared snapshots carry `prepared: true` and `candidate_identity`. Readback
computes the candidate identity independently through COM while retaining the
original raw XML and observed identity. Only comparison with a prepared snapshot
may use the candidate identity. Two observed snapshots still compare exactly.
The raw XML CAS inside the fixed COM publish operation remains in force. When a
prepared predecessor matches, the adapter supplies the exact freshly observed
bytes to that CAS; it never supplies an unchecked post-write hash.

The journal must use `scheduler.same_candidate` in addition to its exact
Scheduler comparison. That covers a crash after native publication but before
readback or a receipt: the durable prepared candidate can recognize only the
equivalent object. An engine, action, trigger, principal, unknown-field or data
edit cannot be adopted. Receipts continue binding the observed identity, and
effective-input documents remain protected separately from Scheduler output.
