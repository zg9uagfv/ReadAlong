# Owner 验收与人审③材料

## 当前候选

- 分支：`feat/add-word-phonics-coder`，基线 `3419137a28f4d572107a70b3cd7a24da4b770140`，未提交工作树。
- 评审状态：agy `gemini-4-neon-high` 对第 5 轮候选复审为 `REQUEST_CHANGES`（两项 Medium 状态机问题、一项 Low 证据计数问题；完整结论见 [review.md](review.md)）。第 6 轮按结论修正暂停保持后的儿童词索引、区分用户 resume 与自动重试、纠正检查计数，并收紧 popover 播放归属和 Automatic 回退。第 6 轮 macOS 与 iOS Simulator Debug clean build 均通过；agy Gemini Neon 对第六轮完整候选只读复审 `PASS`，无可执行缺陷，评审绑定的 7 个哈希与本文件一致（完整结果见 [review.md](review.md)）。此前第二轮 `PASS` 仅绑定 WAV 替换前哈希，作历史记录。
- 候选文件 SHA256（2026-12-18 修复轮 6 后重算，绑定第六轮 macOS/iOS clean build）：
  - `ReadAlong/ContentView.swift`：`268003012002340af47dd7f3186560438bbc87abae4a331256f0479e9bcbf7d1`
  - `ReadAlong/PreferencesView.swift`：`9b8d241599814e2ad517f83c5a1eb93e513b2b582c007d8d5aa1bd1dfa584070`
  - `ReadAlong/SpeechController.swift`：`edca3f3f3cec69124f8646615f50dd48eac6ec58ad1e23533534efdc520450be`（修复轮 6 变化）
  - `ReadAlong/WordDetailView.swift`：`e21a0e062ad11169a2e9c3b4b0c9ef481b4890e8dd163d8ce04aedbaafbbf486`
  - `ReadAlong/WordPhonics.swift`：`6f7d21bf10091daa5c8666df1bc423e0a83c45ad2e8356ec56ebc5c39f3f732f`
  - `ReadAlong.xcodeproj/project.pbxproj`：`7339882839b7f78e6d1d0fb45b0325d986fa5195db405b393364c93ba08cdd0a`
  - `Package.resolved`：`536b15be4b37880d08c4354eb579409a74e2d138dd11561fc9214724640a957e`
- 第六轮构建日志：`/private/tmp/readalong-phonics-review-routing/macos-round6-clean.log`、`ios-round6-clean.log`；两者均 `BUILD SUCCEEDED`。`git diff --check` 通过。定向检查计数复核：轮 5 signed Swift 检查为 43 PASS / 1 SKIP / 0 FAIL；不覆盖轮 6 控制器状态机新增行为。
- **当前 iPad 模拟器启动检查（2026-12-18，独立 QA 设备）**：候选工作树以 `xcodebuild -project ReadAlong.xcodeproj -scheme ReadAlong -destination 'id=E0F0E932-ABC1-4268-8858-04955F911782' -configuration Debug -derivedDataPath /private/tmp/readalong-phonics-current-ipad-derived -clonedSourcePackagesDirPath /private/tmp/readalong-phonics-clean-upstream-20261217-2030/SourcePackages PRODUCT_BUNDLE_IDENTIFIER=com.example.ReadAlong.PhonicsQA CODE_SIGNING_ALLOWED=YES CODE_SIGNING_IDENTITY=- build` 构建，结果 `BUILD SUCCEEDED`，日志 `/private/tmp/readalong-phonics-current-ipad-build.log`。安装并启动于新建的 iPad mini A20 Pro / iOS 27.2 模拟器，PID 10547。截图 [`ipad-simulator-launch-20261218.png`](../../../.audit/add-word-phonics/ipad-simulator-launch-20261218.png)，SHA-256 `38b5244ecab0c52383300d4b8ebadbdf808955f7f835a1b2b4f33bed0ad2e381`。实际画面为正常的 “Start Reading English” 起始页；这仅证明 iOS 构建、安装、启动路径，未触达词卡，iOS 侧 P01 未完成。环境没有 `Simulator.app`（Xcode Developer/Applications 目录不存在）、工程没有 UI test target，`simctl io` 只提供截图/录屏等设备 I/O，故无法注入点击或文本。现有 macOS 词卡运行证据仍按下方 P01–P08 表记录为部分通过/未验证；iOS 侧交互未验证，P02 离线词典、P03–P05 播放/打断、P06 失败处理、P07 规则表、P08 无可靠拆音仍需可交互 UI 运行环境。第一次使用全新空 SwiftPM 目录获取 GitHub 依赖停滞，已停止；本次构建复用了此前已解析且锁定 `FluidAudio` revision 的依赖 checkout。此前干净上游解析与 macOS 构建证据保持见上方记录。
- **音频人审材料现状**：旧的 44 WAV 人审表对应资源已随候选移除，不能当作当前候选的签收表。新音源是系统 IPA 合成，只有用户曾试听确认的 `/n/` 与 `pin` 有明确听感反馈，其他音素尚未逐项人耳审阅。Phonicademy 49 个 MP3 和三词及长词本地试听页仅用于本机对照，不在 app 资源内，也不纳入本次推送。试听页包含 `pin`、`read`、`listen`、`fantastic`、`handstand`、`grandstand`；`listen` 明示缺独立 schwa 录音并使用 syllabic `/n̩/` 说明。Owner 仍需决定旧表如何关闭/替换，并指定当前系统声音、IPA、例词逐项听审记录及验收人。
- 修复轮改动范围：轮 1 为拼读选声与合成 IPA、`didStart` 前竞态、暂停保持与在线 TTS 在途协调、词卡卸载停止、验收材料；轮 2 仅改 `SpeechController.swift` 的重新入队路径（源头记录文章请求参数、直接单词请求描述符与重新入队分支、暂停保持冲刷标记）；轮 3 改 `SpeechController.swift` 与 `WordPhonics.swift` 的重入队决策（新增 `currentUtteranceStarted`，过期 `didStart` 不再重入队，改由终态回调按「当前请求是否从未开始」冲刷确认重入队；新奇声音排除扩展到用户选定层）；轮 4 改 `SpeechController.swift`、`WordPhonics.swift`、`WordDetailView.swift`、`PreferencesView.swift`（冲刷基线 + 每请求重试上限、闸门原子判定 `evaluateDidStart` 与冲刷停止计数、主线程不再二次 stop、delegate `nonisolated` 与 `DispatchQueue.main.async` 严格 FIFO、新奇排除三层判定与 `fallbackVoice(for:)`、暂停中改设置与在线 TTS 失败出口、选择器隐藏新奇声音）；轮 5 改 `SpeechController.swift`、`WordPhonics.swift`、`WordDetailView.swift`、`ContentView.swift`、`PreferencesView.swift`（入队 `isRetry` 参数使每请求一次上限真实生效、闸门在途/已完成双计数与 `hasFlushStop(since:)`、新奇判定去整段前缀改精确遗留 ID 并存入选项、`handleDidStart` 身份守卫与暂停保持竞态转入、文章朗读回退恢复质量优先、儿童模式未重试失败干净结束会话、词卡归属令牌卸载停止、声音过滤口径一致化）。词卡 UI、口音选择、拼读顺序与高亮路径未改。
- 修复轮构建：macOS 与 iOS Simulator Debug 均 `BUILD SUCCEEDED`（Xcode 27.2 / 27B52）。轮 5（历史候选，clean 全量重建、全新 derived data）日志 `/private/var/folders/rx/8m126mm105v7bq5sf5fl8ms40000gn/T/opencode/build-logs/macos-debug-20261218-round5-clean.log`、`/private/var/folders/rx/8m126mm105v7bq5sf5fl8ms40000gn/T/opencode/build-logs/ios-sim-debug-20261218-round5-clean.log`；轮 4 日志 `macos-debug-20261218-fix6-clean.log`、`ios-sim-debug-20261218-fix6-clean.log`，轮 3 日志 `macos-debug-20261218-fix4.log`、`ios-sim-debug-20261218-fix4.log`，轮 2 日志 `macos-debug-20261218-fix2.log`、`ios-sim-debug-20261218-fix2.log`，轮 1 日志 `macos-debug-20261218.log`、`ios-sim-debug-20261218.log`（同目录，仅作历史；轮 3 第一版同步闸门尝试的 `fix3` 日志同样仅作历史，其代码已被轮 3 重新设计取代）。

