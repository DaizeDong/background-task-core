# background-task-core Design Philosophy

background-task-core exists to prevent one class of failure: something broken that still looks
fine. A change that keeps the page looking healthy while a source has stopped answering has failed,
even if the feature works. A panel that does less but says plainly what it did not check is
acceptable. Every other choice here follows from that.

## What It Will Not Trade Away

- Every task control goes through the registration authority, which records a before-image and a
  receipt. Speed or convenience never buys a shortcut around it.
- The console listens only on loopback, and every API call carries a token minted at startup and
  never written to disk, behind a Host allowlist.
- Real data lives only in the private companion described by
  [storage.contract.json](storage.contract.json). When the companion cannot be resolved, reads
  report UNINITIALISED and writes refuse; nothing falls back to this repository.

## Boundaries

It is the console and the registration authority for the scheduled tasks of the one Windows
machine it runs on. Windows Task Scheduler supplies the triggers; the producing skill owns the job,
and a console row is only a view of it. It is not a scheduler, an alerting service or a
multi-machine dashboard, and todos and appointment reminders belong to schedule-reminder, whose
records the work views only read and act on.

## Principles

### Not Checked, Zero and Unavailable Are Three Different Displays

"I did not look", "I looked and found nothing" and "I looked and the read failed" call for
different actions, so they never share a rendering. An unconfigured source reads NOT CHECKED, a
ratio with no samples is empty rather than zero, and artifact freshness has more states than
fresh and stale. A default value is the usual way this breaks, because it turns "not set" into a
plausible number. Rejected alternative: rendering a missing source as zero or as a pass, which is
simpler and indistinguishable from a healthy result.

### One Authority per Control

Run, stop, enable, disable, retire, delete and repair all go through `lifecycle.py` and
`registry.py`, and registration refuses a new identity for a command that is already declared. An
owner decision such as pausing a task is written once, in the skill's companion
`automation/tasks.local.json`, and then applied, so the record and the Scheduler agree. Rejected
alternative: direct Scheduler calls (`Disable-ScheduledTask`, `schtasks`) or a page button that
calls the Scheduler, which are faster and leave no before-image, no receipt and a companion that
disagrees with the machine.

### Reuse Before Create

A request for recurring work first reads the whole inventory, including disabled and retired
tasks, and compares purpose, target, inputs, outputs and execution identity. The same action for
the same target keeps its existing task ID. Rejected alternative: one new task per request or per
name, which multiplies schedules that do the same thing and hides which one is real.

### Summaries Carry Verdicts, They Do Not Re-Judge

A summary view moves each source's own verdict: tasks by their verdict keys, artifacts by their
freshness state, repositories by their status. Its acceptance is that its totals equal the sum the
sources report, source by source. Rejected alternative: a second "what counts as failing" rule in
the summary layer, which drifts from the first while both keep rendering normally.

### One Copy Rather Than a Reconciliation

When a fact appears twice, the second copy is removed, derived or generated. Rejected alternative:
keeping two copies and adding a check that compares them, which adds a third thing that can drift.

### Ingestion Is the Only Writer and Runs Out of Band

The Task Scheduler Operational log is a circular buffer; history that is not ingested before it
rotates is gone. A separate ingest process is the only writer of the console database, takes an
exclusive write transaction, and records a source it could not read as a failed ingest run instead
of writing a partial pass. Rejected alternative: reading the full event log on the page request,
which made every load wait on it, and an ingest that half-runs and reports success, which later
looks the same as a quiet week.

### The Task Core Starts Without Its Components

Conversations, repositories, model calls, skills, memory and storage are optional components that
load on request through `integrations.ADAPTERS` and `component_routes.py`. A missing dependency or
an unreadable source disables that component and says so; the task core still starts. Rejected
alternative: one load path in which any component's failure takes the task controls down with it.

### The Console Works Without the Network

The page shell is vendored Tabler served from this repository, with no CDN. The console is opened
when something has gone wrong, which is when the network is least trustworthy. Rejected
alternatives: a CDN-hosted framework, and hand-built UI without a framework.
