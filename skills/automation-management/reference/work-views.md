# Work Views and Todo Actions

Load before changing the console's work, todo-action or repair views, or their HTTP routes.

## Work Platform

The console answers three questions: what is being worked on, what was delivered,
and which automations are enabled. Backend names are not navigation categories.

Primary views:

- Workbench: in order of urgency, a technical-trouble summary strip, interrupted agent work,
  tracked commitments beside current agent work, recent agent deliveries, and a compact source
  status strip.
- Work records: searchable work, results and activity. Conversations and model calls are
  supporting records, not proof that a work item was completed.
- Automations: readable enable/disable controls; schedules, execution diagnostics and
  pipeline receipts are subordinate views of those automations.
- Resources: capabilities/configuration, repositories, and storage.
- Diagnostics: technical exceptions and source coverage. A failure does not create a human decision.

### Data Ownership

`schedule-reminder` owns the read-only `work-feed` contract: items, recent events,
source roles, persisted execution state and summary. It opens an existing database in
read-only mode, without initialization or migration. The console calls the owner CLI;
it does not query reminder tables. `background-task-core` remains the owner of task control,
registration, health conclusions and task/pipeline receipts. `llmcall` remains the sole
model execution interface. There is no new scheduler, work database or agent runner.

Library dependencies are not producers. `llmcall` and `fleet_guards` are pinned in
`pyproject.toml` and imported in process by fixed name; the console borrows their rules,
not their records. Observed producers such as the reminder `work-feed` are the
opposite case: the console calls their CLI or reads their snapshot and never
imports their code.

Each item has a stable ID and a source-defined role: `agent_work`, `tracked_item`, or
`signal`. Email, radar and demand feeds are information inputs; pending feed entries
are not presented as unfinished agent work. Unknown sources remain tracked items,
without asserting agent ownership. Events join only by their persisted item ID.
Task links are not inferred; existing reviewed linkage remains authoritative.

Coverage distinguishes unavailable sources, older schemas, truncated results and empty
connected sources. An old completion note is labeled a recorded result, not verified
execution. The current feed does not establish live process liveness, executable
validation, human decision requests or automatic remediation. Those capabilities are
explicitly unavailable until an owner provides receipts. No repair or retry is started
just because an observation failed.

A task repair order is the one exception in shape, not in principle: it is filed only when a
person clicks repair on one task row, never by an observation. The repair section of `lifecycle.py` adds no runner of
its own. `POST /api/task/repair {name, note, request_id}` re-checks the name against the live task
payload, then calls the reminder owner's `ensure` verb (title `修复计划任务：<title>（<name>）`, source
`background-task-core-repair`, an idempotency key derived from the task name and request ID, and a
description that carries the console's known facts as reference data plus fixed limits: diagnose
and propose only, change code only in a clone inside the work folder, never touch the live task,
its registration, XML, launcher, backup or any working copy, never delete, push, send or publish,
and write `report.md`). It then reads the owner's work feed for that item, requires an enabled
`agent` offer, and submits it through `integrations.submit` with the feed's revision, which wakes
the existing drainer. One submit reads the feed once under the per-task lock and passes it down;
only a newly created order, which that read cannot contain, costs one more read after `ensure`. A missing or disabled offer is reported as `agent_offer_unavailable`, not as
success. The source is deliberately not one of the owner's signal sources, which receive no agent
offer. The target task is marked on the description's first line
(`background-task-core-repair/v1 {"task": "<name>"}`) and in `ext.x_background_task_core_repair`; the reviewed
linkage key `ext.background_task_core.task_id` is never written. A second click for a task that already has
an active order returns that order (dispatching it once if it never was). Because every browser tab
sends its own request ID and the owner's similarity check is waived with `--distinct-reason`, the
lookup, `ensure` and dispatch for one task name run under one per-task lock in the server process,
so two concurrent submits cannot both see "no order" and file two. `POST
/api/task/repair/preview {name}` shows the facts, limits and any active order without writing, and
`GET /api/task/repairs` maps task names to their orders for the task rows; an unreadable feed is
reported as unavailable, not as an empty map. Both reads go through the shared `work` read, so a
repairs read that overlaps `/api/work` costs no second feed.

The reply's top-level `uncertain` carries the dispatch receipt's own flag on both the new-order and
the existing-order path, because the page reads only the top level: a receipt that may already be
queued stays a warning that keeps the request, and a definite refusal releases it. A failed receipt
that does not say either way counts as uncertain.