## 拼读音源替换为系统语音（2026-12-18）

- 背景：用户试用反馈 eSpeak 1.48 捆绑 WAV 整体听感不舒服（`pin` 的 `/n/` 最明显），随后试听临时 Swift `AVSpeechSynthesizer` IPA 原型，确认 `/n/` 与 `pin` 听感正常。
- 变更：`WordPhonicsPlayer` 改用自持 `AVSpeechSynthesizer`，每段与整词经 `AVSpeechSynthesisIPANotationAttribute` 音标注解实时合成，语速 0.8 倍系统默认（用户确认值）。高亮只在 `didStart` 后更新；停止或新请求先使旧 utterance 失效，过期回调按 utterance 身份忽略；口音语音缺失时显示错误，不降级为字母名拼读或其他口音。（替换当轮的选声为 `EnglishVoiceOption.preferred(for:)` + 语言回退，已被下列修复轮的分层选声取代。）
- 移除：`ReadAlong/PhonicsAudio/`（44 个 eSpeak WAV 及 SOURCES.md）、Xcode 工程中的 PhonicsAudio 资源引用、目录/播放器中的 clip 名管线。词卡 UI、口音选择、拼读顺序、单段重听、整词收尾、高亮、停止/切换与失败提示路径未改。
- 构建：macOS 与 iOS Simulator Debug 构建均 `BUILD SUCCEEDED`（`ReadAlong/Models/` 为空目录补齐，与既往构建口径一致；未验证本地模型权重）。该轮日志未存档路径，构建结论由修复轮重新验证（见下）。
- 边界与未验证项：
  - 听感确认仅覆盖用户试听的 `/n/` 与 `pin` 原型；其余词条与音标注解尚未逐项人审，不得宣称全部 IPA 发音已获人审签收。
  - 实际音色取决于宿主已安装系统语音；各口音语音清单与真机实际发声未验证。
  - P06（WAV 损坏）场景随录音删除而过时；verification.md 已冻结未修订，需将失败场景改为例如语音缺失/合成中断的形式。该项开放，交 Tester/owner 审。
  - [audio-listening-audit.tsv](audio-listening-audit.tsv) 及其 SHA256 复核命令针对已删除的 WAV，保留为历史记录，当前执行会因文件不存在而失败；该表关闭或替换方式开放 owner 审。
  - [proposal.md](proposal.md)（「逐音素材随应用提供」）与 [specs/word-phonics/spec.md](specs/word-phonics/spec.md)（「拼读录音无法播放」等措辞）仍描述捆绑录音方案；二者属 Analyst 维护且绑定人审①，Coder 未改动，需 Analyst 评估措辞更新并视语义变化重过人审①。

## 音源评审修复轮（2026-12-18）

agy 对替换候选的 `REQUEST_CHANGES` 六项发现全部修复（逐项对应见 [review.md](review.md)），要点与证据：

- **合成 IPA 分离**：展示 IPA 不变；合成使用独立的 `synthesisIPA`。仅 `chair` 需 US 覆盖（整词 `/tʃɛɹ/`、段 `air` `/ɛɹ/`）——评审实测 Apple US 音素解析不接受 `/er/`（Voice 4 纯静音、Samantha 坍缩 `/ɝ/`）。目录扫描确认 `chair` 是唯一 `/er/` 词条；UK 未被标记，未改动。
- **分层选声**：选定声音（语言完全一致）→ 语言系统默认声音（完全一致；本机 en-US 即已批准原型 Samantha）→ 非新奇排序首选 → 错误提示。每层严格校验 `.language`（评审实测 `AVSpeechSynthesisVoice(language: "en-ZZ")` 前缀解析返回 en-US Samantha）；新奇/Eloquence 声音不进回退层；词卡把阅读设置的 `selectedVoiceIdentifier` 传入拼读。复核探针 `tts-voice-evidence.swift` 重现了评审的全部选声事实。
- **`didStart` 前竞态**：探针 `tts-race-probe.swift`（Samantha 与 Voice 4，场景 A–D）证实：`didStart` 前 `stopSpeaking(.immediate)` 返回 false 且不取消；`didStart` 内 stop 返回 true 但冲刷整个队列；重新入队的替换 utterance 完整播放。修复据此实现（过期 utterance 在 `didStart` 停止 + 当前请求重新入队）。**（2026-12-18 后续更正：该「过期 utterance 在 `didStart` 停止 + 当前请求重新入队」描述已被取代——轮 3 改为终态冲刷确认重入队（过期 `didStart` 不再触发重入队），轮 4 进一步把停止收敛到回调线程闸门单次原子判定、主线程不再二次 stop、重入队加冲刷证据与每请求一次重试上限，见下「修复轮 3/4」。）**
- **卸载与协调**：`WordDetailView.onDisappear` 停止拼读；最近文章/编辑/粘贴/导入切换清除 `selectedWord`；音频源切换停止拼读。SpeechController 处理在线 TTS 合成在途与 `didStart` 前系统朗读的暂停/恢复。探针 `tts-pause-hold-probe.swift`（Samantha 与 Voice 4，场景 E–G）验证暂停保持状态机：保持→`didStart` 停止→恢复重入队完整播放；`didStart` 前恢复不重复入队；冲刷窗口内恢复不结束会话。
- **材料完整性**：本文件哈希已全部重算并绑定当前代码；删除的 44 WAV 与替换前 `PASS` 行已标记为历史；构建日志附路径与命令（见「当前候选」）。
- **探针文件位置**：`/private/var/folders/rx/8m126mm105v7bq5sf5fl8ms40000gn/T/opencode/tts-race-probe.swift`、`tts-pause-hold-probe.swift`、`tts-voice-evidence.swift`；运行方式 `PROBE_SCENARIO=<A–G> PROBE_VOICE=<identifier> swift <file>`（临时目录文件，不随 PR 携带；评审如需复核可要求重建）。
- **未验证范围不变**：人耳听验仍仅 `/n/` + `pin` @ Samantha；iOS/iPadOS 运行时音频与双合成器行为未测；P01–P05、P07–P08 运行态未覆盖；P06 处置、proposal/spec 措辞仍待 Tester/owner 与 Analyst/owner。本轮未做运行时验收，不宣称 gate ③。

