# Changelog

All notable changes to this project are documented here (Keep a Changelog style).

## [1.2.1] - 2026-12-04

### Fixed

- Refreshed the vendored config loader and CLI from skill-smith v4.2.1: `config_cli.py migrate` accepts a `*` pattern in the last segment of a `data_moves` source, and the loader marks nodes under a pinned data node so a pinned config document passes the config check.

## [1.2.0] - 2026-12-04

- The companion follows `layout.json` (config schema 2), a described tree that replaces `storage.contract.json`: registration history in `data/registration/`, run events in `data/run-events/`, the vault as the machine-local secret `secrets/vault/`, and the console database, ingest stamp, status snapshot, collector locks, conversation cache and console logs under `%LOCALAPPDATA%/skill-local/background-task-core-<id8>/`. The adopted declaration set keeps its absolute path, so no registered task action, receipt or observation pin changes.
- Code, launchers and health checks ask `fleet_guards.runtime.layout` for an address instead of joining companion paths; health checks may name `${LOCAL_ROOT}`. The wheel carries `layout.json`, so an installed runtime resolves the same tree.
- Migration 0002 moves tracked files with `data_moves`, untracked ones (vault, database, locks, logs) with `local_moves`, and rewrites the paths in the machine documents, the collector binding and the delete hook configuration. Stop the console and pause the health monitor, run `config_cli.py migrate --apply`, regenerate the companion README and commit; another clone runs `migrate --inventory-local` before pulling and `migrate --apply --local-only` after. The vendored loader and owner CLI come from skill-smith v4.2.0 (loader v2).

## [1.1.2] - 2026-12-02

- The creator language (zh-CN) is recorded in `.skill-profile.json`; README_CN.md is a full Chinese README with install, read-only plan and limits sections, and both READMEs carry the language switcher and a generated documentation list.

## [1.1.1] - 2026-12-02

- The launcher helper reads optional schema keys and the companion stamp safely under Set-StrictMode, which the console launcher and task-registry-check.ps1 use.

## [1.1.0] - 2026-12-02

- Configuration is defined in `config.schema.json` (schema 1): one machine document per machine, `config/machines/<CLAUDE_MACHINE_ID>.json`, with named groups (runtime, console, health, deletion, work, maintenance, llm) instead of raw variable names. CONFIG.md is generated from it.
- The launcher helper reads field names and launcher variables from the schema, checks the companion stamp and rejects unknown groups and fields; the variables it exports are unchanged.
- `skills/automation-management/scripts/config_cli.py` (`where`, `doctor`, `set`, `show`, `migrate`) manages the companion. Migration 0001 turns `data/machines/<id>/launcher-binding.json` into the machine document and moves `categories.json` to `config/categories.json`; run `migrate`, then `migrate --apply --previous-release v1.0.1` and commit in the companion.
- The selection record is now `.skill-profile.json`, and the README carries the generated badge row.

## [1.0.1] - 2026-12-02

### Added

- PHILOSOPHY.md states what the console optimizes for, what it will not trade away and each principle with the alternative it rejects; the automation-management skill links it.
- ROADMAP.md with the open run-history retention item, and README_CN.md, a short Chinese card.
- The README shows the read-only `plan` command on the synthetic inputs in `examples/` and links the selected documents.

## [1.0.0] - 2026-12-01

Changes since `b5251b4`; earlier history is in git.

### Changed

- The project, Python package, console scripts, environment variables (`BACKGROUND_TASK_CORE_*`) and private companion (`background-task-core-config`) are named background-task-core; the `task_console` names are gone.
- Real data lives only in the private companion resolved by `fleet_guards.runtime`: the local database `data/background-task-core/console.sqlite3` and the versioned monthly run-event export `run-events/YYYY-MM.jsonl`. Nothing falls back to the repository.
- The launcher binding is per machine, `data/machines/<CLAUDE_MACHINE_ID>/launcher-binding.json`; every Windows entrypoint refuses when `CLAUDE_MACHINE_ID` is unset.
- Task declarations and launchers name paths through `%NAME%` references, and a hidden launcher exits 1 when a reference expands to an unusable path.
- Documentation lives in `skills/automation-management/reference/`; `CONFIG.md`, `ROADMAP.md`, `README_CN.md` and `docs/` are gone.

### Added

- A registration authority: a read-only planner (`plan`), the creation check, registration transactions with before-images, journals and receipts, reviewed reconciliation, and guarded run, stop, enable, disable, retire, delete and repair.
- `install-skill --skill-root <skill>` creates, updates and retires exactly the tasks a skill declares in `automation/tasks.json`, with machine choices in the companion's `automation/tasks.local.json`; structured daily, weekly, monthly, interval and logon triggers, and `timezone: local`.
- The console's Enable and Disable buttons record the choice in the skill's companion `automation/tasks.local.json` before applying it.
- Windows entrypoints in `windows/` (launcher, shortcut installer, hourly health monitor, daily run-log ingest, registry check, daily task XML export), installed from `automation/tasks.json`.
- A pure health evaluator, a periodic observation pass (`observations --periodic`) and component status and catalog views.
- Work views over schedule-reminder records: todo actions (linked task, agent work order, manual completion) and task repair orders.
- `backup database` and `backup registration` write recovery snapshots to the companion's `data/recovery/`.
- On a secondary machine (`CLAUDE_MACHINE_ROLE=secondary`) work dispatch, task delete and repair, and maintenance actions are refused with 403.
- The calls view reads every llmcall ledger lane and edits the fallback chain and each rung's default model and effort, with per-mode `judge` and `agent` rows.
- Conversations can be renamed (with a suggested title), deleted with their context shown, viewed as a chain, exported as Markdown over a range, and forked.
- `.claude-plugin/plugin.json`, so the automation-management skill installs as a plugin.

### Removed

- The test suite and its CI workflows.
- The runtime PRIVATE-visibility proof before each write.
- `tools/backup_console_db.py` and `tools/export_registration_recovery.py`; use `python -m background_task_core backup database|registration`.

## [0.1.0] - 2026-09-11

### Added

- Initial extraction into its own repository: a loopback only console for one Windows machine, covering scheduled tasks, artifact freshness, git repositories, skills, the memory pool, plugins, disk, saved conversations and the LLM call ledger, with maintenance verbs in one closed table and a self check that counts unconfigured sources in its own denominator.