On the page (`static/task-operations.js`) the request ID is generated once per submission and kept
in session storage with the note until the owner answers definitely, so a retry after an uncertain
reply replays the same request rather than filing a second order. The dialog blocks a new
submission only when the task's active order has already been handed to the Agent; an order that
was created but never dispatched (the execution service was not connected, or the last reply was
uncertain) keeps the submit button enabled, labelled as re-submitting that order, so the backend's
dispatch-once path is reachable from the page. A submission is reported as accepted, never as done. The row chip shows where the order stands, not whether the task is
healthy; an agent that finished has produced a proposal, which the chip calls 修复方案已出. Not yet
read, unreadable, read with no orders, and read with orders are four different displays.

### Frontend Composition

Recorded session links expose an on-demand source excerpt and the original conversation.
Agent submissions include that bounded excerpt; completion and stop do not read transcripts.
Missing source links use the item's own description, while an unreadable recorded source is
reported. An outdated request is still sent to the owner to retrieve its existing receipt;
the owner's revision check prevents it from creating new work. Queue wakeup observations are
asynchronous, bounded in memory and separate from execution status.

`work-model.js` provides pure selectors over the owner feed; `workbench.js` composes
small work/result/activity/source projections in multiple views. `navigation.js` owns
view grouping and legacy links. `actions.js` owns visible action availability and the
read-only preview boundary. Existing resource and diagnostic panels retain their
domain behavior; no module is required to own a navigation section.

Keep the current palette (light #EEF1F2 / #FFFFFF, ink #141C22, accent #0E6B75;
existing semantic dark tokens), Microsoft YaHei UI for interface text, and monospace
only for identifiers. Use aligned rows with a clear title, state, time and action.
Avoid explanatory hero blocks, repeated counters and cards for every implementation module.
Functional content starts expanded. Details remain available through explicit record links.

Actions use text labels and normal contrast. Read-only previews expose a visible mode
and explain why mutation controls are unavailable before a click. Busy and inapplicable
states are separate. The backend still enforces all existing authority and confirmation
rules. UI capability hints never grant authority.

### Static Assets

`console.html` holds the DOM, token meta bootstrap and local asset links. `app.js`
loads classic script modules sequentially from its explicit dependency list.
They retain the existing shared page state and load `events.js` last, preserving
the order of document listeners. This uses no framework, bundler, evaluation of
downloaded strings, or duplicated panel implementations. Scripts, styles and
panels are package data.

The server serves an exact static allowlist with JavaScript/CSS MIME types.
Host validation precedes all reads; lexical membership precedes filesystem
resolution, and resolved targets must remain inside `static`. The bootstrap token
appears only in the HTML response, never in static files or URLs. A missing or
failed module produces a visible alert and stops loader readiness. Loopback,
token, action whitelist and two-phase repository publish controls remain in the
existing server/action paths.

### Invariants

- Failed/blocked/stalled records never populate human decisions automatically.
- Signal feed volume never inflates the count of active agent work.
- Missing sources never become a green zero; timestamps and result coverage remain visible.
- Refresh, filters, legacy links, task controls, themes and exports work across view groups.
- Preview does not send mutations.
- Owner reads cannot create or migrate a database; malformed/older sources fail visibly.
- Real machine records and browser captures stay outside public repositories.

### Console Interfaces

`integrations.py` registers the console's read adapters: their endpoint, owner,
purpose, dependencies and existing action entrypoints. `/api/integrations` and
the **Console integrations** view expose that registry. The client plugin
inventory remains a separate adapter; installing a client plugin does not
register a console adapter.

The framework owns HTTP authentication, navigation and read isolation. Shared
work and task services own records and guarded operations. Business producers
write through the work owner's API. The console never executes a command or
opens a path supplied by a source record. To add an adapter, declare it in
`ADAPTERS`, supply a bounded read function, and exercise authentication,
unconfigured, empty, failed and recovery states. Parameterized reads and writes
remain explicit guarded routes.

The read boundary in `integrations.py` shares concurrent reads per adapter, with at most eight
callers, and retains observation metadata only. Independent sources in an
aggregate use up to four request-scoped workers, released when the request
finishes. Groups accept leaf readers to avoid nested worker pools. Successful
payloads are not cached by time. Readers still own their I/O deadlines.
A caller that arrives while a read of the same generation is running joins it
and gets that result. Every authenticated POST bumps the generation when
it returns, whatever the outcome, so the page's re-read after its own write
starts a fresh read instead of joining one that began before the write. Aggregated resource sections isolate failures independently;
catalog failures do not replace task evidence.

The integration inventory's connection status describes a read, not business
health. Source counts are grouped by source identity across roles and states.
Signal sources and other record-origin labels are displayed separately; origin
labels are collapsed initially and do not represent installed plugins. Existing records
do not prove current producer installation or liveness. Without work service
access, source coverage is unavailable, not zero. Without business records,
the framework and other configured adapters remain usable.

The classic frontend still shares core state. `OPTIONAL_PANELS` explicitly
identifies panels with guarded entrypoints and no core initialization side
effects. Their asset failure leaves a local error and core navigation working;
a missing required module still stops initialization visibly. New panels must
meet that boundary before being marked optional.

