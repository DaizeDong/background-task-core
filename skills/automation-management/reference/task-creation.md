# Creating Scheduled Tasks

Load before declaring, installing or retiring a scheduled task. The manifest contract comes first, then the procedure around it and the Task Scheduler settings catalog.

## Tasks That Ship with a Skill

A skill that needs scheduled tasks declares them in its own repository, and one command installs them through the registration authority. Nobody edits the authority's desired declarations by hand for a skill's tasks, and a machine gets exactly the tasks of the skills it has.

The invariant: every task a skill owns is declared once, in `automation/tasks.json` of that skill. Machine choices (enabled, a different time, a console category) live once, in the skill's private companion. The authority's desired file, generated launcher, projections and receipt are derived from those two files by `install-skill`.

### The Manifest: `<skill root>/automation/tasks.json`

Public, so it holds no machine value: paths go through `${SKILL_ROOT}`, `${COMPANION_ROOT}`, `${LOCAL_ROOT}` (health checks only) or a Windows `%NAME%` reference, never a home directory, account or SID.

| Field | Required | Meaning |
| --- | --- | --- |
| `schemaVersion` | yes | `1` |
| `skill` | yes | The skill's repository name. It names the companion (`<SKILL>_CONFIG`, hyphens become underscores) and marks ownership. |
| `tasks[].id` | yes | Stable full task ID `component/name`. A task that already exists keeps its current ID, even when the component part is not the skill's name. A retired ID is never reused. |
| `tasks[].name` | yes | The Task Scheduler name, unique on the machine. |
| `tasks[].purpose` | yes | One sentence; it becomes the console description unless the companion's `description` overrides it. The console shows it as written, so write it in Chinese (about 15 to 45 characters: what it does, how often, whether it only reports). Only the console reads it; the Windows Task Scheduler's own Description field is never written. |
| `tasks[].enabled` | yes | `true` to create the task enabled, `false` for an opt-in task. |
| `tasks[].trigger` | yes | `{"type": "daily", "at": "HH:MM"}`, `{"type": "weekly", "at": "HH:MM", "days": ["mon", ...]}`, `{"type": "monthly", "at": "HH:MM", "days": [1, ...]}` (days of the month, every month), `{"type": "interval", "minutes": N}` (or `seconds`), `{"type": "logon"}`, or a list of these. |
| `tasks[].timezone` | no | `local` (default: wall-clock time on this machine, across DST) or `UTC`. |
| `tasks[].argv` | yes | Command and arguments. `argv[0]` is a `%NAME%` reference or `${...}` placeholder followed by a path. |
| `tasks[].cwd` | no | Working directory, default `${SKILL_ROOT}`. |
| `tasks[].kind` | no | `oneshot` (default), `daemon` or `dispatcher`. |
| `tasks[].run_level` | no | `LeastPrivilege` (default) or `HighestAvailable`. The task always runs as the installing user with an interactive token. |
| `tasks[].power` | no | `disallow_start_on_batteries`, `stop_on_batteries`, `wake_to_run`; each defaults to `false`. |
| `tasks[].timeout_seconds` | yes | Scheduler execution limit; `0` for none. |
| `tasks[].concurrency` | no | `IgnoreNew` (default), `Parallel`, `Queue` or `StopExisting`. |
| `tasks[].backup` | no | Default `true`: the task is in the `TaskNames` projection, so this repository's `BackgroundTaskCoreXmlExport` task (`windows/export-task-xml.ps1`) exports its XML to the companion's `task-exports` node daily. |
| `tasks[].checks` | no | `[{"id", "required", "health": {...}}]`. `health` is the task-health row (`label`, `max_age_hours`, `artifact`, `ok_exit_codes`, ...); `${...}` in it becomes a `~/` path. |

Synthetic example:

```json
{
  "schemaVersion": 1,
  "skill": "acme-skill",
  "tasks": [
    {
      "id": "acme-skill/acmesync",
      "name": "AcmeSync",
      "purpose": "Nightly sync of the example inbox.",
      "enabled": true,
      "trigger": {"type": "daily", "at": "03:15"},
      "argv": ["%ProgramData%\\miniconda3\\pythonw.exe", "${SKILL_ROOT}/scripts/sync.py", "--config", "${COMPANION_ROOT}"],
      "timeout_seconds": 900,
      "checks": [{"id": "output", "required": true,
                  "health": {"label": "acme sync (daily 03:15)", "max_age_hours": 26,
                             "artifact": "${COMPANION_ROOT}/data/last-ok.stamp"}}]
    }
  ]
}
```