### 修复轮 2（重新入队路径，2026-12-18）

独立复核在修复轮 1 新增的重新入队路径发现两处缺陷，均限于 `SpeechController.swift`，已全部修复（逐项与证据见 [review.md](review.md)「Audio-source findings fix round 2」）：

- **参数保持**：`startNormalSpeech` 在入队源头记录 `normalAccent`/`normalSpeed`，过期 utterance 冲刷后的重新入队保持同一口音、语速、基准词位置、文本；声音与代词 IPA 注解经 `makeUtterance` 以同一口音重新解析。探针场景 I（Samantha 与 Voice 4）证实重入队 utterance 为 `en-GB rate=0.6 base=2`，修复前为 en-US/0.45 初值。
- **直接单词点读**：新增 `DirectWordRequest` 描述符与不触碰会话状态的 `enqueueDirectWord`，`reEnqueueCurrentRequest()` 增加 direct-word 分支；描述符随会话重置与结束清除，暂停保持窗口内保留。探针场景 H 证实被冲刷的单词请求按原参数重入队、完整播放一次、会话只结束一次。
- **暂停保持交互**：保持期间过期 utterance 的 stop 冲刷队列后置 `heldUtteranceFlushed`，恢复时从保持位置重入队（探针场景 J，两种声音通过）。**（2026-12-18 后续更正：轮 3 已把冲刷标记移入 `finish()` 终态回调（按「当前请求从未 didStart」判定），轮 4 进一步处理「恢复先于 `handleDidStart`」竞态（`.heldCurrent` 判定后用户已恢复时不置 started/flushed，由 `finish()` 按冲刷证据授权重入队一次），见下「修复轮 3/4」。）**
- **探针缺口（明示）**：场景 I 中被冲刷的 en-GB utterance 在两种声音上仍会开始发声，产生单次重复播放；该竞态当时归因于 `AVSpeechSynthesizer` 异步队列固有（`didStart` 内 stop 不保证冲刷全部队列项），本层未消除，留待评审处置与运行态验收。探针镜像状态机而非编译后的控制器类；未覆盖 iOS/iPadOS 运行态与人耳听感。**（2026-12-18 修复轮 3 更正：「固有竞态」归因不成立——重复发声由应用侧从过期 `didStart` 无条件重入队造成，已重新设计为终态冲刷确认重入队并消除，见下「修复轮 3」。）**
- 探针文件：`/private/var/folders/rx/8m126mm105v7bq5sf5fl8ms40000gn/T/opencode/tts-reenqueue-probe.swift`（场景 H/I/J；运行方式 `PROBE_SCENARIO=<H|I|J> PROBE_VOICE=<identifier> swift tts-reenqueue-probe.swift`；临时目录文件，不随 PR 携带）。

### 修复轮 3（重复发声根因更正与重新设计，2026-12-18）

独立复核指出轮 2 遗留缺口（场景 I 单次重复播放）未消除、「固有竞态」归因需要验证，同时发现新奇声音仍可经 `selectedVoiceIdentifier` 选定层进入教学播放。本轮两项修复保留前两轮全部改动（逐项与证据见 [review.md](review.md)「Audio-source findings fix round 3」）：

- **根因更正**：机制探针（R1–R8）与状态机探针证明 `didStart` 内 `stopSpeaking(.immediate)` 返回 true 并冲刷尚未提交的队列项，但已提交的当前请求会存活冲刷并自行开始发声——重复发声的真实成因是旧设计从过期 `didStart` **无条件**重新入队（存活请求 + 重入队副本先后各播一次），而非合成器固有竞态。
- **冲刷确认重入队**：新增 `currentUtteranceStarted`（`currentUtterance` 赋值置 false、其 `didStart` 到达置 true）；`handleDidStart` 过期分支只做幂等兜底停止；`SpeechController.finish()` 仅当「wasCurrent 且从未 didStart」（被冲刷）时重入队一次，暂停保持分支同条件置 `heldUtteranceFlushed`；`WordPhonicsPlayer` 在 `handleDidFinish`/`handleDidCancel` 按同一原则处理。判定不变量与合成器提交时序无关：当前请求恰好一次 didStart。
- **新奇排除扩展到选定层**：`SpeechController.makeUtterance` 与 `WordPhonicsPlayer.voice(for:selectedVoiceIdentifier:)` 的用户选定声音层均校验 `!EnglishVoiceOption.isNoveltyVoice`；产品设置指向新奇/Eloquence 声音时落入既有安全回退链，不跨口音回退不变。
- **探针证据**：`tts-sync-gate-probe.swift` 第二版（逐行镜像修复后控制器）场景 K/L/M/N1/N2/O × sync/deferred × Samantha/Voice 4 共 24 次运行全部 PASS。K 与 L 分别覆盖两种冲刷形态（当前存活 → 恰好一次、无重入队；当前被冲刷 → didCancel 无 didStart → 冲刷确认重入队 → 恰好一次）；**deferred 对照全部 PASS** 证明根因是无条件重入队而非回调分发方式。M 证实用户已 stop 时无重入队无新 utterance；N1/N2 证实暂停保持冲刷标记与恢复重入队恰好一次；O 证实 didStart 内同步 stop 阻止下一排队段开始。前次 M（说明行误计）与 O（标签截断假阳性）判定缺陷已修复。回调线程事实：本机全部 128 条 delegate 回调 `main=true`，闸门仍锁保护，设计不依赖分发时序。场景 P 证实选定层新奇排除（本机 26 个 en-US 新奇声音含 8 个 Eloquence）。运行输出 `gate2-samantha-*.txt`、`gate2-v4-*.txt`（`/private/var/folders/rx/8m126mm105v7bq5sf5fl8ms40000gn/T/opencode/`）。**（2026-12-18 修复轮 4 更正：上述「× Samantha/Voice 4 共 24 次运行全部 PASS」的 Voice-4 覆盖声明不实——轮 3 评审核验全部 12 份 `gate2-v4-*.txt` 确认每条 en-US utterance 实际运行在 Samantha（0/12 在 Voice 4）：未签名编译二进制解析 gryphon 失败后静默回退且未使断言失败。12 次 Samantha 运行有效；轮 4 已给探针入口加解析断言（解析失败 FATAL 退出）并经 Apple 签名 `swift` 在真实 Voice 4 重跑 12 组合（`gate3-v4-*.txt`，24 条 en-US utterance 全部 gryphon、0 条 Samantha，12/12 PASS；镜像对应轮 3 状态机）。）**探针镜像状态机而非编译后控制器类，不覆盖 iOS/iPadOS 运行态、人耳听感与实际 UI 交互。
- **候选哈希**（绑定 fix4 构建）：`ReadAlong/WordPhonics.swift` `eac097dd…`、`ReadAlong/SpeechController.swift` `cbff70d5…`；其余四个候选文件与轮 2 一致（完整哈希见「当前候选」）。
- 本轮未做运行时音频验收与人耳听验（仍仅 `/n/` + `pin` @ Samantha 获用户确认）；未改冻结 `verification.md`（P06 处置待 Tester/owner）、未改 proposal/spec（捆绑录音表述待 Analyst/owner）。不宣称 gate ③。

