# Configuration

Everything background-task-core reads from its private companion. The schema is
[config.schema.json](config.schema.json); the blocks below are generated from it, the storage
contract and the migrations, and the prose around them covers workflows.

The configuration is one document per machine, `config/machines/<CLAUDE_MACHINE_ID>.json`, because
every value is a path on that machine. Its groups say what each path is for: the installed runtime
of the registration authority, the console's database and category map, the health inputs, the
delete hooks, the optional work view, the maintenance sources and the model-call files. A null field
is an unconfigured source, and the view that reads it says NOT CHECKED rather than zero.

## How the Launchers Read It

Every Windows entrypoint in `windows/` dot-sources `background-task-core-binding.ps1`. It checks the
companion's stamp, selects the machine document by `CLAUDE_MACHINE_ID`, rejects unknown groups and
fields, and exports each field under the launcher variables listed in its notes below; the Python
package reads those variables. The field list comes from the schema itself, so a field added there is
exported without editing the script.

- A process that already has all seven runtime variables set uses them and the variables already in
  its environment instead of the file, as a complete set; a partial set is refused.
- `-BindingFile <path>` names another machine document explicitly; it skips the stamp check.
- The console port is a launcher argument (`-Port`, default 8787), not a setting.
- Run without a launcher, `python -m background_task_core ...` reads the same variables from its own
  environment, and the categories fallback is the companion's `config/categories.json`.

## First Setup

<!-- generated:config-setup -->
Discovery: `--config-dir`, then `BACKGROUND_TASK_CORE_CONFIG`, then `BACKGROUND_TASK_CORE_DATA_DIR` when it ends in `data`, then a proven sibling `background-task-core-config`.

```bash
python skills/automation-management/scripts/config_cli.py init --config-dir <private-clone>
python skills/automation-management/scripts/config_cli.py doctor
```
<!-- /generated:config-setup -->

To add a machine, write its document with `set`, one field at a time; the seven `runtime` fields and
`console/database` are required, and each `set` validates the file:

```bash
python skills/automation-management/scripts/config_cli.py set machines:<id> /runtime/python <path>
python skills/automation-management/scripts/config_cli.py set machines:<id> /console/database <path>
python skills/automation-management/scripts/config_cli.py doctor
```

Then run `python -m background_task_core runtime-status` with the four runtime roots to check the
authority, and `python -m background_task_core ingest` to fill the database.

## Documents

<!-- generated:config-documents -->
| Document | Path | Shape | Activity |
|---|---|---|---|
| `machines` | `config/machines/*.json` | collection, one file per item | always active |
<!-- /generated:config-documents -->

## Fields

<!-- generated:config-fields -->
### `machines`

Each file `config/machines/*.json` is one item; the file name is its key.

