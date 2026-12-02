# Roadmap

Committed public work. Each item closes in the release that ships it.

- **R1** Run history gets a retention the console defines, independent of the Task Scheduler Operational log's size and event volume; today runs older than that circular log survive only in the monthly export, which lacks raw return codes. Done when: after the log has rotated past a run, a real ingest and the console still show that run with its return code, and the README limit is narrowed to match.