### 修复轮 4（轮 3 评审六项发现，2026-12-18）

轮 3 独立复核为 `REQUEST_CHANGES`（六项可执行发现，评审绑定哈希经核验与编辑前工作树一致），本轮全部修复并保留前三轮改动（逐项与证据见 [review.md](review.md)「Audio-source findings fix round 4」）：

- **无界重试消除**：两个控制器的终态回调重入队改为「didStart 从未到达 + 入队后确有闸门冲刷停止 + 本请求未重试过」三条件同时成立；无冲刷证据（音频会话中断、语音资产损坏、合成失败）或重试耗尽时干净失败。闸门新增冲刷停止计数（仅在回调线程原子判定时递增），每条入队路径记录基线。**（2026-12-18 修复轮 5 更正：本条的「每请求至多一次的 Retry 上限」未真实生效——重入队经的三条入队路径无条件重置 `currentUtteranceRetried`；且「判定即递增」计数与 `stopSpeaking` 执行之间存在基线竞态窗口，窗口内入队的有效请求可能被在途停止冲刷后被误判无证据。轮 5 已加入队 `isRetry` 参数与闸门在途/已完成双计数，见下「修复轮 5」。）**
- **主线程不再二次 stop**：`handleDidStart` 主线程分支删除 `stopSpeaking` 兜底（队列形态 K 下会误杀存活/新开始请求）；停止只在回调线程闸门单次锁判定处发生，判定结果（`.active`/`.stale`/`.heldCurrent`）随回调传入。`WordPhonicsPlayer` 分发由 `Task { @MainActor }` 改为 `DispatchQueue.main.async`（严格 FIFO）；`SendableUtteranceBox` 桥接消除 Sendable 告警。
- **暂停恢复竞态与闸门原子性**：`isStale`/`isHeldCurrent` 合并为原子 `evaluateDidStart`（消除 TOCTOU）；`SpeechController` 四个 delegate 方法 `nonisolated`（`#ConformanceIsolation` 告警消除）；`.heldCurrent` 且用户已恢复时不置 started/flushed，由 `finish()` 按冲刷证据授权重入队一次（原路径静默结束会话）。
- **新奇排除完整化**：`isNoveltyVoice` 三层判定（voiceTraits + 标识前缀 + 名称集合，补 `Fred`）；`preferred(for:)` 替换为 `fallbackVoice(for:)` 严格分层（系统默认完全匹配 + 非新奇 → 精确匹配非新奇排序首选 → nil）；拼读选声第 2 层（系统默认）补新奇校验；**阅读设置声音选择器隐藏新奇声音**（评审留予决定项：播放已一律忽略新奇声音，选择器继续列出会允许选中播放时静默失效的声音）。**（2026-12-18 修复轮 5 更正：本条的标识前缀层含 `com.apple.speech.synthesis.voice.` 整段前缀，会误伤该命名空间下的自然声音（Alex 等；宿主实测该命名空间仅 Fred/Junior/Kathy/Ralph 缺 novelty 特征），轮 5 已改为 voiceTraits 为主 + `com.apple.eloquence.` 前缀 + 四个遗留机器音色精确标识；本条的 `fallbackVoice(for:)` 「系统默认优先」分层会被 Compact 系统默认遮蔽已下载高质量声音（宿主实测 en-US 默认 Samantha quality 1 vs 已安装 gryphon quality 2），轮 5 已恢复质量优先（精确匹配非新奇排序首选 → 系统默认 → nil），拼读播放的系统默认优先口径不变。）**
- **暂停中改设置与在线 TTS 失败**：`updatePlaybackSettings` 暂停路径只记录参数与重启位置、清空在途 utterance、绝不在暂停中入队发声（儿童模式恢复经空队列分支、普通模式经保持分支）；`startElevenLabsChildChunk` catch 与两个在线 TTS 失败出口补暂停守卫（不设 `lastError` 警报、不回退系统语音、正确结束会话状态）。
- **证据更正**：本文件与 review.md 的「Voice 4 覆盖」失实声明已就地更正；探针入口加 `PROBE_VOICE` 解析断言；真实 Voice 4 重跑 12 组合全部 PASS（`gate3-v4-*.txt`）；过期文档注释（轮 1/2 描述、`WordPhonicsPlayer` 类注释）更新为现行口径。
- 次要附注：`WordDetailView.voiceIdentifier` 声明移至 `speak` 前（`#TrailingClosureMatching` 告警消除，无布局变化）；评审所述「共享播放器 `.onDisappear` 快速切换弹框低概率竞态」未处置，列为未决项。**（2026-12-18 修复轮 5 更正：该未决项已处置——播放器登记 `playbackOwnerID`，词卡卸载经 `stop(ifOwnedBy:)` 仅停止仍归属本词卡的播放，见下「修复轮 5」。）**
- 构建：clean 全量重建（全新 derived data）macOS 与 iOS Simulator Debug 均 `BUILD SUCCEEDED`（Xcode 27.2 / 27B52），日志 `macos-debug-20261218-fix6-clean.log`、`ios-sim-debug-20261218-fix6-clean.log`。评审点名的两条告警（`#ConformanceIsolation`、`#TrailingClosureMatching`）两平台 0 次出现；clean 重建告警集与 fix4 增量基线相比无新增（既有告警位于本轮未触碰代码：`SpeechController.swift:889–895` ElevenLabs 儿童合成任务、`AudioPlaybackController.swift`/`ElevenLabsSpeech.swift` 未修改文件）。
- 候选哈希见「当前候选」（修复轮 4 绑定值）。
- 本轮未做运行时音频验收与人耳听验（仍仅 `/n/` + `pin` @ Samantha 获用户确认；合成参数未动）；实际控制器类单元测试（评审建议）未决；未改冻结 `verification.md`、未改 proposal/spec。不宣称 gate ③；本轮后候选需重新送审。

