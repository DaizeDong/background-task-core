---
name: automation-management
description: Use when creating, changing, consolidating or retiring recurring background jobs, Windows scheduled tasks, maintenance routines or plugin-installed automations.
---

# Manage recurring automation at its source

Use the existing registration authority and the producing skill. A console row is a view of
the job, not its owner. Todos and appointment reminders use `schedule-reminder` instead.
Reasons and rejected alternatives: [PHILOSOPHY.md](../../PHILOSOPHY.md).

## Before creating

Read the current task inventory, including disabled/retired entries, and inspect the actual
entrypoints of relevant candidates. Compare purpose, target/account, inputs, outputs, delivery
destination, frequency and execution identity. Names and descriptions alone are insufficient.
State the decision: **reuse**, **extend**, **create**, or **retire a proven duplicate**.

- The same action for the same target reuses the existing task ID. A new request or a new name
  does not require another schedule. Extend its configuration or due-step list when needed.
- Different accounts, occurrences, deadlines, privileges or deliberate worker capacity may
  require independent execution. Keep their identities; do not merge by title similarity.
- Related maintenance can share a due dispatcher only if each step retains its own frequency,
  result, timeout and retry. Keep failure detection independent of the runner it monitors.
- Preserve paused/retired state. Reuse does not mean silently enabling a disabled task.

A task that belongs to a skill is declared in that skill's `automation/tasks.json` and installed
with `python -m background_task_core install-skill --skill-root <skill>` ([contract](reference/task-creation.md)):
it runs the creation check, plan and apply for exactly that skill's tasks, keeps their existing IDs,
and retires a task the manifest drops. Machine choices go in the companion's
`automation/tasks.local.json`. Run it with `--dry-run` first and read the declarations it prints.

A task that belongs to no skill gets its private declaration through the owner's supported proposal
workflow, then `python -m background_task_core creation-check --task-id <ID>` with the installed
runtime's explicit `--runtime-config`, `--private-root`, `--state-root` and `--vault-root` bindings.
This read-only check returns existing action IDs and the inventory revision. Its coverage is declared tasks;
also review relevant unmanaged jobs before adoption. Follow the local artifact resolver rather
than copying a generation path into a new permanent launcher.

Registration rejects a new identity for an equivalent command, working directory and principal.
Use the returned existing ID ([creation check](reference/registration.md#creation-check)). An unknown/unreadable inventory is not an empty inventory. Do not
bypass the authority with direct Scheduler commands or by renaming the job.

## Descriptions and owner decisions

- Every task the owner's tooling creates carries a Chinese console description: the manifest's
  `purpose`, or the companion's `description` when one exists. One plain sentence, about 15 to 45
  characters: what it does, how often, whether it only reports. Vendor tasks are not touched. The
  Scheduler's own Description field is never written by the authority; do not edit it by hand.
- An owner decision (`enabled`, `category`, `description`, a different `trigger`) lives once, in the
  companion's `automation/tasks.local.json`. The console's Enable and Disable buttons write the
  `enabled` key themselves for a skill that has a companion, so the owner can press the button.
  When you act for the owner (pause, resume, retitle),
  take the same path: edit that file, run `install-skill --dry-run`, apply, then read the real
  state back with `Get-ScheduledTask` (dry-run does not compare live enabled state). Never use
  `Disable-ScheduledTask` or `schtasks`: they bypass the authority's records and the companion.
- A running daemon is refused (`busy`) by any rewrite, including a description change. Do not stop a
  shared daemon to land a text edit; leave the source updated and report the task as pending.

## Preserve this in the producing skill

Record the purpose/target identity, owner, cadence, change predicate, evidence of success and
retirement condition; the manifest's `purpose`, `trigger` and `checks` carry most of it. Before its
installer creates a task, repeat the inventory/reuse check (`install-skill` does).
Persist source request IDs and retirement/replacement mappings so retries and reinstallations
reuse existing work. Do deterministic checks without a model; invoke reasoning only for new
input or unresolved content decisions through the current llmcall interface.

Apply approved changes through registration, preserve before-images, and read back the actual
definition and enabled state. Verify owner results separately from successful registration.
Report what was reused or changed and its ID; never describe an enqueued job as completed.

A source plan or local configuration check does not prove Scheduler adoption or execution.

## Reference

Load each file only when its condition holds:

- [task-creation.md](reference/task-creation.md): declaring, installing or retiring a task (manifest,
  companion override, `install-skill`, Task Scheduler settings).
- [registration.md](reference/registration.md): calling the authority directly or reading a refusal
  (creation check, plan, apply, control, delete, reconcile, runtime configuration).
- [health.md](reference/health.md): declaring `checks` or diagnosing a health verdict or observation pass.
- [CONFIG.md](../../CONFIG.md): reading or changing a setting, a machine document or its launcher
  variable, or migrating the companion after a release (generated from `config.schema.json`).
- [configuration.md](reference/configuration.md): installing, switching or backing up the console, or a
  view that reads NOT CHECKED or UNINITIALISED.
- [work-views.md](reference/work-views.md): changing the console's work, todo-action or repair views.
- [changing-this.md](reference/changing-this.md): before changing any background-task-core code.