| Pointer | Type | Default | Scope | Override | Description |
|---|---|---|---|---|---|
| `/runtime` | group | always active | | | The installed runtime the launcher resolves; every entrypoint needs all seven. |
| `/runtime/python` | string | required | per-machine |  | Base interpreter that runs the installed launcher. Path: external. |
| `/runtime/artifact_resolver` | string | required | per-machine |  | Runtime bootstrap archive that resolves the installed artifacts. Path: external. |
| `/runtime/installed_root` | string | required | per-machine |  | Installed generation root that holds launch.py and current.json. Path: external. |
| `/runtime/runtime_config` | string | required | per-machine |  | Reviewed Controller configuration file of the registration authority. Path: external. |
| `/runtime/private_root` | string | required | per-machine |  | Declaration root of the registration authority. Path: external. |
| `/runtime/state_root` | string | required | per-machine |  | Journal, receipt and pointer root of the registration authority. Path: external. |
| `/runtime/vault_root` | string | required | per-machine |  | Encrypted before-image root of the registration authority. Path: external. |
| `/console` | group | always active | | | The console's read model and category map. |
| `/console/database` | string | required | per-machine |  | Existing SQLite file the ingester writes and the page reads; the launcher never creates or migrates it. Path: external. |
| `/console/categories` | string or null | `null` | per-machine |  | Category map file; null reads the categories asset in the companion, and a missing file reads unconfigured. Path: external. |
| `/console/conversation_cache` | string or null | `null` | per-machine |  | Conversation component cache file; null rescans every transcript on the first load of each page. Path: external. |
| `/health` | group | always active | | | Inputs of the health and coverage columns; each null source reads NOT CHECKED. |
| `/health/watch_list` | string or null | `null` | per-machine |  | Health watch list in the task-health.json shape; null leaves the health-coverage column NOT CHECKED. Path: external. |
| `/health/backup_allowlist` | string or null | `null` | per-machine |  | PowerShell file with the $TaskNames backup allow-list; null leaves the backup-coverage check NOT CHECKED. Path: external. |
| `/health/history_log` | string or null | `null` | per-machine |  | Health monitor poll-observation log; null leaves the observation columns NOT CHECKED and ingest skips the health half. Path: external. |
| `/health/status_snapshot` | string or null | `null` | per-machine |  | Captured component observations; null leaves component health unchecked. Path: external. |
| `/health/catalog_snapshot` | string or null | `null` | per-machine |  | Captured component catalog; null leaves the catalog inventory unchecked. Path: external. |
| `/deletion` | group | always active | | | What a console task delete does around the Scheduler step. |
| `/deletion/followup_hook` | string or null | `null` | per-machine |  | Private follow-up hook run after the Scheduler step; null still deletes and reports the result as partial. Path: external. |
| `/deletion/unmanaged_archive` | string or null | `null` | per-machine |  | Directory that keeps an unmanaged task's XML and receipt before deletion; null blocks deleting unmanaged tasks. Path: external. |
| `/work` | group | off while absent | | | The shared work records view; off while absent, and when present it needs both the reader and its database. |
| `/work/reminder_cli` | string | required | per-machine |  | The reminder owner's reminder.py, which reads and writes work records. Path: external. |
| `/work/reminder_db` | string | required | per-machine |  | Existing work database; the console and the reminder child process both use it. Path: external. |
| `/work/reminder_companion` | string or null | `null` | per-machine |  | The reminder owner's companion root, handed to the reminder child process; null lets the child resolve its own. Path: external. |
| `/work/agent_runs` | string or null | `null` | per-machine |  | Agent run directory handed to the reminder child process; null keeps the child's own default. Path: external. |
| `/work/action_workspace` | string or null | `null` | per-machine |  | Private directory for agent workspaces; null makes automatic todo actions unavailable. Path: external. |
| `/work/agent_task_id` | string or null | `null` | per-machine |  | Registered owner/task id of the agent tick that an accepted agent action runs at once; null disables the agent offer. |
| `/maintenance` | group | always active | | | Sources of the maintenance components; each null source reads NOT CHECKED and offers no action. |
| `/maintenance/skills_dir` | string or null | `null` | per-machine |  | Skills directory shown in the skills panel. Path: external. |
| `/maintenance/skill_archive` | string or null | `null` | per-machine |  | Where archived skills go; null hides the archive button. Path: external. |
| `/maintenance/memory_dir` | string or null | `null` | per-machine |  | Memory directory shown in the memory panel. Path: external. |
| `/maintenance/memory_archiver` | string or null | `null` | per-machine |  | Existing memory archiver script; null hides the archive button. Path: external. |
| `/maintenance/repos_dir` | string or null | `null` | per-machine |  | Directory of git repositories shown in the repository panel. Path: external. |
| `/maintenance/visibility_table` | string or null | `null` | per-machine |  | JSON object keyed by lowercase owner/repo with PUBLIC or PRIVATE; null reads every visibility as unknown. Path: external. |
| `/maintenance/identities_table` | string or null | `null` | per-machine |  | Table of login\|display name\|commit email lines; null leaves the account-match column NOT CHECKED. No address is ever rendered. Path: external. |
| `/maintenance/codex_home` | string or null | `null` | per-machine |  | Home directory of a second agent CLI; null leaves that half of the maintenance view NOT CHECKED. Path: external. |
| `/maintenance/plugin_cache` | string or null | `null` | per-machine |  | Plugin cache directory; null leaves the cache row NOT CHECKED and nothing deletable. Path: external. |
| `/maintenance/sessions_dir` | string or null | `null` | per-machine |  | Session transcript directory and root of the conversation chain; null makes export and fork refuse. Path: external. |
| `/maintenance/claude_cli` | string or null | `null` | per-machine |  | CLI used for plugin actions; null searches PATH. Path: external. |
| `/llm` | group | always active | | | Where the model-call view reads the ledger and writes the fallback chain. |
| `/llm/ledger` | string or null | `null` | per-machine |  | Append-only call ledger; null uses LLMCALL_LEDGER, else every lane under the llmcall data directory. Path: external. |
| `/llm/chain` | string or null | `null` | per-machine |  | File the call view writes the fallback-chain order into; null uses chain.txt under the llmcall runtime root. Path: external. |
| `/llm/llmcall_companion` | string or null | `null` | per-machine |  | The llmcall companion root, handed to the processes the console starts; null lets llmcall resolve its own. Path: external. |