### 修复轮 5（轮 4 评审五项发现与低严重度附注，2026-12-18）

轮 4 独立复核为 `REQUEST_CHANGES`（五项可执行发现：2 High、3 Medium；评审绑定的 7 项候选哈希经核验与编辑前工作树一致），本轮全部修复并处置低严重度附注，保留前四轮改动（逐项与证据见 [review.md](review.md)「Audio-source findings fix round 5」）：

- **重试上限真实生效 + 冲刷证据竞态（High）**：轮 4 的每请求一次重试是名义上限——重入队经的三条入队路径无条件重置 `currentUtteranceRetried`。现入队路径（`startNormalSpeech`/`speakNextChildWord`/`enqueueDirectWord`/`playPhase`）新增 `isRetry` 参数，仅全新请求重置重试标记，重入队保留已重试标记。闸门冲刷证据由单一「判定即递增」计数改为在途/已完成双计数（`evaluateDidStart` 递增在途，`stopSpeaking` 返回后 `recordFlushStopCompleted()` 转完成），终态确认 `hasFlushStop(since:)` 覆盖「已计数、未停止」竞态窗口——窗口内入队的有效请求被在途停止冲刷后不再被误判无证据而假性失败。
- **新奇判定去整段前缀（High）**：`com.apple.speech.synthesis.voice.` 整段前缀黑名单会误伤该命名空间下的自然声音（Alex 等）。现以 `voiceTraits.contains(.isNoveltyVoice)` 为主，叠加 `com.apple.eloquence.` 前缀、四个遗留 MacinTalk 机器音色（Fred/Junior/Kathy/Ralph）精确标识与名称集合；`EnglishVoiceOption` 新增 `isNoveltyVoice` 存储属性，`available(for:)` 构造时以同一静态判定存入，选择器/回退/播放选定层共享同一事实来源。
- **`handleDidStart` 两处竞态（Medium）**：`.heldCurrent` 加身份守卫（仅 `utterance === currentUtterance` 且保持仍生效才标记已冲刷，过期保持回调不再污染后继请求）；`.active` 补暂停保持竞态处理（回调线程判定活动与主线程记录保持之间的竞态下，当前请求立即 `pauseSpeaking` 转入保持——成功清标记置 started，失败停止并标记已冲刷，恢复时从保持位置以当前参数重启），消除「暂停中出声 + Resume 挂起」。这是「主线程绝不二次 stop」原则的唯一例外（身份守卫保证不误杀），已写入文档注释。
- **文章朗读回退恢复质量优先（Medium）**：轮 4 的 `fallbackVoice(for:)` 系统默认优先会被 Compact 系统默认遮蔽已下载高质量声音。现恢复质量优先（`available(for:)` 排序首个非新奇 → 精确口音系统默认 → nil）；拼读播放的系统默认优先口径（用户试听确认的 Samantha 原型）不变，两个口径在代码注释与 design.md 分别注明。
- **儿童模式失败干净结束（Medium）**：`finish()` 中未重试的 `didStart` 前失败且重入队未获授权/失败时，经新增 `endSpeechSession()` 直接结束会话，不再落入 `scheduleNextChildWord()` 静默跳过剩余儿童词。
- **低严重度附注处置**：词卡归属令牌（`WordPhonicsPlayer.playbackOwnerID` + `stop(ifOwnedBy:)`）使旧词卡卸载不再停掉新词卡已开始的播放（轮 4 未决项关闭）；`hasHighQualityVoice` 只统计非新奇声音；口音切换选定声音重置与选择器排除口径一致（补非新奇校验）；`SpeechController` 选定声音层语言校验改大小写不敏感比较（与 `available(for:)`/`fallbackVoice` 一致）。
- **定向确定性检查（非镜像）**：`round5-checks.swift` 的被测代码为候选 `SpeechController.swift` L1–288 的逐字节提取（`awk '/^@MainActor$/{exit} {print}'`，即实际参与编译的源码；harness 仅提供 `L10n` 垫片与追踪）。闸门追踪 T1–T6 覆盖发现 1 竞态形态与配对计数；声音追踪 V1–V7 覆盖发现 2/4 的分类与质量优先回退。结果 43 PASS + 1 诚实 SKIP（en-GB 系统默认已是最质量级）、0 FAIL（`round5-checks-signed-swift.txt`）。**ad-hoc 签名编译二进制的 `speechVoices()` 枚举看不到神经声音（en-US 28 vs Apple 签名 `swift` 30，缺 gryphon）——轮 4「未签名二进制标识解析静默回退」教训推广到枚举可见性；本轮检查以 Apple 签名 `swift` 运行为准**（ad-hoc 运行输出 `round5-checks-compiled.txt` 仅作对照）。检查不覆盖发现 3/5 的控制器级路径（依赖合成器/在线 TTS/L10n，无法脱离应用编译）与任何运行态行为。
- **宿主声音事实**（只读核验）：191 个声音中非默认质量仅 3 个（gryphon neural Premium：en-US Nora「Voice 4」quality 2、zh-CN ×2）；`com.apple.speech.synthesis.voice.*` 已安装声音中仅 Fred/Junior/Kathy/Ralph 缺 novelty 特征；en-US/en-GB 系统默认均 Compact（Samantha/Daniel quality 1）；Alex 未安装——该命名空间自然声音保留判定无法在本宿主直接验证（未决项）。
- 构建：clean 全量重建（全新 derived data）macOS 与 iOS Simulator Debug 均 `BUILD SUCCEEDED`（Xcode 27.2 / 27B52），日志 `macos-debug-20261218-round5-clean.log`、`ios-sim-debug-20261218-round5-clean.log`。告警集与 fix6 clean 基线逐行对比无新增（仅差一条工具链 appintents 时间戳行）；`SpeechController.swift` 仍为 5 条既有 explicit-self 告警（ElevenLabs 儿童合成任务闭包，未触碰；轮 4 材料「4 条」笔误已更正）。
- 候选哈希见「当前候选」（修复轮 5 绑定值）。
- 本轮未做运行时音频验收与人耳听验（仍仅 `/n/` + `pin` @ Samantha 获用户确认；合成参数与拼读选声层级未动）；实际控制器类单元测试（评审建议）仍未决；未改冻结 `verification.md`（P06 处置待 Tester/owner）、未改 proposal/spec（捆绑录音表述待 Analyst/owner）。不宣称 gate ③；本轮后候选需重新送审。

## 已完成验证

