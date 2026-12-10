# 初始化与配置

读取时机：首次接入、切换客户端、项目配置未完成、工具缺失、升级或模型路由变化。本文负责配置与启用；研发步骤见 [研发流程](workflow.md)，验证和归档见 [验证与交付](verification.md)。

## 项目配置

仅填写从目标仓库核实的信息；未知项写“待确认：原因”，阻断依赖该信息的操作。

| 项目项 | 已核实配置 |
| --- | --- |
| 业务目标与运行形态 | 英语伴读客户端 `ReadAlong`（原名 EnglishReader），支持文章编辑/点词查词、系统/ElevenLabs/Deepgram 朗读、儿童模式、本地翻译，以及 macOS 本地高精度音频转写与逐词高亮（详见 [README.md](../../README.md)）。 |
| 技术栈、版本、包管理器与目标环境 | Swift 5.0 / SwiftUI / AVFoundation / Xcode 工程（`ReadAlong.xcodeproj`，`MACOSX_DEPLOYMENT_TARGET=15.0`、`IPHONEOS_DEPLOYMENT_TARGET=18.0`，`MARKETING_VERSION=2.5`）；依赖由 Xcode SwiftPM 管理，[Package.resolved](../../ReadAlong.xcodeproj/project.xcworkspace/xcshareddata/swiftpm/Package.resolved) 当前锁定 `FluidAudio`（`4f2da071b5c4d2fd948676163fb55a4a78e5de3c`）。 |
| 核心目录及职责、测试目录 | `ReadAlong/`（应用主源码及本地 Core ML 模型目录 `ReadAlong/Models/`，模型权重已入 `.gitignore`）、`ReadAlong.xcodeproj/`（主工程）、`EnglishReader.xcodeproj/`（历史遗留工程目录）、`scripts/`（`package-make.sh`、`check-pstack.py`、`tts-evaluation/` 隔离评测工具）、`docs/`（规则与评测记录）、`openspec/`（历史变更目录，无 `config.yaml` 与 `specs/`）。**无测试目录或测试 target**（`project.pbxproj` 仅含 `ReadAlong` 应用 target）。 |
| 构建 / 静态检查命令 | `plutil -lint ReadAlong.xcodeproj/project.pbxproj`；`zsh -n scripts/package-make.sh`；`xcodebuild -project ReadAlong.xcodeproj -scheme ReadAlong -sdk macosx -configuration Debug\|Release -derivedDataPath /private/tmp/readalong-derived CODE_SIGNING_ALLOWED=NO build`（历史构建证据见 [agent-rules-initialization.md](../agent-rules-initialization.md)）。 |
| 针对性 / 全量单测命令 | 待确认：当前仓库无测试 target 或测试计划（`xcodebuild test` 曾报错 `Scheme ReadAlong is not currently configured for the test action`，见 [agent-rules-initialization.md](../agent-rules-initialization.md)）。 |
| 隔离集成 / 运行态验证命令 | 隔离 TTS/ASR 评测工具见 [scripts/tts-evaluation/README.md](../../scripts/tts-evaluation/README.md)；主应用 GUI / iPad 运行态自动化验证命令待确认（尚未建立自动化 UI 测试）。 |
| 工作区模式：共享或独立 worktree | 待确认：尚未在团队级锁定单一工作区模式（当前主仓 `main` 为共享工作区）。 |
| 可自动推送的分支规则及无部署触发证据 | 待确认：白名单为空，远端分支保护与外部部署触发器未核实；未核实前不自动推送。 |

工具版本、入口、模型路由与授权记录见下文。


## 1. 快速补齐与后续启用

首次将本模板用于项目时，快速查阅 README、顶层目录、依赖配置和已有检查脚本；仅在必要时定点查看相关文档或代码。补齐过程最多用 2 分钟、读取 8 个文件，不全库扫描、不递归追读引用，不运行安装、构建或测试，也不启动其他 Agent。达到任一上限即停止，只填写已有直接依据的缺项；其余标注“待确认：原因”，随当前结果一并交付，不为补齐模板继续调查。已有信息引用其维护位置，不重复抄写；不猜测命令、授权或工具能力。后续仅在实际任务需要时核实相关缺项，不重复执行整套初始化。

上述预算包括阅读本模板，读取同一文件的不同片段仍计为一个文件；按需查看顶层目录，不递归遍历全库。快速补齐只填配置，不等于工具与保护机制已启用。第 3—6 节供后续任务实际依赖时使用，不要求在首次补齐时完成安装、试点或全部启用清单。日常任务按研发流程分级，未使用的客户端与技能无需逐一验证。

