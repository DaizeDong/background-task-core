# background-task-core

<!-- infra:badges:start -->
![Infra](https://img.shields.io/badge/Infra-yes-teal) ![Layer](https://img.shields.io/badge/Layer-L4%20scheduling-yellow) ![Kind](https://img.shields.io/badge/Kind-scheduler-informational) ![Residence](https://img.shields.io/badge/Residence-resident-brightgreen) ![Autostart](https://img.shields.io/badge/Autostart-logon%20task-brightgreen) ![Visibility](https://img.shields.io/badge/Visibility-public-brightgreen)
<!-- infra:badges:end -->

A loopback-only console and registration authority for the scheduled tasks of one Windows machine.

[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![Platform](https://img.shields.io/badge/Platform-Windows-green?style=flat)](scripts/background_task_core/server.py)
[![Built with skill-smith](https://img.shields.io/badge/Built%20with-skill--smith-blueviolet?style=flat)](https://github.com/DaizeDong/skill-smith)

## What It Is

Windows Task Scheduler supplies the triggers. background-task-core keeps each task's declaration,
registers it through one authority that records before-images and receipts, and shows the tasks,
their run history and health, and the shared work records in a local page. Optional components
(conversations, repositories, model calls, skills and memory, storage) load on request and never
block the task core.

Every view separates "not checked", "measured zero" and "unavailable": an unconfigured source reads
NOT CHECKED, never as a pass. Every task control goes through the authority; the page has no direct
Scheduler shortcut.

The [automation-management](skills/automation-management/SKILL.md) skill tells an agent how to
create, change or retire a task through this authority, and its `reference/` files hold the
contracts, configuration and recovery procedures.

It is not a scheduler, an alerting service or a multi-machine dashboard.

## Install

Windows, Python 3.11 or newer.

```bash
git clone https://github.com/DaizeDong/background-task-core
cd background-task-core
pip install -e . -e "$(git config --get fleet.guards)"
git config core.hooksPath .githooks
python -m background_task_core.server --port 8787
```

The console is configured only by environment variables, set by the launcher from a private
companion; see [configuration.md](skills/automation-management/reference/configuration.md). The
repository's own tasks are declared in [automation/tasks.json](automation/tasks.json) and installed
with `python -m background_task_core install-skill`, like any skill's tasks.

## Limits

- It reports only the Windows machine it runs on and sends no alerts.
- Run history comes from a circular event log; runs that rotate out before ingestion are lost.
- The monthly run-event export omits raw return codes, settings history and ingest attempts, so it
  is not a complete database restore.
- Real data lives only in a PRIVATE companion laid out by [storage.contract.json](storage.contract.json);
  without one the console reports UNINITIALISED and writes nothing to this repository.

## Acknowledgements and Citation

Built with [skill-smith](https://github.com/DaizeDong/skill-smith) (MIT); background-task-core keeps its own [LICENSE](LICENSE). To cite background-task-core, use [CITATION.cff](CITATION.cff) ("Cite this repository" on GitHub).

## License

MIT, see [LICENSE](LICENSE). Changes are listed in [CHANGELOG.md](CHANGELOG.md).