> **2026-12-18 注：** 下列 1–4 项为 2026-12-17 替换前候选的历史验证，其中第 4 项的 44 个 WAV 已随音源替换删除。当前候选（修复轮）的构建验证见「当前候选」一节；历史项不覆盖当前代码。

1. **锁定上游依赖的干净构建通过。** 在 `/private/tmp/readalong-phonics-clean-upstream-20261217-2030` 新建源码副本和 SwiftPM 包目录；解析并检出 `FluidAudio` revision `4f2da071b5c4d2fd948676163fb55a4a78e5de3c`，与仓库 `Package.resolved` 相同。解析命令：`xcodebuild -resolvePackageDependencies -project ReadAlong.xcodeproj -scheme ReadAlong -clonedSourcePackagesDirPath /private/tmp/readalong-phonics-clean-upstream-20261217-2030/SourcePackages`；macOS Debug 构建使用同一 `clonedSourcePackagesDirPath` 和全新 DerivedData，结果 `BUILD SUCCEEDED`。日志为 `/private/tmp/readalong-phonics-clean-resolve.log`、`/private/tmp/readalong-phonics-clean-build.log`。Xcode 从本机 Git 缓存取得上游提交（日志显示 `(cached)`），工作副本和 DerivedData 均是新路径；这验证的是锁定上游源码，不代表强制绕过 Xcode 的共享下载缓存。因为模型权重在 Git 忽略目录，构建副本仅补了空的 `ReadAlong/Models/` 目录满足资源复制阶段；未验证本地模型权重。
2. **隔离运行实例通过构建并打开样例文章和词卡。** Bundle ID 为 `com.example.ReadAlong.PhonicsAudit`，使用短文 `A ship is at the shop. A chip is on the pin. Sit and read.`。浅色和 Night 深色下都能看到原阅读页、`ship` 词卡、整词 IPA、`Speak` 与拼读入口；拼读内容初始收起。浅色/深色画面由本轮 CUA 观察，但没有保存为可随 PR 携带的图像文件。
3. **iOS Simulator Debug 构建通过。** 日志 `/private/tmp/readalong-phonics-fixed-ios-build.log`，结果 `BUILD SUCCEEDED`。iOS 27.2、iPad Pro 11-inch (M5) Simulator 已通过 `simctl` 启动应用；启动页截图 `/private/tmp/readalong-ipad-launch.png`。当前 Xcode Developer 目录没有 `Applications/Simulator.app`，因此只能启动和截图，无法进行触控验收。
4. **静态输入边界已核对（历史）。** 当时目录有 44 个 WAV；`WordPhonicsCatalog` 没有 `read` 或 `school` 词条，`entry` 对不支持词返回 `nil`，词卡入口按 `entry` 是否存在决定展示。这是代码路径核对，不替代 P08 运行态检查；WAV 部分已随音源替换失效。

## P01–P08 状态（2026-12-18 第六轮运行态补测）

| 项目 | 当前结果 | 尚缺证据 |
| --- | --- | --- |
| P01 默认布局 | 在独立 bundle `com.example.ReadAlong.Round6Review` 的 macOS 构建中，验证初始主页、`I see a pin.` 阅读页及 `pin` 词卡。词卡显示原有释义与 Speak，并出现 Phonics 按钮；拼读区收起时只显示入口，展开后显示 `/pɪn/` 和三个音素按钮。截图见 `/private/tmp/readalong-phonics-review-routing/runtime-round6/mac-pin-phonics-p.png`。 | 未做浅/深色对照、窄窗/窄屏、基线逐像素比较；所以不对“整体 UI 未变化”作完整验收结论。iPad 27.2 Simulator 只通过 `simctl` 安装、启动并截取主页 `/private/tmp/readalong-phonics-review-routing/runtime-round6/ipad-home.png`，无法触控。 |
| P02 离线词典失败 | 未验证。 | 仓库没有应用级断网隔离或 URL 注入入口；不改宿主机全局网络。需冷缓存离线启动、记录词典错误后确认拼读仍可用。 |
| P03 完整播放 | 本轮 macOS US `pin` 展开拼读后观察到 `Playing` 与 `/p/` 高亮；下一次刷新前点击 `/ɪ/` 后观察到该段高亮。Owner 随后通过聊天确认已听审当前版本发音、认为无问题（详见本节后“当前 macOS 补测与听审记录”）。 | Owner 未列出试听词、音素、口音或完整播放覆盖范围；本轮没有音频录制。整词收尾、段间停顿、UK 仍未单独核验。 |
| P04 单音重听 | 序列播放中点击 `/ɪ/` 可使该音素成为当前高亮。 | 这只证明交互状态，不证明孤立音素实际播放或重听；Owner 的整体听感确认没有逐项映射到每个音素。 |
| P05 停止与切换 | 本轮见过播放态、音素切换态及后续 idle/no-highlight 截图。由于操作时序无法证明该次点击直接停止播放，**不计作 stop 通过**。证据边界见 [runtime notes](../../../.audit/add-word-phonics/macos-runtime-20261218/results.md)。 | P05 的停止/取消仍未验证；关 popover、切词、切口音、Speak 抢占、拖动文章进度及阅读恢复位置也未验。 |
| P06 音频失败 | 已过时：旧 WAV 已随 2026-12-18 音源替换删除，不再有可损坏录音。 | 冻结的 `verification.md` 仍按损坏 WAV 描述。未由 Coder 擅自改冻结用例；需 Tester/owner 确认替换为系统语音缺失、合成中断等场景并重过测试人审②。 |
| P07 规则表 | 本轮打开 `pin` 的规则表，看到短 i 规则和 `sit`、`pin` 例词；All Rules 显示 sh、ch 和短 i 规则及 `school` 中 ch 发 `/k/` 的例外；Back 返回 `pin` 卡。新证据在 [`pin-rules.png`](../../../.audit/add-word-phonics/macos-runtime-20261218/pin-rules.png)、[`all-rules.png`](../../../.audit/add-word-phonics/macos-runtime-20261218/all-rules.png)、[`rule-return-to-card.png`](../../../.audit/add-word-phonics/macos-runtime-20261218/rule-return-to-card.png)。 | 例词发音、UK/深浅主题和窄窗布局未验。 |
| P08 不支持拆音 | 本轮在 `I read a book.` 中打开 `read` 词卡，显示 `/riːd/`、释义与 Speak，没有 Phonics 入口；见 [`p08-read-card.png`](../../../.audit/add-word-phonics/macos-runtime-20261218/p08-read-card.png)。此前 `school` 证据仍见 `mac-school-unsupported.png`。 | 未注入“仅一个口音有资源”的词条验证口音分支；未对 UK 重复检查。 |

**运行环境与证据边界：** 当前 Developer 目录为 `/Applications/Xcode.app/Contents/Developer`，主机不存在 `Simulator.app`。iOS 27.2 的 iPad Simulator 已按 Owner 指示暂不继续验收。macOS 使用独立 bundle ID 的构建副本，Orca 后台交互可访问词卡和规则表。UI 截图证明可见状态，不单独证明声音；Owner 的听感确认另行注明。项目没有 UI test target。

