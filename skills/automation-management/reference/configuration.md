# Console Configuration and Recovery

Load when installing, configuring, switching or backing up the console, or when a view reads NOT CHECKED or UNINITIALISED.

## Configuration

Every setting is defined in [config.schema.json](../../../config.schema.json) and documented, field
by field with its launcher variable, in [CONFIG.md](../../../CONFIG.md), which is generated from the
schema. The private companion holds one machine document per machine,
`config/machines/<CLAUDE_MACHINE_ID>.json` ([synthetic example](../../../machines.json.example)),
chosen by the `CLAUDE_MACHINE_ID` user environment variable. The launcher helper
`windows/background-task-core-binding.ps1` validates it against the schema and exports each field as
the `BACKGROUND_TASK_CORE_*` variable the Python package reads. A new setting the code reads gets a
field in the schema, with its launcher variable and what null means, in the same change.

### Storage Selection

`console/database` (`BACKGROUND_TASK_CORE_DB`) selects the exact database file. It is used as given,
except that a path inside this source tree is refused. A process started without it uses the
`console-db` node of [layout.json](../../../layout.json): the companion comes from
`BACKGROUND_TASK_CORE_CONFIG` or the sibling `background-task-core-config`, and the database is
machine-local under `%LOCALAPPDATA%/skill-local/background-task-core-<id8>/console/`. Nothing is
copied, initialized or migrated by an override, and resolution makes no Git or network calls.

The ingester appends the normalized run-event export to the companion's `run-events` node
(`data/run-events/YYYY-MM.jsonl`), one file per month of the event time, and writes the `ingest-stamp`
node beside the database after a successful full ingest. The database is a rebuildable read model and
is not versioned; the monthly files are.

Each optional capability reports its own unavailable state. Category writes refuse a path inside this source tree.

### Initialize and Switch

Create or clone the private companion, install `fleet-guards>=0.2.1` (`pip install -e "$(git config --get fleet.guards)"`) and `jsonschema>=4.17`, and write the machine document as [CONFIG.md](../../../CONFIG.md) shows. After a release that changes the schema, stop the console and pause the health monitor, run `python skills/automation-management/scripts/config_cli.py migrate`, read the plan, rerun it with `--apply` and commit in the companion. Another clone of the companion runs `migrate --inventory-local` before it pulls that commit and `migrate --apply --local-only` after, so its untracked files (vault, database, logs) follow. Switch by pointing `BACKGROUND_TASK_CORE_CONFIG` at the other companion. Run `python -m background_task_core runtime-status` with the four runtime arguments to check the authority, and `python -m background_task_core ingest` to create or update the database.

### Recovery

The registration journals, receipts and pointer under the companion's `data/registration/` are versioned there. The `secrets/vault/` objects they reference are DPAPI ciphertext bound to the Windows user and machine, so the vault is a secret with `track: local`: ignored, never copied and never regenerated. The lock files and in-flight stage records stay under `data/registration/locks/` and `stages/`, each kept out of history by its own `.gitignore`; the ingest stamp and the refreshed status snapshot are machine-local. A journal whose vault object is missing cannot recover. `python -m background_task_core ingest --backfill` rebuilds only the retained health log and current event-log window, not the full database history.

Use `python -m background_task_core backup database` for a complete compressed SQLite snapshot and `python -m background_task_core backup registration` for current registration recovery evidence. Both default to the private companion's versioned `recovery` node (`data/recovery/`), with no additional scheduler. See [recovery backups](#recovery-backups) for output options and machine-bound recovery limits. Monthly exports remain normalized event history; preserve the live database, vault and pending journals.

## Recovery Backups

`python -m background_task_core backup database` writes a complete SQLite backup, including
raw return codes, configuration history and ingestion attempts. It uses SQLite's
backup API against the current database opened read-only; it does not ingest events.
The resulting standalone database includes committed WAL data. Monthly event exports
remain useful history but cannot replace this backup.
The default ZIP contains `console.sqlite3`, keeping versioned snapshots compact.
An explicit output ending in `.sqlite3` writes the standalone database directly.

`python -m background_task_core backup registration` captures the current registration
pointer and receipt, declaration/runtime configuration, configured projection and
launcher files, pending journals, retained stages and detached files, and referenced
vault objects. It holds the existing authority lock and checks that captured source
snapshots did not change before publishing. It does not register or run tasks.
An optional `--launcher-binding` includes a machine document (`config/machines/<id>.json`). No scheduled task
runs either command.

Both commands default to timestamped files in the resolved private companion's
`data/recovery` directory. That directory must be included in the companion's normal
versioned backup policy. `--output` selects an explicit external private file whose
parent already exists. Neither command writes DATA into the public source tree or
falls back there. The database command accepts `--source`; otherwise it uses
`BACKGROUND_TASK_CORE_DB` or the companion database. Registration uses the existing
four `BACKGROUND_TASK_CORE` runtime environment settings, or all four explicit
`--runtime-config`, `--private-root`, `--state-root`, and `--vault-root` arguments.

The registration ZIP contains private configuration in addition to ciphertext; keep
the whole archive private. Protected ciphertext requires the original Windows account
and machine. Copying files does not preserve the identities used by pending journal
recovery. This is evidence for reviewed recovery, not an automatic restore package,
not a full terminal authority history export, and not a cross-machine decrypt promise.
The existing task XML export/restore remains a separate capability. Database and
registration captures are separate snapshots, not one atomic system snapshot.

Older interrupted journals without complete `file_before` or `scheduler_before`
maps can use surviving step before-images, pinned input task bindings and existing
authority proofs. Unchanged supporting files must match receipt fingerprints and
unchanged tasks must match receipt identities. Missing input generations, missing
protected step images, changed resources and ambiguous staging ownership remain
errors. Recovery never invents an absent resource or marks unsupported evidence as
successful. Keep the active database, vault and journals until recovery is reviewed.