### Variables

`${SKILL_ROOT}` is written into the declaration as `%USERPROFILE%\<path of the skill root under the profile>`; a skill root outside the user profile is refused. `${COMPANION_ROOT}` is written as `%<SKILL>_CONFIG%`, so `acme-skill` uses `%ACME_SKILL_CONFIG%`. Every `%NAME%` the declaration ends up with must be set in the process, user or machine environment when `install-skill` runs, and `<SKILL>_CONFIG` must name the same directory as the resolved companion; otherwise the command refuses with `variable_unset` or `companion_variable_mismatch`. The Scheduler expands the references when the task starts, so the registered task and its launcher name no machine path. `${LOCAL_ROOT}` is the machine-local root of the skill's `layout.json` (`%LOCALAPPDATA%/skill-local/<skill>-<id8>`); it is allowed only in a health check's `artifact`, which the monitor reads as an absolute path, and a skill without `layout.json` is refused with `local_root_unavailable`.

### The Companion Override: `<companion root>/automation/tasks.local.json`

Optional and private. It is the `automation` part of the companion skeleton, selected in the skill's `layout.json`.

```json
{"schemaVersion": 1, "tasks": {"acme-skill/acmesync": {"enabled": false, "trigger": {"type": "daily", "at": "04:40"}, "category": "maintenance"}}}
```