## 当前 macOS 补测与听审记录（2026-12-18）

实际运行证据、交互步骤、限制和截图哈希见 [macOS runtime results](../../../.audit/add-word-phonics/macos-runtime-20261218/results.md)。当前候选 7 个评审绑定哈希均与 agy round-6 PASS 一致；无业务源文件改动。本轮确认 `pin` 规则展开/返回、音素高亮状态和 `read` 无拼读入口；stop/cancel 不计通过。P02、P06 仍未验证；P03/P04 的逐音素发声与口音覆盖未由可复核录音证明。

**Owner 听审反馈：** 2026-12-18 15:36 +07:00，Owner 在当前聊天回复“审核了，没问题”，位于其询问当前版本发音试听位置之后。记录为当前 macOS 候选发音的正面听感确认；聊天反馈未逐项列出词、音素或口音，故不外推为 44 个历史 WAV 的逐项听审，也不代替整体验收人审③。

## 44 段录音独立听审

> **2026-12-18 更新：** 该听审对应的 44 个 eSpeak WAV 已随音源替换从工程删除，本表仅作历史记录保留；下表中的复核命令因文件不存在而无法执行。新音源为运行时系统语音合成。Owner 已确认当前候选发音听感无问题，但未列出逐项词/音素/口音范围，因此音素级覆盖清单和全部验证仍待补齐。

逐文件核对表：[audio-listening-audit.tsv](audio-listening-audit.tsv)。表格列出 44 个 WAV 的预期 IPA、用途、口音、时长、SHA256 和现有来源说明。本轮逐项重算当前文件 SHA256，44 项全部匹配。每项结果仍为 `pending`，听审人未分配。不得把合成器的技术生成或频谱检查当成教育听审签收。

复核命令：

```sh
python3 - <<'PY'
import csv, hashlib, pathlib
root = pathlib.Path('.')
rows = csv.DictReader((root / 'openspec/changes/add-word-phonics/audio-listening-audit.tsv').open(), delimiter='\t')
errors = [row['file'] for row in rows if hashlib.sha256((root / row['file']).read_bytes()).hexdigest() != row['sha256']]
print(f"audio rows checked; mismatches={len(errors)}")
print('\n'.join(errors))
PY
```

## 自动化自查结果

> **2026-12-18 更新：** 本节 WAV 容器、资源引用与 `SOURCES.md` 相关检查对应已删除的 eSpeak 资产，仅作历史记录；链接的 `SOURCES.md` 已不存在。词条数量与 `shop`/`chair` 展示 IPA 对照仍适用于当前目录（展示口径未变，合成 IPA 另见修复轮记录）。

我另外核对了目录、资源引用和 WAV 容器。这些机器检查不能代替听审：

