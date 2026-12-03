# background-task-core

<!-- generated:languages -->
[English](README.md) | **简体中文**
<!-- /generated:languages -->

<!-- infra:badges:start -->
![Infra](https://img.shields.io/badge/Infra-yes-teal) ![Layer](https://img.shields.io/badge/Layer-L4%20scheduling-yellow) ![Kind](https://img.shields.io/badge/Kind-scheduler-informational) ![Residence](https://img.shields.io/badge/Residence-resident-brightgreen) ![Autostart](https://img.shields.io/badge/Autostart-logon%20task-brightgreen) ![Visibility](https://img.shields.io/badge/Visibility-public-brightgreen)
<!-- infra:badges:end -->

单台 Windows 机器上计划任务的本地控制台和登记权威，只监听环回地址。

<!-- generated:badges -->
[![Claude Code: Skill](https://img.shields.io/badge/Claude%20Code-Skill-D97757)](https://docs.claude.com/en/docs/claude-code/skills)
[![Version: v1.1.2](https://img.shields.io/badge/Version-v1.1.2-blue)](CHANGELOG.md)
[![License: MIT](https://img.shields.io/badge/License-MIT-green)](LICENSE)
[![Config Schema: v1](https://img.shields.io/badge/Config%20Schema-v1-informational)](CONFIG.md)
![Platform: Windows](https://img.shields.io/badge/Platform-Windows-green)
[![Built with: skill-smith](https://img.shields.io/badge/Built%20with-skill--smith-blueviolet)](https://github.com/DaizeDong/skill-smith)
<!-- /generated:badges -->

## 它做什么

触发交给 Windows 计划任务。background-task-core 保管每个任务的声明，统一经一个登记权威去注册，登记时留下事前快照和回执；本地页面上能看到任务、运行历史和健康状况，还有各方共用的工作记录。会话、仓库、模型调用、技能与记忆、存储这几个可选组件按需加载，哪个出问题都不会拖住任务核心。

每一屏都把「没查」「查了是零」「读不到」分开显示：没配置的来源写「未检查」，不会算作通过。所有任务控制都走登记权威，页面上没有直通计划程序的捷径。这样取舍的理由和被否掉的做法见 [PHILOSOPHY.md](PHILOSOPHY.md)。

[automation-management](skills/automation-management/SKILL.md) 这个 skill 告诉 agent 怎样经这个权威创建、修改和退役任务；契约、配置和恢复步骤在它的 `reference/` 目录里。

它不是调度器，不发告警，也不管多台机器。

## 安装

需要 Windows 和 Python 3.11 或更新版本。

```bash
git clone https://github.com/DaizeDong/background-task-core
cd background-task-core
pip install -e . -e "$(git config --get fleet.guards)"
git config core.hooksPath .githooks
python -m background_task_core.server --port 8787
```

设置放在私有伴生仓里，每台机器一份机器文档，结构由 [config.schema.json](config.schema.json) 定义，逐项说明见 [CONFIG.md](CONFIG.md)。启动器把这些设置导出成控制台读取的环境变量。配置命令 `python skills/automation-management/scripts/config_cli.py`（`doctor`、`set`、`migrate`）另需 `pip install "jsonschema>=4.17"`。恢复与备份见 [configuration.md](skills/automation-management/reference/configuration.md)。本仓自己的计划任务声明在 [automation/tasks.json](automation/tasks.json)，和别的 skill 一样用 `python -m background_task_core install-skill` 安装。

## 只读计划

`python -m background_task_core plan` 把组件声明（也就是登记权威要的期望文件格式）、私有绑定、单机覆盖和上一次的快照编译成逐字段的变更和生成内容。它什么都不写，也不碰计划程序。在 `scripts/` 下运行，[examples/](examples/) 里的合成输入能看出各份文件长什么样：

```bash
python -m background_task_core plan --component ../examples/.console.json --bindings ../examples/bindings.example.json --machine ../examples/machine.console.example.json --baseline ../examples/baseline.example.json
```

真实请求和它返回的计划都带着机器数据，只放在私有存储里。示例用 `python tools/make_fixtures.py` 重新生成。

## 局限

- 只报告运行它的这台 Windows 机器，不发任何告警。
- 运行历史来自循环事件日志，摄入之前就被滚掉的运行会丢失（[ROADMAP R1](ROADMAP.md)）。
- 每月导出的运行事件不含原始返回码、设置历史和摄入尝试记录，拿它恢复不出完整的数据库。
- 真实数据只放在 [storage.contract.json](storage.contract.json) 规定布局的私有伴生仓里；没有伴生仓时控制台报「未初始化」，不往本仓写任何东西。

## 文档

<!-- generated:docs -->
- [CONFIG.md](CONFIG.md)（英文）
- [PHILOSOPHY.md](PHILOSOPHY.md)（英文）
- [ROADMAP.md](ROADMAP.md)（英文）
<!-- /generated:docs -->

## 致谢与引用

本仓库用 [skill-smith](https://github.com/DaizeDong/skill-smith)（MIT）构建，background-task-core 使用自己的 [LICENSE](LICENSE)。引用 background-task-core 请用 [CITATION.cff](CITATION.cff)（GitHub 上的 "Cite this repository"）。

## 许可

MIT，见 [LICENSE](LICENSE)。变更记录在 [CHANGELOG.md](CHANGELOG.md)。
