# background-task-core

<!-- generated:languages -->
**English** | [简体中文](README_CN.md)
<!-- /generated:languages -->

<!-- infra:badges:start -->
![Infra](https://img.shields.io/badge/Infra-yes-teal) ![Layer](https://img.shields.io/badge/Layer-L4%20scheduling-yellow) ![Kind](https://img.shields.io/badge/Kind-scheduler-informational) ![Residence](https://img.shields.io/badge/Residence-resident-brightgreen) ![Autostart](https://img.shields.io/badge/Autostart-logon%20task-brightgreen) ![Visibility](https://img.shields.io/badge/Visibility-public-brightgreen)
<!-- infra:badges:end -->

A loopback-only console and registration authority for the scheduled tasks of one Windows machine.

<!-- generated:badges -->
[![Claude Code: Skill](https://img.shields.io/badge/Claude%20Code-Skill-D97757)](https://docs.claude.com/en/docs/claude-code/skills)
[![Version: v1.1.2](https://img.shields.io/badge/Version-v1.1.2-blue)](CHANGELOG.md)
[![License: MIT](https://img.shields.io/badge/License-MIT-green)](LICENSE)
[![Config Schema: v1](https://img.shields.io/badge/Config%20Schema-v1-informational)](CONFIG.md)
![Platform: Windows](https://img.shields.io/badge/Platform-Windows-green)
[![Built with: skill-smith](https://img.shields.io/badge/Built%20with-skill--smith-blueviolet)](https://github.com/DaizeDong/skill-smith)
<!-- /generated:badges -->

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

Settings live in a private companion, one machine document per machine, defined by
[config.schema.json](config.schema.json) and documented field by field in [CONFIG.md](CONFIG.md). The
launchers export them as the environment variables the console reads. The configuration command
`python skills/automation-management/scripts/config_cli.py` (`doctor`, `set`, `migrate`) also needs
`pip install "jsonschema>=4.17"`. Recovery and backups are in
[configuration.md](skills/automation-management/reference/configuration.md). The repository's own tasks are declared in [automation/tasks.json](automation/tasks.json) and installed
with `python -m background_task_core install-skill`, like any skill's tasks.

## Read-Only Plan

`python -m background_task_core plan` compiles a component declaration (the authority's desired-file
shape), private bindings, a machine override and the previous snapshot into field changes and
generated content. It writes nothing and does not touch the Scheduler. Run from `scripts/`, the
synthetic inputs in [examples/](examples/) show the shapes:

```bash
python -m background_task_core plan --component ../examples/.console.json --bindings ../examples/bindings.example.json --machine ../examples/machine.console.example.json --baseline ../examples/baseline.example.json
```

Real requests and the plans they return hold machine data and stay in private storage. The examples
are regenerated with `python tools/make_fixtures.py`.

## Limits

- It reports only the Windows machine it runs on and sends no alerts.
- Run history comes from a circular event log; runs that rotate out before ingestion are lost
  ([ROADMAP R1](ROADMAP.md)).
- The monthly run-event export omits raw return codes, settings history and ingest attempts, so it
  is not a complete database restore.
- Real data lives only in a PRIVATE companion laid out by [storage.contract.json](storage.contract.json);
  without one the console reports UNINITIALISED and writes nothing to this repository.

## Documentation

<!-- generated:docs -->
- [CONFIG.md](CONFIG.md)
- [PHILOSOPHY.md](PHILOSOPHY.md)
- [ROADMAP.md](ROADMAP.md)
<!-- /generated:docs -->

## Acknowledgements and Citation

Built with [skill-smith](https://github.com/DaizeDong/skill-smith) (MIT); background-task-core keeps its own [LICENSE](LICENSE). To cite background-task-core, use [CITATION.cff](CITATION.cff) ("Cite this repository" on GitHub).

## License

MIT, see [LICENSE](LICENSE). Changes are listed in [CHANGELOG.md](CHANGELOG.md).
