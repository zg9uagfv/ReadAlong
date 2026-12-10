# Agent 规则初始化记录

目标是按实际工程填写 AGENTS.md 第 0、1、2、3、5 节，清除初始化模板，并验证所列命令。执行日期为 2026-11-30。

## 扫描依据

- `ReadAlong.xcodeproj/project.pbxproj` 为构建配置依据。仓库没有根目录包清单、测试 target 或测试计划。
- `ReadAlong.xcodeproj/project.xcworkspace/xcshareddata/swiftpm/Package.resolved` 锁定 argmax-oss-swift 1.1.1 和 swift-argument-parser 1.8.2。
- `git remote -v` 确认 origin fetch 使用 HTTPS，push 使用 SSH，均指向 zg9uagfv/EnglishReader。
- 初始分支为 main，跟踪 origin/main。暂存区为空；AGENTS.md 和一份用户 Word 文档为未跟踪文件。用户文档未被修改或暂存。
- 含隐藏目录的规则扫描仅发现根目录 AGENTS.md。没有 CLAUDE.md、嵌套 AGENTS.md、Cursor rules 或其他旧规则需要合并或删除。历史提案和审查记录保留。
- Codex marketplace 配置和插件清单确认当前安装为 pstack-claude 的 pstack 0.9.160。必需技能均出现在本次会话技能目录中。没有修改全局安装、路由配置或权限。

## 执行证据

命令均从仓库根目录执行。静态检查输出和退出码见本次会话工具记录；完整构建日志保留于本机临时目录，未加入 Git。日志中未发现凭证，文档仅摘录结果。

| 命令 | 退出码 | 结果与日志 |
| --- | --- | --- |
| `python3 scripts/check-pstack.py` | 0 | pstack 0.9.160，9 项必需技能文件可读。日志 `/private/tmp/englishreader-agents-init-pstack.log`。 |
| `PSTACK_PLUGIN_ROOT=/private/tmp/englishreader-no-such-pstack python3 scripts/check-pstack.py` | 1 | 主动负向测试。不存在的插件目录被拒绝，输出 `FAIL: Codex pstack plugin manifest not found`。这不是实际安装失败。 |
| `plutil -lint ReadAlong.xcodeproj/project.pbxproj` | 0 | 工程文件格式有效。 |
| `zsh -n scripts/package-make.sh` | 0 | 打包脚本语法有效，未执行安装。 |
| `xcrun swiftc -frontend -parse ReadAlong/*.swift` | 0 | Swift 语法检查通过，不代表独立完成类型检查。 |
| `xcodebuild -project ReadAlong.xcodeproj -scheme ReadAlong -sdk macosx -configuration Debug -derivedDataPath /private/tmp/englishreader-agents-init-derived CODE_SIGNING_ALLOWED=NO build` | 74，重试 0 | 首次在沙箱中遇到缓存权限和代理访问失败；获准在沙箱外原命令重试后 `BUILD SUCCEEDED`。日志 `/private/tmp/englishreader-agents-init-build.log` 和 `/private/tmp/englishreader-agents-init-build-retry.log`。 |
| `xcodebuild -project ReadAlong.xcodeproj -scheme ReadAlong -sdk macosx -derivedDataPath /private/tmp/englishreader-agents-init-derived CODE_SIGNING_ALLOWED=NO test` | 74，重试 66 | 首次同样受沙箱限制；获准重试后明确报错 `Scheme ReadAlong is not currently configured for the test action.`。日志 `/private/tmp/englishreader-agents-init-test.log` 和 `/private/tmp/englishreader-agents-init-test-retry.log`。 |

安装命令通过当前 Codex CLI 的 `plugin add --help` 和 `plugin marketplace add --help` 核对语法，已有插件无需重复安装。此检查不证明各外部模型服务连通。

## 审查与未验证范围

独立只读 Reviewer 已核对 AGENTS.md、插件自检脚本、工程配置、目录、依赖锁与 Git 远端，未发现阻塞问题。按其建议删除自检脚本中复述用途的模块说明，随后重新运行自检通过。保留解释器 shebang。没有修改业务代码、公共接口、工程文件或依赖锁。

macOS Debug 构建通过。应用单元测试和集成测试未验证，因为当前没有测试目标；未声称 test 命令通过。iPad 构建、UI 操作、系统权限、音频转写与模型下载、在线词典、付费语音接口均未验证。本次没有启动应用、读取真实用户数据或调用付费接口。

AGENTS.md 的自动推送白名单为空。远端分支保护和外部部署钩子没有核实；未提交、未推送。