Allowed per task: `enabled`, `trigger`, `timezone`, `timeout_seconds`, `power`, `run_level`, `category` (an existing console category ID; default is the task's current category, else `uncategorized`) and `description`. A key for a task the manifest does not declare refuses.

### The Command

```text
python -m background_task_core install-skill --skill-root <abs path> [--companion-root <abs path>]
    [--enable keep|hold|declared] [--dry-run]
    --runtime-config CONFIG --private-root PRIVATE --state-root STATE --vault-root SECRETS
```

The four runtime arguments are the installed runtime's, from the companion's `config/machines/<CLAUDE_MACHINE_ID>.json` `runtime` group, as for every other authority command. On the installed generation the call is `<runtime/python> -I -B <runtime/installed_root>\launch.py -m background_task_core install-skill ...`. Without `--companion-root` the companion is found by `fleet_guards.runtime.companion_resolver`.

What it does, in order:

1. Reads the manifest (no manifest: reports `"manifest": false` and changes nothing) and the companion override, and builds one component task entry and one private binding per task. The entry's `entrypoint` is `skill:<skill>`, which is how later runs know the task belongs to this skill.
2. Refuses if a registration journal is pending. Writes the entries and bindings into the authority's desired file, gives each task a generated launcher `launchers/<Name>.vbs` in the runtime configuration, and drops the task's machine override so the binding is the single source.
3. For each task: a missing task gets a creation check first (an equivalent declared action under another ID refuses with `equivalent_task_exists`); then `registration-plan` and `apply`, with `--migrate` until the task is declaration-owned. A task whose live definition, launcher and projections already match is left alone. Any refusal is reported for that task and the others continue.
4. Retires, through the authority, every task this skill installed earlier that the manifest no longer lists. The declaration stays in the desired file with its tombstone, so the ID cannot come back.

Enabled state: `keep` (default) never silently enables or pauses an existing task; a new task gets the companion's `enabled`, else the manifest's. A companion `enabled` is an owner decision and is applied to existing tasks too. `hold` registers everything disabled (a new machine during the parallel period). `declared` applies the companion or manifest value to every task (activation after review).

The console's Enable and Disable buttons leave the same record. For a task whose skill has a companion, the button first sets `enabled` for that task in `automation/tasks.local.json` (other keys and tasks are kept), then applies it through the registration transaction, and puts the file back only if the transaction was refused or rolled back. A skill without a companion, a task its manifest no longer lists, a secondary machine and the command line `control` verb change only the Scheduler and the authority's records, as before. After a press the override pins the state: `keep` applies it to the existing task, so change it with the button or by editing the override, not with the CLI `control` verb.

`--dry-run` writes nothing: it compiles the merged declarations the way registration does and prints each task's declaration (without the account SID), its launcher, and whether it would be created, updated, checked or retired.

Output is one JSON object; each task row has `task_id`, `name`, `enabled`, `action` (`created`, `updated`, `unchanged`, `enabled`, `disabled`, `retired` or `refused`) and, when refused, `code`. Exit 0 when nothing was refused, 3 when a task was refused, 2 when the input was rejected before anything changed. Running it again after success reports every task `unchanged`.

### Restore

A new machine runs it from the owner's restore procedure after the repositories are cloned: `install-skill --enable hold` for every cloned repository that has `automation/tasks.json`, then again with `--enable declared` when the owner activates tasks after review. These tasks need no entry in a separate per-task restore table; the manifest is their declaration.

### Limits

The account is the installing user. Registration state lives in the shared private companion, so a second machine whose receipt names definitions it does not have refuses those tasks with `scheduler_ownership_changed` until its own authority is set up; the refusal is per task.

## Creating a Scheduled Task

How a new Windows scheduled task gets onto a machine that runs this authority. The manifest
contract is [skill-tasks.md](#tasks-that-ship-with-a-skill); the producer contract is
[task-registration.md](registration.md). This page is the procedure around them and the
settings catalog. Vendor tasks that came with installed software are out of scope.

### Invariants

1. Every task is declared once: a skill's task in that skill's `automation/tasks.json`, machine
   choices in its private companion's `automation/tasks.local.json`. A task that belongs to no
   skill is declared in the authority's private bootstrap `desired.json`. There is no second task
   list anywhere; the backup allow-list (`projections/TaskNames.ps1`) and the health watch list are
   projections of the registration.
2. Nothing registers a task except this authority. No `Register-ScheduledTask`, no `schtasks`, no
   hand-written `.vbs`; the authority generates the hidden launcher.
3. A task's health artifact is written only on its success path. A file the failure path also
   writes cannot prove success and must not be declared as the artifact.
4. "Clean" and "checked nothing" are different outputs. Any check that enumerates tasks fails when
   it enumerates zero.
5. Retirement goes through the authority, which also removes the task from every projection.

### Procedure

1. **Name.** Unique under the Task Scheduler root, prefixed by its family so the console groups it.
   `Get-ScheduledTask -TaskName <name> -ErrorAction SilentlyContinue` returns nothing.
2. **Choose settings.** Pick every field from the catalog below; "use the default" is not an
   answer, because several defaults are traps on a laptop.
3. **Declare and install.**
   - A skill's task: write `automation/tasks.json`, then run
     `python -m background_task_core install-skill --skill-root <skill> --dry-run`, read the
     declarations it would write, and run it again without `--dry-run` (with the four root
     arguments from the launcher binding's `runtime` section). It writes the desired and runtime
     config, generates the launcher, runs creation-check, registration-plan and apply per task,
     and retires tasks removed from the manifest. A second run reports `unchanged`.
   - A task outside any skill: declare it in the bootstrap `desired.json` (a `components` task and
     a `bindings.tasks` binding; `argv`, `cwd` and `source_root` as `%NAME%` paths only) with a
     `launchers/<name>.vbs` entry in `runtime-config.json`, then run
     `registration-plan --task-id <id>` and `apply --request <plan> --expected-revision <input_revision>`.
   - An existing task without an ownership receipt (created by hand), or a managed task changed
     outside the authority (`scheduler_ownership_changed`), is adopted with
     `registration-plan --replace-identity task-definition:<sha256> --reason <why>`.
   - The authority refuses to rewrite a running task. Stop a daemon first; stopping ends only
     `wscript`, so end the payload process by its PID, apply, then `control --name <name> --verb run`,
     all before its next trigger.
   - Run the registration CLI from this repository's source (`PYTHONPATH=<checkout>/scripts`) with
     the installed generation's Python 3.11: from Python 3.12 on, Windows `st_ino` values differ,
     so another interpreter computes file identities that match no receipt.
4. **Health.** Give the task a `checks[].health` row in the manifest (`label`, `max_age_hours`,
   `artifact`, `artifact_max_age_hours`, `ok_exit_codes` when exit codes encode a verdict). A task
   watched by something else declares `watched_elsewhere` with the reason; an exception is
   declared, never the result of a name the checker did not match.
5. **Run once.** `apply` returns `status=committed`; `Get-ScheduledTask` shows the generated
   launcher action; `control --name <name> --verb run` runs it, and `LastTaskResult` plus the
   artifact show the result.
6. **Checker.** `windows/task-registry-check.ps1` asserts that every active self-installed task is
   in the scheduler, the backup allow-list and the health list, and that `.log` artifacts declare
   their semantics. The health monitor runs it every round. It does not check settings drift yet;
   the catalog below is applied by hand.

Merging tasks: the surviving task keeps one of the original task IDs, the others are retired.
Retiring: the console's delete flow (`/api/task/delete/plan`, then `/apply`) retires through the
authority and cleans the category, health list and exported XML. It requires the previous
registration transaction to be committed.

Generated launchers wait for the payload, so exit code and duration are the payload's. A process
the payload starts detached is outside that wait.

### Settings Catalog

Defaults measured from `(New-ScheduledTaskSettingsSet)` on Windows 11.

#### Defaults That Bite

| Setting | Default | Set to | Why |
|---|---|---|---|
| `DisallowStartIfOnBatteries` | True | False (`-AllowStartIfOnBatteries`) | On battery the task refuses to start |
| `StopIfGoingOnBatteries` | True | False (`-DontStopIfGoingOnBatteries`) | Unplugging kills a running task |
| `StartWhenAvailable` | False | True | A trigger missed while asleep or off is skipped for good |
| `ExecutionTimeLimit` | PT72H | the task's real duration | 72 hours is no limit; `PT0S` also means unlimited |
| `MultipleInstances` | IgnoreNew | usually keep | Scope is one task, not across tasks; `Queue` serializes, `Parallel` runs side by side |
| `Priority` | 7 | 7 or 8 | 7 is already below normal |
| `IdleSettings.StopOnIdleEnd` | True | False | Touching the machine can kill the task even with `RunOnlyIfIdle=False` |

#### Other Settings

`AllowDemandStart` (True), `AllowHardTerminate` (True), `Compatibility` (3), `DeleteExpiredTaskAfter`
(null), `Enabled` (True), `Hidden` (False), `RunOnlyIfIdle` (False), `RunOnlyIfNetworkAvailable`
(False), `WakeToRun` (False), `RestartCount` (0), `RestartInterval` (null),
`DisallowStartOnRemoteAppSession` (False), `UseUnifiedSchedulingEngine` (True), `volatile` (False).
`IdleSettings`: `IdleDuration` (PT10M), `WaitTimeout` (PT1H), `RestartOnIdle` (False).
`MaintenanceSettings` is null by default (`Period`, `Deadline`, `Exclusive`).

The cmdlet parameters have inverted names: the CIM properties `AllowDemandStart`,
`AllowHardTerminate`, `DisallowStartIfOnBatteries`, `StopIfGoingOnBatteries`, `StopOnIdleEnd`,
`Enabled` are set by `-DisallowDemandStart`, `-DisallowHardTerminate`, `-AllowStartIfOnBatteries`,
`-DontStopIfGoingOnBatteries`, `-DontStopOnIdleEnd`, `-Disable`. Compare read-back values by CIM
property name. `UseUnifiedSchedulingEngine` and `volatile` have no cmdlet parameter.

#### Triggers

`New-ScheduledTaskTrigger` covers `-Once`, `-Daily`, `-Weekly`, `-AtStartup`, `-AtLogOn`. The CIM
layer also has `MonthlyTrigger`, `MonthlyDOWTrigger`, `IdleTrigger`, `EventTrigger`,
`RegistrationTrigger` and `SessionStateChangeTrigger`, reachable only through `New-CimInstance` or
XML. Every trigger has its own `ExecutionTimeLimit`, separate from the task's. A `Repetition` with a
`Duration` stops repeating for good when the duration ends; for endless repetition leave
`Duration` unset.

#### Principal

`RunLevel`: `Limited` (default) or `Highest`. `LogonType`: `None`, `Password`, `S4U`, `Interactive`,
`Group`, `ServiceAccount`, `InteractiveOrPassword`. Tasks on one machine do not share one SID and
integrity level; a lock shared across an elevated and a normal task has to allow for that.