旧规则先比对，保留有效约束；涉及删除时先记录和备份。初始化、工具生成或升级前保留可恢复状态，检查所有生成差异，不使用 --force 自动清理旧文件。本文中的待确认项属于配置占位，不是执行命令。

## 2. 工具配置记录

| 配置项 | 已核实值 |
| --- | --- |
| OpenSpec 来源 | https://github.com/Fission-AI/OpenSpec |
| OpenSpec 精确版本、包管理方式、固定版本安装命令 | 待确认 |
| OpenSpec 客户端、生成入口、schema 与 profile | 待确认 |
| 规格位置；跨仓库时的版本对齐方式 | 仓库已有 `openspec/changes/`（3 个历史变更目录），缺 `openspec/config.yaml` 与 `openspec/specs/`；单仓无需跨仓库对齐，待初始化确认。 |
| pstack 官方来源及可复现版本或标识 | 待确认：历史记录 [agent-rules-initialization.md](../agent-rules-initialization.md) 记载 Codex 端曾核实 `pstack-claude` 的 `pstack 0.9.160`，本次快速补齐未复测，官方来源与三端统一锁定版本未核实。 |
| pstack 安装和可用性检查命令 | Codex 端有仓库脚本 `python3 scripts/check-pstack.py`（本次未运行）；agy / OpenCode 端安装与检查命令待确认。 |
| 技能清单及各客户端实际入口 | 当前 agy 会话已加载 `setup-pstack`、`deslop`、`thermos`、`thermo-nuclear-review`、`thermo-nuclear-code-quality-review`、`babysit`、`swarm` 等；完整流程必需技能（`poteto-mode`、`interrogate`、`unslop` 等）在 agy 未加载，Codex 与 OpenCode 入口待确认。 |
| Codex / agy / OpenCode 的版本、启动入口与规则加载证据 | agy 本会话自动注入根 `AGENTS.md` 全文并按需读取 `docs/agents/setup.md`；Codex / OpenCode 版本与规则加载本次未复测，待确认。 |
| 各客户端的供应商、端点、本地/云端、精确模型 ID、上下文限制及工具调用实测 | 待确认；客户端名称不能证明模型运行在本地 |
| 云端回退授权、数据保密和出境政策、费用预算 | 待确认；无授权不外发 |
| 多模型路由记录 | 启用时核实 pstack-models.md；否则记录不适用理由 |
| 三道人审责任人、记录位置和版本绑定方式 | 待确认 |
| 测试保护、CI、分支规则及部署触发证据 | 仓库无 `.github/` 等 CI 配置、无测试 target，当前仅“流程约束，未形成强制隔离”；远端分支保护与外部部署触发器待确认。 |
| 隔离账号、数据资源、日志脱敏与回滚安排 | 待确认：应用涉及 ElevenLabs / Deepgram 钥匙串 API Key 与在线词典，尚未核实隔离测试账号与回滚演练证据（当前不触及真实用户数据或付费接口）。 |
| 应急流程及授权记录位置 | 待确认；未批准不得自行启用 |

## 3. 自检与修复

1. 核对 `openspec --version` 与锁定版本；读取 `openspec --help` 和当前任务所需子命令帮助，检查 config.yaml 与生成入口。
2. 已有规格在确认锁定版本支持后运行 `openspec validate --all --strict --no-interactive`。空仓库通过试点后启用，不把空目录当成集成成功。
3. 仅用已批准的版本和工具选择执行初始化。执行 openspec init 或 openspec update 前备份、之后审查差异；不得日常自动安装 latest 或升级全局环境。
4. 核实客户端能加载并执行实际技能；同名文件存在不足以证明有效。AI 斜杠命令不等于 shell 命令，不能直接照搬执行。
5. 工具缺失时，在既有授权内按已核实方式安装并验证。安装方式未知、验证失败或权限不足时报告实际阻塞；可只读排查和准备配置，不静默切换为无 OpenSpec/pstack 的业务实现。
6. 安装、联网、遥测和全局配置修改服从权限及数据政策；优先仓库内可复现的安装方式。

## 4. 技能与模型路由