- `/runtime/python`: Launcher variable: `BACKGROUND_TASK_CORE_PYTHON`. Synthetic example: `"C:/Acme/runtime/python/python.exe"`.
- `/runtime/artifact_resolver`: Launcher variable: `BACKGROUND_TASK_CORE_ARTIFACT_RESOLVER`. Synthetic example: `"C:/Acme/runtime/runtime-bootstrap.pyz"`.
- `/runtime/installed_root`: Launcher variable: `BACKGROUND_TASK_CORE_INSTALLED_ROOT`. Synthetic example: `"C:/Acme/runtime/installed"`.
- `/runtime/runtime_config`: Launcher variable: `BACKGROUND_TASK_CORE_RUNTIME_CONFIG`. Synthetic example: `"C:/AcmePrivate/authority/runtime-config.json"`.
- `/runtime/private_root`: Launcher variable: `BACKGROUND_TASK_CORE_PRIVATE_ROOT`. Synthetic example: `"C:/AcmePrivate/declarations"`.
- `/runtime/state_root`: Launcher variable: `BACKGROUND_TASK_CORE_STATE_ROOT`. Synthetic example: `"C:/AcmePrivate/data/registration"`.
- `/runtime/vault_root`: Launcher variable: `BACKGROUND_TASK_CORE_VAULT_ROOT`. Synthetic example: `"C:/AcmePrivate/secrets/vault"`.
- `/console/database`: Launcher variable: `BACKGROUND_TASK_CORE_DB`. Synthetic example: `"C:/AcmeLocal/console/console.sqlite3"`.
- `/console/categories`: Launcher variable: `BACKGROUND_TASK_CORE_CATEGORIES`. Synthetic example: `"C:/AcmePrivate/projections/categories.json"`.
- `/console/conversation_cache`: Launcher variable: `BACKGROUND_TASK_CORE_CONVO_CACHE`. Synthetic example: `"C:/AcmeLocal/conversation-cache.json"`.
- `/health/watch_list`: Launcher variable: `BACKGROUND_TASK_CORE_HEALTH`. Synthetic example: `"C:/AcmePrivate/projections/task-health.json"`.
- `/health/backup_allowlist`: Launcher variable: `BACKGROUND_TASK_CORE_ALLOWLIST`. Synthetic example: `"C:/AcmePrivate/projections/TaskNames.ps1"`.
- `/health/history_log`: Launcher variable: `BACKGROUND_TASK_CORE_HISTORY`. Synthetic example: `"C:/AcmeLogs/task-health-monitor.log"`.
- `/health/status_snapshot`: Launcher variable: `BACKGROUND_TASK_CORE_STATUS_SNAPSHOT`. Synthetic example: `"C:/AcmeLocal/observations/status-snapshot.json"`.
- `/health/catalog_snapshot`: Launcher variable: `BACKGROUND_TASK_CORE_CATALOG_SNAPSHOT`. Synthetic example: `"C:/AcmePrivate/observations/catalog-snapshot.json"`.
- `/deletion/followup_hook`: Launcher variable: `BACKGROUND_TASK_CORE_DELETE_FOLLOWUP`. Synthetic example: `"C:/AcmePrivate/data/delete-hook/delete_followup.py"`.
- `/deletion/unmanaged_archive`: Launcher variable: `BACKGROUND_TASK_CORE_DELETED_ARCHIVE`. Synthetic example: `"C:/AcmePrivate/data/deleted-tasks"`.
- `/work/reminder_cli`: Launcher variable: `BACKGROUND_TASK_CORE_REMINDER_CLI`. Synthetic example: `"C:/Acme/reminder/scripts/reminder.py"`.
- `/work/reminder_db`: Launcher variables: `BACKGROUND_TASK_CORE_REMINDER_DB`, `SCHEDULE_DB_PATH`. Synthetic example: `"C:/AcmePrivate/reminder/db.sqlite3"`.
- `/work/reminder_companion`: Launcher variable: `SCHEDULE_REMINDER_CONFIG`. Synthetic example: `"C:/AcmePrivate/reminder-companion"`.
- `/work/agent_runs`: Launcher variable: `AGENT_CENTER_RUNS`. Synthetic example: `"C:/AcmePrivate/reminder-companion/agent-runs"`.
- `/work/action_workspace`: Launcher variable: `BACKGROUND_TASK_CORE_ACTION_WORKSPACE`. Synthetic example: `"C:/AcmePrivate/todo-actions"`.
- `/work/agent_task_id`: Launcher variable: `BACKGROUND_TASK_CORE_AGENT_TASK_ID`. Synthetic example: `"acme-reminder/tick"`.
- `/maintenance/skills_dir`: Launcher variable: `BACKGROUND_TASK_CORE_SKILLS`. Synthetic example: `"C:/AcmeHome/.agent/skills"`.
- `/maintenance/skill_archive`: Launcher variable: `BACKGROUND_TASK_CORE_SKILL_ARCHIVE`. Synthetic example: `"C:/AcmeHome/.agent/skills-archive"`.
- `/maintenance/memory_dir`: Launcher variable: `BACKGROUND_TASK_CORE_MEMORY`. Synthetic example: `"C:/AcmeHome/.agent/memory"`.
- `/maintenance/memory_archiver`: Launcher variable: `BACKGROUND_TASK_CORE_MEMORY_ARCHIVER`. Synthetic example: `"C:/AcmeHome/.agent/scripts/archive_memory.py"`.
- `/maintenance/repos_dir`: Launcher variable: `BACKGROUND_TASK_CORE_REPOS`. Synthetic example: `"C:/AcmeCode"`.
- `/maintenance/visibility_table`: Launcher variable: `BACKGROUND_TASK_CORE_VISIBILITY`. Synthetic example: `"C:/AcmeHome/visibility.json"`.
- `/maintenance/identities_table`: Launcher variable: `BACKGROUND_TASK_CORE_IDENTITIES`. Synthetic example: `"C:/AcmeHome/identities.conf"`.
- `/maintenance/codex_home`: Launcher variable: `BACKGROUND_TASK_CORE_CODEX`. Synthetic example: `"C:/AcmeHome/.second-agent"`.
- `/maintenance/plugin_cache`: Launcher variable: `BACKGROUND_TASK_CORE_PLUGIN_CACHE`. Synthetic example: `"C:/AcmeHome/.agent/plugins/cache"`.
- `/maintenance/sessions_dir`: Launcher variable: `BACKGROUND_TASK_CORE_SESSIONS`. Synthetic example: `"C:/AcmeHome/.agent/projects"`.
- `/maintenance/claude_cli`: Launcher variable: `BACKGROUND_TASK_CORE_CLAUDE`. Synthetic example: `"C:/AcmeHome/bin/agent.exe"`.
- `/llm/ledger`: Launcher variable: `BACKGROUND_TASK_CORE_LLMCALL_LEDGER`. Synthetic example: `"C:/AcmePrivate/llmcall/ledger.jsonl"`.
- `/llm/chain`: Launcher variable: `BACKGROUND_TASK_CORE_LLMCALL_CHAIN`. Synthetic example: `"C:/AcmePrivate/llmcall/runtime/chain.txt"`.
- `/llm/llmcall_companion`: Launcher variable: `LLMCALL_CONFIG`. Synthetic example: `"C:/AcmePrivate/llm-companion"`.
<!-- /generated:config-fields -->

