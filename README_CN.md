# background-task-core

<!-- infra:badges:start -->
![Infra](https://img.shields.io/badge/Infra-yes-teal) ![Layer](https://img.shields.io/badge/Layer-L4%20scheduling-yellow) ![Kind](https://img.shields.io/badge/Kind-scheduler-informational) ![Residence](https://img.shields.io/badge/Residence-resident-brightgreen) ![Autostart](https://img.shields.io/badge/Autostart-logon%20task-brightgreen) ![Visibility](https://img.shields.io/badge/Visibility-public-brightgreen)
<!-- infra:badges:end -->

[![Built with skill-smith](https://img.shields.io/badge/Built%20with-skill--smith-blueviolet?style=flat)](https://github.com/DaizeDong/skill-smith)

[English](README.md) | 中文

单台 Windows 机器上计划任务的本地控制台和登记权威，只监听环回地址。

## 它做什么

Windows 计划任务负责触发。background-task-core 保管每个任务的声明，经一个记录事前快照和回执的权威去登记，并在本地页面上显示任务、运行历史与健康状况，以及共享的工作记录。会话、仓库、模型调用、技能与记忆、存储这些组件按需加载，哪个组件出问题都不会拖住任务核心。

## 为什么这样做

它防的是「坏了但看起来没坏」。每一屏都把「没查」「查了是零」「读不到」分开显示，没配置的来源写「未检查」，不会算作通过。每个任务控制都走登记权威，页面上没有直通计划程序的捷径。取舍的理由和被否掉的做法见 [PHILOSOPHY.md](PHILOSOPHY.md)。

[automation-management](skills/automation-management/SKILL.md) 这个 skill 告诉 agent 怎样经这个权威创建、修改和退役任务；契约、配置和恢复步骤在它的 `reference/` 目录里。

它不是调度器，不发告警，也不管多台机器。

## 安装

需要 Windows 和 Python 3.11 或更新版本。安装和启动命令见 [README.md](README.md) 的 Install 一节。控制台只认环境变量，由启动器从私有伴生仓设置，逐项说明见 [configuration.md](skills/automation-management/reference/configuration.md)。

## 局限

只报告运行它的这台机器。运行历史来自循环事件日志，摄入之前滚掉的运行就没了，这一项在 [ROADMAP.md](ROADMAP.md) 里。真实数据只放在 [storage.contract.json](storage.contract.json) 描述的私有伴生仓；没有伴生仓时控制台报「未初始化」，不会往本仓写任何东西。

## 文档

[PHILOSOPHY.md](PHILOSOPHY.md) · [ROADMAP.md](ROADMAP.md) · [CHANGELOG.md](CHANGELOG.md) · [LICENSE](LICENSE)（MIT）

## 致谢与引用

本仓库用 [skill-smith](https://github.com/DaizeDong/skill-smith)（MIT）构建，background-task-core 使用自己的 [LICENSE](LICENSE)。引用 background-task-core 请用 [CITATION.cff](CITATION.cff)（GitHub 上的 "Cite this repository"）。