Initial page reads run when the user opens that view. Explicit refresh repeats
its reads; navigating to another view does not scan unrelated resource stores.
The one exception is the sidebar badges: once per page load, after the opened
view's reads settle, the badge sources that have never been read (system,
memory and the model call ledger; the repository scan and task list are read
only when their view opens) are read once, so the
badges have a number before the owner opens each section. A source that was
read already, even unsuccessfully, is not read again; refreshing is the job of
the refresh button.
The script loader preloads a window of four assets while preserving sequential
execution. Downloads overlap without allowing dependent modules to run before
their prerequisites succeed; preload links and script tags use the same URL.
A failed script download gets one retry after 150 ms. Syntax and runtime
errors are not replayed, and repeated download failures keep the same visible
core or optional-panel failure boundary.

## Actions on Reminder Items

The work feed includes recommendations from schedule-reminder. A click submits an existing
registered task or creates one durable Agent work order. The todo shows the returned progress and
result summary, with links between the source todo and work record. Actual work and model calls
remain in the existing owner, Agent runner and llmcall infrastructure.

### Installation Bindings

Install matching console and schedule-reminder revisions together, including fleet-guards and
llmcall. The owner CLI and scheduled Agent drainer must use the same schema 5 database, private
data root and run directory. The deployment bindings are `BACKGROUND_TASK_CORE_REMINDER_CLI`,
`_REMINDER_DB`, `_ACTION_WORKSPACE` and `_AGENT_TASK_ID`, plus the Controller runtime settings for
linked task offers; their meanings are in [configuration.md](configuration.md#variables).

The child CLI receives the database as `--db` and the workspace as `SCHEDULE_ACTION_WORKSPACE`.
Its private companion resolver and `AGENT_CENTER_RUNS` must agree with the scheduled drainer's
environment. Missing execution bindings hide execution offers and state why.

Before upgrading, back up the owner database using SQLite's backup API and verify the backup with
`PRAGMA integrity_check`. Record the current launcher/task bindings. Upgrade a copy first with the
candidate owner's `init`; compare item and event counts and exercise read-only work-feed. Keep
writers and the drainer quiescent during the actual additive upgrade. Switch the owner/drainer and
console together through the existing installation and task Controller interfaces. Do not replace
a modified live checkout. Verify the selected executable revisions, database, run/output roots and
registered drainer target before enabling actions. Restoring the old database is safe only before
new work has been accepted; otherwise retain the new records and fix forward.

### HTTP Contract

Authenticated same-origin `POST /api/work/action` and `/api/work/stop` accept exactly
`{item_id, action_id, revision, request_id}`. For stop, `action_id` is the current receipt ID.
The browser never submits commands, task names or filesystem paths. (The separate task repair
route takes a task name, re-checks it against the live task list, and then uses this same action;
see [Work Platform](#work-platform).) GET requests do not enqueue
work, invoke a model or upgrade a database. `BACKGROUND_TASK_CORE_READ_ONLY=1` disables action submission.

The owner reserves and deduplicates requests transactionally. For a linked task offer the console
dispatches the owner-selected exact task ID through the existing Controller. For an agent action
the console only asks the scheduler to run the drainer (`schtasks /run /tn <name part of BACKGROUND_TASK_CORE_AGENT_TASK_ID>`)
on a background thread after the owner accepts; it does not wait for it, and a failed wake costs
only latency because the drainer's own trigger picks the queued work up. Uncertain task dispatch stays unconfirmed and is never automatically replayed.
Agent or task execution leaves the original todo open until its owner records completion. A simulated completion does not prove a real Agent satisfied the todo.
For active human todos, the owner also offers `complete` (标记完成). This records the user's
manual completion, sets progress to 100 and ends reminders without creating Agent work or
starting a scheduled task. Only the owner CLI/database binding is required for this action.
The owner stores its receipt and state transition in one transaction, preserving dependency
checks. An active execution disables completion until it ends or is stopped. Signal records
and terminal todos do not offer completion. Duplicate request IDs return the original receipt;
stale revisions are rejected. The browser refreshes the work feed after acknowledgement.

Agent work uses the todo's own content plus, when the todo links exactly one recorded session, a
bounded excerpt of that session (`/api/work/context`). Similar titles never authorize a task
association.

The page re-reads the work feed by itself only while something is moving: a todo's action is
preparing, queued or running, or an Agent work item is queued or running. The 30-minute cap counts
from the last time the page itself saw that item's state or progress change, not from the action
receipt's timestamp, so long work that keeps progressing keeps being polled and work that has shown
no change for 30 minutes stops. States that wait for a person (reconcile, task_requested,
review_unavailable) are never polled; the page re-reads after every action and on refresh.