技能的必需条件统一以 [研发流程第 2 节](workflow.md#2-角色职责) 为准；本文只登记版本、入口与可用性。缺少本任务必需入口时按第 3 节修复或报告，不自行以普通聊天代替已要求的技能，也不虚构调用。轻量任务未触发的技能不构成阻塞。

完整流程使用 interrogate 前，须用实际可用的 setup-pstack 入口生成并核实 pstack-models.md，尤其是 reviewers、保密范围和预算。审查者限于 Codex、agy、OpenCode 中已配置并获授权的执行路径；条件允许时采用不同模型家族，单厂商用不同规格或推理深度的独立实例。不把不同角色名称当作独立审查；任何客户端都不因本规则获得调用其他客户端的能力。

默认路由意图统一见 [研发流程角色表](workflow.md#2-角色职责)。本模板只配置 Codex、agy、OpenCode；执行工具和 CLI 名称按实际安装核实。分别记录客户端与其模型，不把 OpenCode 等同于本地模型。只有确认为本地端点且工具调用实测通过时，才作为本地优先路径。

Coder 的已配置首选模型不可用、上下文超限或连续两次未通过 Reviewer/Tester 门禁时，按路由顺序回退。跨客户端先确认调用工具和交接能力，不能假定可自动启动或控制另一客户端。切换前核对模型端点、外发与预算授权，交接当前 change、候选版本、测试基线及阶段记录；记录原因且不扩大写权限。授权或能力不足时保留材料并报告。

Web、Electron、CLI 等按项目需要建立 create-verification-skill 的运行态验证入口与 Feature Map；高风险并发、状态机、解析器或 unsafe 模块按需采用 create-formal-verification-skill。重大变更或定期通过 maintain-verification-skill 维护。纯文案、胶水代码和一次性脚本不强制建立整套底座。具体证据边界见验证文档。

## 5. 启用清单

仅用于声明完整流程已启用，不作为 L0/L1 任务的前置条件。按本项目实际使用的客户端与能力核对，未使用项记“不适用”。

仅在适用项完成并有证据后，将根 AGENTS.md 状态改为“已初始化”，附启用记录位置。不适用项写明原因；未确认项明确阻断对应操作。

- [ ] 本文真实技术栈、目录、检查命令、工作区模式与分支规则已核实。
- [ ] 本文工具版本、安装、入口、模型 ID、授权与预算已填写，实际加载和工具调用成功。
- [ ] 完整流程必需的多模型路由完成实跑；按适用条件建立的项目验证底座通过实跑，不适用部分记录理由。
- [ ] 真实试点跑通规格、人审、有效 Red 或替代证据、实现、独立审查、验证、同步归档，保存记录。
- [ ] 三道人审责任人和版本绑定已落实；验收或测试语义变化会使相应审批失效。
- [ ] 在隔离环境试验未经批准的测试/配置修改、Hook 绕过及跳过测试，确认 CI 和分支保护按声明阻断。
- [ ] 核实测试账号和资源隔离、日志脱敏、代码外发及费用政策；迁移/发布有适用的回滚与演练证据。
- [ ] 试验测试受控修订、规格冲突及归档失败恢复，不丢失原规格或误用旧验证。

保护能力的判定与状态标注见 [测试冻结和修订](verification.md#2-测试冻结和修订)。

## 6. 安装位置与维护

将交付目录中的 AGENTS.md 放在目标仓库根目录，三份子文档保持 docs/agents/ 下的相对路径。子文档使用普通 Markdown 文件，不另建同名 AGENTS.md，也不要求每次开场全部加载。

分别在 Codex、agy、OpenCode 中记录以下验收结果及客户端版本；未测的客户端标记“未验证”，不宣称三端兼容已通过：

| 验收项 | Codex | agy | OpenCode |
| --- | --- | --- | --- |
| 从目标仓库启动后根规则完整加载 | 待验证 | 待验证 | 待验证 |
| Coder 实现前主动读研发流程，验证前主动读验证文档 | 待验证 | 待验证 | 待验证 |
| 所需技能实际加载；具备已授权的模型/客户端调用入口 | 待验证 | 待验证 | 待验证 |
| 新会话、交接或客户端支持的压缩后按记录恢复 | 待验证 | 待验证 | 待验证 |

保持一份共享规则源，核对各客户端全局及项目规则有无冲突；若需额外配置加载入口，记录实际设置，不复制维护另一套规则正文。不要把路径引用当成自动导入保证；配置加载预算时还需考虑路径上的其他规则。

工具升级后重新核对生成文件、schema、入口、归档和权限语义，重跑受影响试点。官方 main 分支不是锁定发布版保证；以采用版本的帮助与实际行为为准。

参考入口：[OpenSpec](https://github.com/Fission-AI/OpenSpec)、[CLI](https://github.com/Fission-AI/OpenSpec/blob/main/docs/cli.md)、[集成](https://github.com/Fission-AI/OpenSpec/blob/main/docs/supported-tools.md)、[schema](https://github.com/Fission-AI/OpenSpec/blob/main/schemas/spec-driven/schema.yaml)。这些链接供版本核对，不代表本文已验证某个具体发布版。