- Swift 目录包含 10 个词条；资源目录有 44 个 WAV，恰好覆盖两种口音的 10 个整词和 12 类拆音，没有缺失或多余文件。
- 听审表列出的 44 个文件名唯一，表内 SHA256 与工作树文件全部匹配。
- 44 个文件均为单声道、16-bit PCM、22,050 Hz；时长为 0.174 至 0.573 秒。没有空文件、全静音文件或达到 32760 的峰值样本。削波检查不判断音质。
- 规则例词均有对应词条和本地整词资源。`shop` 与 `chair` 的英美 IPA 与 [Cambridge 的 shop 发音](https://dictionary.cambridge.org/pronunciation/english/shop) 和 [chair 发音](https://dictionary.cambridge.org/pronunciation/english/chair)一致。
- [SOURCES.md](../../../ReadAlong/PhonicsAudio/SOURCES.md) 引用的 eSpeak 维护者回复支持合成 WAV 可自由使用的说明；该说明不覆盖 eSpeak 程序本身的分发许可。

机器检查不能确认录音是否正确表达目标音素、片段边界是否适合高亮、声音是否自然，也不能代替素材来源与许可的人审。对应听审栏保持 `pending`。

用户试用反馈（2026-12-18）：先前指出点击 `pin` 的 `/n/` 听感不对、整体拼读音频不舒服；最新补充指出点击 `/p/` 没有可闻发音。当前代码使用 `AVSpeechSynthesisIPANotationAttribute` 合成孤立的 `/p/`，其为无声塞音，孤立播放本就可能接近静音；UI 的 `Playing`/高亮状态不能作为有声证据。音频验收暂停，需替换为经授权、适合英语教学的可闻音源并逐项听审。此前 `/n/` 和 `pin` 原型试听正常的记录不代表当前应用版本或其他音素通过。

## 权威音源调查（2026-12-18）

- **优先候选：IPA 官方交互音标表录音。** IPA 官方交互图表提供音标录音；音频由多位语音学家贡献，包含 `/p/`。公开下载路径格式可在独立只读镜像仓库中交叉核对：`https://www.internationalphoneticassociation.org/IPAcharts/common_files/sounds/{JE|JH|PL|JW}/{fileKey}.mp3`，`/p/` 的文件键是 `0070.mp3`。IPA 官方版权条款允许研究和教育用途免费使用，但明确禁止未经书面许可把副本镜像到其他服务器；在 app 内捆绑仍属于复制/再发布，不能仅凭开源、非商用就认定获准。[IPA 录音版权条款](https://www.internationalphoneticassociation.org/content/ipa-recordings-copyright)、[IPA 录音贡献者说明](https://www.internationalphoneticassociation.org/IPAcharts/common_files/IPA_charts_about.html)。因此它适合作权威试听参考，捆绑前仍需取得明确许可。
- **完整可授权候选：Phonicademy 44 Sounds。** 官方页面列出 44 个美式英语音素、49 个声音条目，并声明是用于拼读教学的 pure sounds；其自有许可允许免费把素材嵌入个人或商业 app、修改音频，要求在 Credits/设置等位置署名 `Phonics sounds: Phonicademy (phonicademy.com)`，且禁止将素材作为独立音频包再分发。[44 音素页面](https://phonicademy.com/phonemes)、[下载包说明](https://phonicademy.com/printables/phonics-audio-pack)、[音频授权](https://phonicademy.com/audio-license)。本轮从公开音素页的音频地址下载了 49 个 MP3，保留在本机审核目录，未加入 app，也不纳入本次推送；没有提交邮箱表单。清单有 48 个不同 IPA 标注：44 个基础英语音素覆盖，另有 c/k 的第二条 `/k/`、`/ks/`、`/kw/`、`/ŋk/` 及 `/jʊr/` 组合条目。它不是 IPA 或大学/公共教育机构的权威录音；实际 `/p/` 清晰度、音质一致性、各音标对应与英美口音标注仍须逐项人审。
- **大学教学参考：** 汉堡大学 Explorations in English Language Learning 页面给出英语音素列表、例词和直接 MP3 链接；元音有美式与爱尔兰发音对照，适合作比对发音和音标的参考。但该站页脚保留所有权利，没有找到允许把 MP3 放入 app 的许可，因此不直接捆绑。[英语音系与音标表](https://englishexplorations.check.uni-hamburg.de/basic-concepts-of-english-phonetics-and-pronunciation)。
- **可开放复用的技术候选：** [Schwa 开源项目](https://github.com/Nico-Sanchez/schwa)以 Wikimedia Commons 录音组成英语 44 音素学习表，逐文件记录来源和许可，音频许可主要为 CC BY-SA 3.0；但仓库说明双元音没有录音，靠设备语音读出，所以不能单独满足“每个音标都有录音样本”。
- British Council 的 [Sounds Right](https://learnenglish.britishcouncil.org/apps/learnenglish-sounds-right) 是英语音素录音的权威教学参考，介绍其可听取英语各音素及例词，并明确说明塞音录音会加 schwa 以便听清；但公开页面只提供应用入口，未找到可将录音再分发进本应用的许可。[British Council 使用条款](https://www.britishcouncil.org/terms) 限制内容用于个人非商业用途，并禁止未经许可在其他产品复制或单独使用音频，因此不能直接抓取后捆绑发布。
- IPA 官方图表提供音标体系权威性，不代表其附属录音获准放入产品；IPA Handbook 的录音要求另行许可，故不可把“官方”误当成“可下载复用”。
- Wikimedia Commons 的 [Voiceless bilabial plosive.ogg](https://commons.wikimedia.org/wiki/File:Voiceless_bilabial_plosive.ogg) 确实是可下载的 `[p]` 语音样本，许可为 CC BY-SA 3.0/GFDL，必须署名并遵守相同方式共享。它是一般语音学的孤立 `[p]` 样本，不是按美式/英式英语教学制作的英语音素录音；单独一个文件也不能覆盖本项目全部音素。逐文件核验许可和教学适用性后才能使用。
- [Open International Phonics Library](https://openphonics.org/en/terms/library-terms) 的录音采用 CC BY-NC 4.0，条款明确禁止商业使用，除非另行取得商业许可。
- [Phonicademy 44 Sounds Audio Pack](https://phonicademy.com/audio-license) 许可允许商业产品内嵌与修改，要求署名且禁止单独分发；但这是独立教育网站自行录制并自行授权的 phonics 声音，不是权威机构来源，页面也声明“不保证准确性”。因此目前不将其标记为权威音源或直接接入。

结论：已经下载完整的 49 个候选录音；清单覆盖该来源标示的美式英语 44 音素并含额外拼写/组合样本。文件位于本地审核目录，逐项来源、IPA、例词、文件大小与 SHA-256 见 `audio-candidate/phonicademy/manifest.tsv`，每个 MP3 经 `afinfo` 成功解码（49/49），哈希复核无不匹配。素材尚未逐项人耳听审，也未验证录音适配本项目的英式口音；该目录为本地审核副本，未加入 Xcode target，不应作为独立素材包提交或发布。IPA 与汉堡大学来源可作权威校音参考，但其录音不能直接捆绑；Schwa/Commons 的开放音源不覆盖所有双元音录音。当前 `/p/` 音频验收仍失败。下一步应逐音素听审（特别检查 `/p/` 可闻性），核对展示音标、口音和例词，再决定是否按许可集成。孤立 `/p/` 的闭塞段无声，教学录音有时会加短元音或例词；不可把带 schwa 的音频仍声称为纯 `/p/`。

Swift 原生语音 IPA 探索样本：[/n/](</private/tmp/readalong-apple-ipa-n.wav>)、[`pin`](</private/tmp/readalong-apple-ipa-pin.wav>)。这两个文件由 `AVSpeechSynthesizer` 和 IPA 发音属性生成，仅用于听感比较，当时尚未接入应用。

**2026-12-18 更新：** 用户试听后确认该原型的 `/n/` 与 `pin` 听感正常；此实现路径已接入应用（见上文「拼读音源替换为系统语音」）。除这两个样本外，其余音标注解发音未获人审签收。

听审人逐项记录：

1. 发音与目标 IPA、字母组合是否相符，声学边界是否支持当前高亮顺序。
2. 单独辅音是否清楚且没有突兀附加元音；元音和 R 控音节是否自然。
3. 美英差异是否准确，特别是 `shop` 的元音以及 `church` 的 rhotic / non-rhotic 对照。
4. 核对每项素材来源、eSpeak 命令/音素输入、版本和许可依据；现有 [SOURCES.md](../../../ReadAlong/PhonicsAudio/SOURCES.md) 仅记录 eSpeak 1.48、内置 `en-us`/`en-gb` 声线及许可说明，尚缺逐项生成输入与听审记录。
5. 每行填写听审人、结果和问题；失败项修正素材后重算哈希并重听，不能沿用旧表结果。

## 人审③ owner 核对清单

- [ ] 审阅 `proposal.md`、`design.md`、`specs/word-phonics/spec.md`、冻结的 `verification.md` 及当前完整代码差异，确认范围、兼容性和 UI 不变要求。
- [ ] 查看音源评审 `REQUEST_CHANGES` 与修复轮记录（[review.md](review.md)），确认修复轮后的候选已重新送审；此前第二轮 `PASS` 绑定替换前哈希，仅作历史。
- [ ] 检查 P01–P08 每项的实际结果、截图/录音/日志；所有无法运行的场景均标为未验证并有明确原因。P06 处置（冻结 verification.md 的修订）待 Tester/owner 决定。
- [ ] 审阅 44 行听审表，确认每个文件有来源、许可、听审结论、听审人和必要复听记录；检查所有哈希对应当前 WAV。（2026-12-18 起该表对应的 WAV 已删除，本项改为决定历史听审表的关闭/替换方式，并审阅新音源下的发音人审计划。）
- [ ] 确认 macOS 与 iOS 构建日志、FluidAudio 锁定 revision 和当前候选一致。
- [ ] 记录 owner 姓名、日期、最终候选哈希、`PASS / REQUEST_CHANGES`、条件及意见。

| 人审③记录 | Owner 填写 |
| --- | --- |
| 姓名与日期 | 待填写 |
| 候选版本 / 哈希 | 待最终验证完成后填写 |
| 结论 | 待审 |
| 条件与意见 | 待填写 |

阶段决策记录见 [decisions.tsv](../../../.audit/add-word-phonics.tsv)。此材料包尚未获得人审③结论，所有 P 项和听审未关闭前保持 change 活动状态。Owner 于 2026-12-18 明确要求推送当前 feature 分支；按该最新指令推送候选，不视为人审③通过，也不授权开 PR。PR 仍需等待人审③和剩余门槛关闭。