## Assets

<!-- generated:config-assets -->
| Asset | Path | Format | Required | Description |
|---|---|---|---|---|
| `categories` | `config/categories.json` | text | no | Category map the console reads when a machine names no console/categories file; the console validates it and names every broken entry. |
<!-- /generated:config-assets -->

## Secrets

<!-- generated:config-secrets -->
No secrets are declared.
<!-- /generated:config-secrets -->

## Environment

<!-- generated:config-env -->
| Variable | Type | Description |
|---|---|---|
| `CLAUDE_MACHINE_ID` | string | Selects config/machines/<id>.json; read from the process, then the user environment. Unset is a refusal, never a guessed machine. |
| `CLAUDE_MACHINE_ROLE` | string | secondary refuses task registration on that machine; unset means primary. |
| `BACKGROUND_TASK_CORE_READ_ONLY` | boolean | 1 disables every write route of the console. |
| `BACKGROUND_TASK_CORE_DELETE_WITHOUT_AUTHORITY` | boolean | 1 lets a process without Controller settings delete tasks as unmanaged; otherwise such a process refuses every delete. |
| `BACKGROUND_TASK_CORE_OBSERVATION_BINDING` | string | Observation collector binding for the health monitor; unset uses the companion's `health-binding` layout node. |
| `BACKGROUND_TASK_CORE_OBSERVATION_PYTHON` | string | Interpreter of the observation collector; unset uses the installed runtime's. |
| `LLMCALL_LEDGER` | string | llmcall's own ledger variable, used when llm/ledger is null; empty, 0, off or false disables the ledger view. |
<!-- /generated:config-env -->

## Versions

<!-- generated:config-versions -->
- Schema 1 (transform): Adopt config.schema.json: each data/machines/<id>/launcher-binding.json becomes config/machines/<id>.json with named groups instead of raw variable names, and the root categories.json moves to config/categories.json.
- Schema 2 (transform): Adopt layout.json: the companion follows one described tree. Registration history moves to data/registration, run events to data/run-events, the delete archive, delete hook and shortcut icon to their own data nodes, and the vault to secrets/vault; the console database, ingest stamp, status snapshot, conversation cache and console logs become machine-local. Machine documents, the collector binding and the delete hook configuration have their paths rewritten. The adopted declaration set keeps its paths. Each machine then runs config/migrations/0002_local.py for its ignored files before the commit.
<!-- /generated:config-versions -->
