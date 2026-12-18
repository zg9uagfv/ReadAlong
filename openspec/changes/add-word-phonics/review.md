# 审查记录

## Round 1

- Reviewer: agy / `gemini-4-neon-high`，只读工作树 `/Users/donhao/orca/workspaces/ReadAlong/word-phonics-review`
- Candidate: `feat/add-word-phonics-coder`，基线 `3419137a28f4d572107a70b3cd7a24da4b770140`
- Verdict: `REQUEST_CHANGES`
- Findings: `WordDetailView` 未观察播放器状态；`ch` 规则遗漏 `school /k/`；拼读按钮无障碍名称未本地化；拼读打断单词点读后遗留暂停状态；seek、切词和弹框关闭的播放器取消存在竞态；重新打开规则页未回到本词规则。
- Evidence: `/private/tmp/readalong-phonics-review-routing/agy-review-complete.txt`

## Round 2

- Reviewer: agy / `gemini-4-neon-high`，同一只读工作树
- Verdict: `PASS`
- Re-review: 六项发现均已修复，未发现新的阻断性代码缺陷。审查针对文件与调用路径；agy headless 环境未允许运行命令，未由审查者执行构建。
- Candidate file SHA256:
  - `ReadAlong/ContentView.swift`: `53438ba7ba793fa8a23c99fcc6f111fba13c12ab930d8b0680662b6926146cbf`
  - `ReadAlong/WordDetailView.swift`: `098be580409c1d6b1dc300b43d479642c8b3696d26d1c4b7c1e255b19fc8bbe6`
  - `ReadAlong/WordPhonics.swift`: `4d06887c547bb52bdb636f7b31b2c65fc462515556aed17bdc95ce3e2f820ccb`
  - `ReadAlong.xcodeproj/project.pbxproj`: `948b27cc6ec9719872efc29af71d70986f51ff54957ab38f06721b65436b3f5e`
- Evidence: `/private/tmp/readalong-phonics-review-routing/agy-review-rerun.txt`; coder and reviewer worktree hashes matched.

## Verification follow-up (2026-12-17)

- Fresh SwiftPM checkout directory resolved the locked upstream `FluidAudio` revision `4f2da071b5c4d2fd948676163fb55a4a78e5de3c`; macOS Debug build passed. Xcode reused its shared Git object cache. Logs: `/private/tmp/readalong-phonics-clean-resolve.log`, `/private/tmp/readalong-phonics-clean-build.log`.
- macOS and iOS Simulator Debug builds also passed in the earlier isolated local-dependency snapshot: `/private/tmp/readalong-phonics-verified-artifact.log`, `/private/tmp/readalong-phonics-fixed-ios-build.log`.
- P01 was visually inspected on macOS in light and Night themes using an isolated bundle ID. Its default card remained collapsed with the original Speak and new phonics controls. P01 is partial because the screenshot could not be exported from the CUA surface; narrow-width wrap and VoiceOver were not checked.
- P02–P08 runtime coverage, the 44-clip human listening audit, and final human review gate ③ remain open. Device and UI-automation constraints plus per-scenario status are in [owner-review-materials.md](owner-review-materials.md); the file-level audio checklist is [audio-listening-audit.tsv](audio-listening-audit.tsv).
- No PR opened and no push performed. Keep this change active until required verification and gate ③ are complete.

## Independent asset and code-path self-review (2026-12-17)

- Read the catalog, playback lifecycle, rules view, requirements, and acceptance scenarios. The 10 catalog entries resolve to the expected 44 US/UK WAV names. The three rule example pairs resolve to catalog entries. No missing or unreferenced WAV assets were found.
- Rechecked each listening-table SHA256 against the current WAV. All 44 matched. All WAVs are mono, 16-bit PCM at 22,050 Hz, 0.174 to 0.573 seconds long, nonempty, and have no sample at or above the 32760 peak-clipping threshold. These checks do not assess pronunciation or teaching quality.
- Compared `shop` and `chair` IPA with Cambridge's US and UK pronunciation listings. The catalog matches those listings. The eSpeak maintainer's cited reply supports use of generated WAV output; distributing the eSpeak program has separate GPL terms.
- This static and asset review confirmed no new source-code defect. Audio correctness, segment boundaries, accent quality, P02–P08 runtime behavior, and owner gate ③ remain unverified or pending.
- No source code changed during this review. This review does not replace an independent external review or owner review ③.

## User audio quality report (2026-12-18)

- User reports that the `/n/` segment when tapping `pin` sounds wrong and that the overall phonics audio is uncomfortable. Accent and device were not recorded. Pause audio sign-off; do not infer that each file was separately rejected.
- `WordPhonicsPlayer` directly loads the bundled WAVs with `AVAudioPlayer`. `SOURCES.md` identifies the assets as eSpeak 1.48 synthesized output. The isolated `/n/` clips are 0.174 seconds. This points to source audio quality rather than an audio playback transform.
- Created temporary Swift `AVSpeechSynthesizer` IPA samples for `/n/` and `pin` to compare as an alternate source. They are not shipped or approved. Accent and pronunciation still need listening review.
- Audio sign-off remains pending. No application source or bundled audio changed.

## Phonics audio source replaced with system speech (2026-12-18)

- User re-listened to the temporary Swift `AVSpeechSynthesizer` IPA samples and confirmed the `/n/` and `pin` prototype sounds normal. This implements that path in the app; it does not amount to human sign-off for every IPA annotation.
- `WordPhonicsPlayer` now owns an `AVSpeechSynthesizer` and speaks each segment and the whole word with `AVSpeechSynthesisIPANotationAttribute`. Voice comes from `EnglishVoiceOption.preferred(for:)` with `AVSpeechSynthesisVoice(language:)` fallback; rate is `0.8 * AVSpeechUtteranceDefaultSpeechRate` (the user-approved value). Highlight is set only in `didStart`; `didFinish` advances; stale `didStart/didFinish/didCancel` callbacks are ignored by utterance identity. Missing accent voice keeps an error state and never falls back to letter-name spelling or another accent.
- Removed `ReadAlong/PhonicsAudio/` (44 eSpeak WAVs plus `SOURCES.md`), the PhonicsAudio Xcode resource reference, and the clip-name plumbing in the catalog/player. Word-card UI, accent selection, sequence order, single-segment replay, whole-word finish, highlighting, stop/switch, and failure messaging are unchanged.
- Verification: macOS and iOS Simulator Debug builds both `BUILD SUCCEEDED` (empty `ReadAlong/Models/` directory supplied, same as prior builds; model weights not verified). No runtime audio, per-accent voice availability, or listening review was performed in this change.
- Open for Tester/owner: the frozen `verification.md` P06 WAV-corruption scenario is obsolete now that the recordings are gone; a plan revision (e.g. missing-voice / synthesis-interruption failure) is needed and was not made here. The 44-row listening audit table and its hash-check command refer to deleted files and are kept as history.
- This review note does not replace an independent external review or owner review ③; the prior agy `PASS` was bound to the pre-replacement hashes and no longer covers the current code.

## Audio-source candidate review (2026-12-18, agy `gemini-4-neon-high`)

- Reviewer: agy / `gemini-4-neon-high`，只读评审工作树 `/Users/donhao/orca/workspaces/ReadAlong/word-phonics-audio-review`。
- Candidate: `feat/add-word-phonics-coder`，基线 `3419137a28f4d572107a70b3cd7a24da4b770140` 至替换后工作树。
- Verdict: `REQUEST_CHANGES`。六项可执行发现：
  1. High — US `/er/` 在 `chair` 上合成失效：Voice 4 纯静音（0.011s）、Samantha 坍缩为 `/ɝ/`；展示 IPA 被直接用作 Apple 音素输入。
  2. High — 选声回退违反「不跨口音回退」：`AVSpeechSynthesisVoice(language:)` 前缀解析（`en-ZZ` → en-US Samantha），未校验 `.language`。
  3. High — `didStart` 前取消/切换竞态：`stopSpeaking(.immediate)` 返回 false 不取消已排队 utterance，过期 utterance 仍完整发声。
  4. Medium — 候选未复现用户已批准原型的选声：`preferred(for:)` 选中 Voice 4（gryphon neural 48kHz）而非原型 Samantha（Vocalizer 22.05kHz）；且未排除新奇/Eloquence 声音（Eddy 把 `/ʃ/` 拉至 3.686s）；拼读忽略 `selectedVoiceIdentifier`。
  5. Medium — 词卡卸载无 `.onDisappear` 停止拼读（编辑/导入/粘贴/最近文章切换）；在线 TTS 合成在途与 `didStart` 前系统朗读的 `togglePause()` 无匹配分支，合成结束会覆盖拼读播放。
  6. Medium — 验收材料完整性：`owner-review-materials.md` 记录的 `WordPhonics.swift` SHA256 与实际不符；已删除的 44 个 WAV 与替换前 `PASS` 行未标记为历史。
- 同轮检查无缺陷项：pbxproj lint、无残留 PhonicsAudio 引用、部署目标满足 API；`didStart` 后取消与 macOS 双合成器暂停/恢复干净。
- 同轮列明未证明范围：人耳听验仅 `/n/` + `pin`（Samantha）；iOS/iPadOS 运行时音频与双合成器行为；P01–P05、P07–P08 运行时验收；P06（WAV 损坏）已过期待 Tester/owner 修订；proposal/spec 仍引用捆绑录音待 Analyst/owner 处置。
- Evidence: `/private/tmp/readalong-phonics-review-routing/agy-audio-source-review.txt`

## Audio-source findings fix round (2026-12-18)

- 修复六项发现，最小根因改动，未改词卡 UI、未提交、未推送：
  1. 展示 IPA 与合成 IPA 分离（`PhonicsSegment.synthesisIPA`、`PhonicsEntry.wholeWordSynthesisIPA`、词条级 `synthesisIPAUS` 覆盖）。仅 `chair` 需要 US 覆盖：整词 `/tʃɛɹ/`、段 `air` `/ɛɹ/`；目录扫描确认 `chair` 是唯一 `/er/` 词条。UK `/eə/` 未被发现标记，未改动。
  2. 选声改为分层严格校验：选定声音（语言完全一致）→ 该语言系统默认声音（完全一致，本机即原型 Samantha）→ `EnglishVoiceOption.available(for:)` 非新奇排序首选 → 无则错误提示；任何层不满足即失败，不跨口音回退。新增 `EnglishVoiceOption.isNoveltyVoice`。词卡经 `WordDetailView` 把阅读设置的 `selectedVoiceIdentifier` 传入拼读播放（发现 4 的产品约定对齐）。
  3. 过期 utterance 竞态：探针（Samantha、Voice 4，场景 A–D）证实 `didStart` 前 stop 返回 false、`didStart` 内 stop 返回 true 但冲刷整个队列、重新入队的替换 utterance 完整播放。`handleDidStart` 据此停止过期 utterance 并重新入队当前请求；过期回调按身份忽略。
  4. 同 2：系统默认层与已批准原型一致（本机 en-US → Samantha）；新奇/Eloquence 声音被排除在回退层之外；`selectedVoiceIdentifier` 已接通。
  5. `WordDetailView` 增加 `.onDisappear { phonicsPlayer.stop() }`；ContentView 在最近文章、编辑、粘贴、导入（音频与文本分支）清除 `selectedWord`（经既有 `onChange(of: selectedWord?.id)` 与 onDisappear 双重停止拼读），音频源切换增加 `phonicsPlayer.stop()`。SpeechController：在线 TTS 合成在途的 `togglePause()` 切换暂停/恢复，合成完成后按 `isPaused` 决定是否播放，暂停期间合成失败不回退系统语音；`didStart` 前系统朗读记为暂停保持（`isQueuedSpeechPauseHeld`），其 `didStart` 到达时停止，恢复时从保持位置重启（`heldUtteranceFlushed` 处理冲刷窗口竞态与队列内自然恢复两种时序）。
  6. 本节与 `owner-review-materials.md` 同步更新：重算全部候选哈希并绑定当前代码，构建日志附路径，已删除 WAV 与替换前 `PASS` 行标记为历史。
- 探针证据（`/private/var/folders/rx/8m126mm105v7bq5sf5fl8ms40000gn/T/opencode/`）：`tts-race-probe.swift` 场景 A–D、`tts-pause-hold-probe.swift` 场景 E–G、`tts-voice-evidence.swift`（en-ZZ 前缀解析、系统默认声音、新旧排序对照）。E–G 在 Samantha 与 Voice 4 上均通过：保持→didStart 停止→恢复重入队完整播放；didStart 前恢复不重复入队；冲刷窗口内恢复不结束会话。
- 构建：macOS 与 iOS Simulator Debug 均 `BUILD SUCCEEDED`（Xcode 27.2 / 27B52），日志 `/private/var/folders/rx/8m126mm105v7bq5sf5fl8ms40000gn/T/opencode/build-logs/macos-debug-20261218.log`、`ios-sim-debug-20261218.log`。
- 本轮未做运行时音频验收、未做人耳听验（仍仅 `/n/` + `pin` @ Samantha 获用户确认）、未改冻结的 `verification.md`（P06 处置待 Tester/owner）、未改 proposal/spec（捆绑录音表述待 Analyst/owner）。不宣称 gate ③。
- 本记录不替代独立外部评审或 owner 评审 ③；本修复轮后的候选需重新送审。

## Audio-source findings fix round 2 (2026-12-18)

独立评审复核第一轮修复，在第一轮新增的重新入队路径上发现两处具体缺陷（均限 `SpeechController.swift`），本轮修复并保留第一轮全部改动：

1. **重新入队丢失请求参数。** `normalAccent`/`normalSpeed` 初始化为美式/0.45 且 `startNormalSpeech` 从不更新；过期 utterance 冲刷队列后 `reEnqueueCurrentRequest()` 以这两个初值重入队，UK 或非默认语速的文章朗读会变成美式/0.45。修复：`startNormalSpeech` 在入队源头记录 `normalAccent = accent`、`normalSpeed = speed`（与既有的 `normalText`/`normalBaseWordIndex` 同源），重入队经 `makeUtterance` 以同一口音重新解析声音并重应用代词 IPA 注解，`preUtteranceDelay` 亦在源头保持。
2. **直接单词点读不可重新入队。** `speakWord` 的系统语音请求只设 `currentUtterance`，无 `isNormalSequenceActive`/`isChildSequenceActive`；更早 utterance 的过期 `didStart` 冲刷该请求后 `reEnqueueCurrentRequest()` 无分支匹配，所点单词永不发声。修复：新增 `DirectWordRequest`（text + accent）描述符；单词入队抽取为不触碰会话状态的私有 `enqueueDirectWord(_:accent:)`（避免递归调用会清空状态的公开 API、避免重复 delegate 效应）；`reEnqueueCurrentRequest()` 增加 direct-word 分支；描述符在 `speak`/`speakWord`/`seek`/`stop` 的会话重置块与 `finish()` 会话结束分支清除（不在 `currentUtterance` 置 nil 处清除，以保持暂停保持窗口内描述符可用）。
3. **同路径交互修补（实现中发现，属缺陷 2 同一重新入队路径）。** 暂停保持期间过期 utterance 的 `didStart` stop 会冲刷队列，被保持的请求随之出队，但原代码未标记，恢复时误判「仍在队列中」而什么都不做。修复：`handleDidStart` 在 `isQueuedSpeechPauseHeld` 下停止过期 utterance 时置 `heldUtteranceFlushed = true`，恢复时从保持位置重新入队。

- 探针证据：`tts-reenqueue-probe.swift`（`/private/var/folders/rx/8m126mm105v7bq5sf5fl8ms40000gn/T/opencode/`），状态机逐行镜像修复后的 `SpeechController`，在 Samantha 与 Voice 4 上运行场景 H/I/J，结果一致：
  - H（缺陷 2）：直接单词请求被过期 `didStart` 冲刷后按 `directWordRequest` 原参数重入队，单词完整播放一次，会话只结束一次，被冲刷请求的 `didCancel` 被身份守卫忽略、不产生重复 delegate 效应。
  - I（缺陷 1）：UK/0.6/基准词位 2 的文章请求被冲刷后，重入队 utterance 保持 `lang=en-GB rate=0.6 base=2`（修复前为 en-US/0.45 初值）；en-GB 请求在选定声音语言不符时正确回退 Daniel。
  - J（交互修补）：单词请求暂停保持 → 过期 `didStart` 冲刷 → 恢复按 `heldUtteranceFlushed` 重入队，单词播放一次、会话结束一次。
  - 附带事实：入队未发声时 `synthesizer.isSpeaking == false`（两种声音均测得），确认暂停保持分支在真实 `togglePause` 中可达。
- **探针不能覆盖的缺口（明示）：** 场景 I 中，被 stop 冲刷的 en-GB utterance 在两种声音上仍会开始发声（原请求与重入队请求先后各播一次，单次重复播放）。该行为为第一轮既有（控制流相同，本轮仅修正重入队参数），属 `AVSpeechSynthesizer` 异步队列固有竞态：`didStart` 内 `stopSpeaking` 不保证冲刷所有已入队 utterance。本层未消除该竞态（需宽限重入队或播放去重等重设计），留待评审处置与运行态验收。探针镜像状态机而非编译后的 `SpeechController` 类（后者依赖 L10n/在线 TTS 服务），不覆盖 iOS/iPadOS 运行态、人耳听感与实际 UI 交互。**（2026-12-18 修复轮 3 更正：「固有竞态」归因不成立——重复发声由应用侧从过期 `didStart` 无条件重入队造成，已按下轮记录重新设计并消除；本段保留为历史记录。）**
- 构建：macOS 与 iOS Simulator Debug 均 `BUILD SUCCEEDED`（Xcode 27.2 / 27B52），日志 `/private/var/folders/rx/8m126mm105v7bq5sf5fl8ms40000gn/T/opencode/build-logs/macos-debug-20261218-fix2.log`、`ios-sim-debug-20261218-fix2.log`。
- 候选哈希（本轮后重算，绑定上述构建）：仅 `SpeechController.swift` 变化，`9291df93bf29efe8371d62903d043f22dea8c09e2e2b7d2ac96b67a388cebcc7`；其余五个候选文件与第一轮一致（见 `owner-review-materials.md`）。
- 本轮未做运行时音频验收、未做人耳听验、未改冻结 `verification.md` 与 proposal/spec、未提交未推送。不宣称 gate ③；本轮后候选需重新送审。

## Audio-source findings fix round 3 (2026-12-18)

独立复核指出轮 2 遗留缺口（场景 I 单次重复播放）未消除，且「固有竞态」归因需要验证；同时发现新奇声音仍可经 `selectedVoiceIdentifier` 选定层进入教学播放。本轮修复两项，保留前两轮全部改动，未提交未推送：

1. **重复发声根因更正与重新设计（`SpeechController.swift` + `WordPhonics.swift`）。** 轮 2 把场景 I 的重复播放归因于「`AVSpeechSynthesizer` 异步队列固有竞态」。轮 3 机制探针（`tts-mechanism-probe.swift`，R1–R8）与状态机探针证明该归因不成立：`didStart` 内 `stopSpeaking(.immediate)` 返回 true 并冲刷合成器尚未提交到内部流水线的队列项（R1/R7），但**已提交的当前请求会存活冲刷并自行开始发声**（状态机场景 K 实测：闸门 stop=true 后当前 en-GB 请求仍 didStart）。重复发声的真实成因是旧设计从过期 `didStart` **无条件**重新入队——存活请求与重入队副本先后各播一次。新设计：
   - 新增 `currentUtteranceStarted`：`currentUtterance` 每次赋值（入队/会话重置/结束）置 false，其 `didStart` 到达置 true。
   - `handleDidStart` 过期分支只做幂等兜底停止，**不再重入队**；暂停保持中的当前请求 `didStart` 到达时置 started 并停止（会话保留）。
   - `SpeechController.finish()` 仅当「wasCurrent 且 didStart 从未到达」（终态回调到达而从未发声 ⇒ 被冲刷）时经 `reEnqueueCurrentRequest()` 重入队；重入队副本是队列中唯一请求，会自行开始，过期来源已处理完毕，不构成循环。暂停保持分支同条件置 `heldUtteranceFlushed`（恢复时从保持位置重入队）。
   - `WordPhonicsPlayer` 同一原则：`handleDidFinish`/`handleDidCancel` 对「didStart 从未到达」的当前段重建重入队同一 phase；已 started 的段照常推进或按失败处理，不重建。过期分支不再重建重入队（轮 2 前的无条件重建是同类缺陷）。
   - 同步闸门（`SpeechUtteranceStaleGate`）保留但职责收窄：回调线程同步停止过期/保持中的 utterance，阻止合成器提交后续排队段（场景 O 证明该机制）；它不再承担重入队决策。
   - 判定不变量与合成器提交时序无关：当前请求恰好一次 didStart——存活冲刷则自行开始（不重入队），被冲刷则终态回调确认「从未 didStart」后重入队一次。
2. **新奇声音排除扩展到选定层（两个播放入口）。** `SpeechController.makeUtterance` 与 `WordPhonicsPlayer.voice(for:selectedVoiceIdentifier:)` 的「用户选定声音」层均增加 `!EnglishVoiceOption.isNoveltyVoice(selected)` 校验：产品设置指向新奇/Eloquence 声音时不再被接受，落入既有安全回退链（该语言系统默认 → 非新奇排序首选 → 错误），不跨口音回退不变。

- 探针证据（`/private/var/folders/rx/8m126mm105v7bq5sf5fl8ms40000gn/T/opencode/`）：
  - `tts-mechanism-probe.swift`（R1–R8）：确立合成器语义——didStart 前 stop 返回 false 且不摘除队列（R4）；didStart 内 stop 返回 true 并冲刷未提交项（R1/R7）；已提交项存活（K 形态）；冲刷后合成器可复用（R6）；stop 之后入队的项正常开始（重入队副本依赖此语义）。R8 原始设计有缺陷（`asyncAfter` deadline 在调度时求值，第二项实际在 stop 之后才入队），不作为反例引用。
  - `tts-sync-gate-probe.swift`（第二版，状态机逐行镜像修复后控制器，含 `currentUtteranceStarted` 与 finish 冲刷确认）：场景 K/L/M/N1/N2/O × sync/deferred × Samantha/Voice 4 共 24 次运行全部 PASS。K 与 L 分别覆盖两种冲刷形态：K（当前已提交存活 → 恰好一次 didStart、无重入队、会话结束一次）与 L（当前被冲刷 → didCancel 无 didStart → finish 冲刷确认重入队 → 恰好一次 didStart）。M 证实用户已 stop 时无重入队、无新 utterance；N1/N2 证实暂停保持 → 冲刷标记 → 恢复重入队恰好一次；O 证实 didStart 内同步 stop 阻止下一排队段开始（机制隔离）。**（2026-12-18 修复轮 4 更正：上述「× Voice 4 共 24 次」的 Voice-4 覆盖声明不实。轮 3 评审核验全部 12 份 `gate2-v4-*.txt` 确认其中每条 en-US utterance 实际运行在 `com.apple.voice.compact.en-US.Samantha`（0/12 在 Voice 4）：未签名编译的二进制经 `AVSpeechSynthesisVoice(identifier:)` 解析 gryphon 失败后静默回退语言默认声音，且未使任何断言失败。12 次 Samantha 运行本身有效；「Voice 4 配置下同样通过」在轮 3 未被证明。轮 4 已按评审最小修复处置：探针入口新增解析断言（`PROBE_VOICE` 解析失败即 FATAL 退出，杜绝静默回退），并经 Apple 签名 `swift` 在真实 Voice 4 上重跑全部 12 组合（`gate3-v4-*.txt`，24 条 en-US utterance 全部 gryphon、0 条 Samantha，12/12 PASS）。注意该镜像对应轮 3 状态机（不含轮 4 的冲刷基线/重试上限/原子闸门判定），轮 4 代码本身的验证见下文构建记录与「实际类单元测试」未决项。）**
  - **deferred 对照全部 PASS**：无同步闸门时 exactly-once 同样成立——证明重复发声的根因是无条件重入队，而非回调线程分发方式本身（更正轮 2 归因的直接证据）。
  - 回调线程事实：本机全部 128 条 delegate 回调日志 `main=true`；闸门仍为锁保护（回调线程投递保证因宿主/系统版本而异），设计不依赖分发时序。
  - 场景 P（选声新奇排除，纯逻辑）：本机 26 个 en-US 新奇声音（含 8 个 Eloquence）；选定层拒绝新奇声音（Eddy → 系统默认 Samantha），非新奇选定（Samantha）照常尊重，en-GB 同样验证；Samantha 与 Voice 4 两种宿主配置均通过。
  - 前次探针假阳性已修复：M 判定不再把「no re-enqueue」说明行计入重入队（改计 `re-enqueue:` 分支日志）；O 判定改用 ≤10 字符标签 `mechfirst`/`mechsecond`（旧标签 `mechanism second` 被 `prefix(10)` 截断为与第一项相同，导致「第二项从未开始」恒真的假阳性），并加验第一项恰好开始一次。
  - 运行输出：`gate2-samantha-*.txt`、`gate2-v4-*.txt`（同目录）。探针镜像状态机而非编译后的控制器类（后者依赖 L10n/在线 TTS 服务），不覆盖 iOS/iPadOS 运行态、人耳听感与实际 UI 交互。
- 构建：macOS 与 iOS Simulator Debug 均 `BUILD SUCCEEDED`（Xcode 27.2 / 27B52），日志 `/private/var/folders/rx/8m126mm105v7bq5sf5fl8ms40000gn/T/opencode/build-logs/macos-debug-20261218-fix4.log`、`ios-sim-debug-20261218-fix4.log`（轮 3 第一版同步闸门尝试的 fix3 日志仅作历史，其代码已被本轮重新设计取代）。
- 候选哈希（本轮后重算，绑定上述构建）：`ReadAlong/WordPhonics.swift` `eac097dd85805c3c643a6bfcd5b304925d1b1e60b26ed0a71824f93cefcb997b`、`ReadAlong/SpeechController.swift` `cbff70d5f17a21d8f82297f80112e6ac2a8693b05a1524be9460e5002c01d8db`；其余四个候选文件与轮 2 一致（见 `owner-review-materials.md`）。
- 本轮未做运行时音频验收、未做人耳听验（仍仅 `/n/` + `pin` @ Samantha 获用户确认）、未改冻结 `verification.md`（P06 处置待 Tester/owner）、未改 proposal/spec（捆绑录音表述待 Analyst/owner）。不宣称 gate ③；本轮后候选需重新送审。

## Audio-source findings fix round 4 (2026-12-18)

轮 3 独立评审（`REQUEST_CHANGES`，证据 `/private/tmp/readalong-phonics-review-routing/agy-round3-final.txt`；评审绑定的 6 项候选哈希经核验与本工作树编辑前完全一致）提出六项可执行发现，本轮全部修复，保留前三轮全部改动，未改词卡 UI 布局、未提交、未推送：

1. **High — 无 didStart 终态回调的无界重试（发现 1）。** 两个控制器此前把「终态回调到达且 didStart 从未到达」当作被冲刷的无条件证明并无限重入队：非冲刷原因（音频会话中断、语音资产损坏、合成失败）下 `WordPhonicsPlayer` 永久 `isPlaying`、`SpeechController` 永久 `isSpeaking`。修复：每条入队路径（`SpeechController` 的 `startNormalSpeech`/`speakNextChildWord`/`enqueueDirectWord` 三处，`WordPhonicsPlayer.playPhase`）记录 `currentUtteranceFlushBaseline`（入队时闸门冲刷停止计数）与 `currentUtteranceRetried` 标志；重入队仅当「入队后确有冲刷停止且本请求未重试过」同时成立；无冲刷证据或重试耗尽时干净失败（`fail()`/会话结束）。重入队副本以新基线入队，重入队次数以过期停止次数为界，不会自发循环。**（2026-12-18 修复轮 5 更正：本条的「每请求至多一次的 Retry 上限」在轮 4 实现中未真实生效——`reEnqueueCurrentRequest()` 经 `speakNextChildWord()`/`startNormalSpeech()`/`enqueueDirectWord()` 重入队时无条件重置 `currentUtteranceRetried = false`，重试副本可被再次重试；且「入队时闸门冲刷停止计数」基线与 `stopSpeaking` 执行之间存在竞态窗口（判定递增计数在回调线程、停止在其后执行），窗口内入队的新请求基线追平计数后，在途停止冲刷它会被终态确认误判为无证据而假性失败。轮 5 已修复：入队路径新增 `isRetry` 参数（仅全新请求重置重试标记）、闸门改「在途/已完成」双计数 + `hasFlushStop(since:)` 判定，见下文修复轮 5。）**
2. **High — 主线程第二次 `stopSpeaking` 误杀存活/新开始请求；`WordPhonicsPlayer` 非 FIFO 分发（发现 2）。** `handleDidStart` 主线程分支不再调用 `stopSpeaking`（它不按 utterance 作用域生效，队列形态 K 下会误杀存活或新开始的当前请求）；停止只发生在回调线程闸门单次锁判定处，判定结果（`.active`/`.stale`/`.heldCurrent`）随回调传入主线程。`WordPhonicsPlayer` 三个 delegate 回调由 `Task { @MainActor }` 改为 `DispatchQueue.main.async`（严格 FIFO，避免 `didFinish`/`didCancel` 先于 `didStart` 执行、把已发声段误判为未发声）。新增 `SendableUtteranceBox`（`@unchecked Sendable`，仅携带引用跨线程、主线程只做身份比较，合成器保证 utterance 生命周期覆盖全部回调）满足闭包 Sendable 检查，无语义变化；由此消除 7 条 `#SendableClosureCaptures` 新告警。
3. **Medium — 恢复先于 handleDidStart 的会话静默死亡 + 闸门 TOCTOU + 缺 nonisolated（发现 3）。** `SpeechUtteranceStaleGate.isStale`/`isHeldCurrent` 合并为单次锁下原子判定 `evaluateDidStart(_:)`（消除两次加锁间主线程 `update(...)` 插入读到不一致快照的窗口）；`SpeechController` 四个 `AVSpeechSynthesizerDelegate` 方法标 `nonisolated`（fix4 日志中的 `#ConformanceIsolation` 告警已消除）。`.heldCurrent` 时 `handleDidStart` 仅当 `isQueuedSpeechPauseHeld` 仍为 true 才置 `heldUtteranceFlushed`；用户已在回调线程判定后、主线程处理前恢复的竞态下不置 started 也不置 flushed，由 `finish()` 按冲刷证据授权从保持位置重入队一次（原路径会置 started 并使会话静默结束）。
4. **Medium — 新奇/遗留机器声音排除不完整（发现 4）。** `EnglishVoiceOption.isNoveltyVoice(_:)` 升级为三层判定：`voice.voiceTraits.contains(.isNoveltyVoice)`（iOS 17+/macOS 14+）+ 标识前缀（`com.apple.eloquence.`、`com.apple.speech.synthesis.voice.`，覆盖 iOS 本地化名称后缀失配）+ 名称集合（补入 `Fred`）。`EnglishVoiceOption.preferred(for:)`（仅把新奇声音排序压后）替换为 `fallbackVoice(for:)`——严格分层：该语言系统默认声音（`.language` 完全一致 + 非新奇）→ 精确匹配声音中排序最高且非新奇者 → nil（utterance 不设声音，由合成器按自身默认发声；不再显式选择可能不符的声音），`makeUtterance`/`makeChildUtterance` 迁移。`WordPhonicsPlayer.voice(for:selectedVoiceIdentifier:)` 第 2 层（系统默认）补新奇校验。**评审留予决定的 4.3 处置：阅读设置声音选择器同步隐藏新奇声音**（`PreferencesView` 调用点过滤 `!isNoveltyVoice`；`available(for:)` 保持通用枚举语义，`fallbackVoice` 内显式新奇过滤保留为纵深防御）。理由：播放的所有路径（含选定层）已一律忽略新奇声音，选择器若继续列出会允许用户选中播放时静默失效的声音；既有保存的新奇选定会因选定层校验失败落入安全回退层，选择器显示为无匹配项，不影响播放正确性。
5. **Medium — 暂停中改设置的状态泄漏 + 暂停中在线 TTS 失败泄漏（发现 5）。** `updatePlaybackSettings` 暂停路径重写：儿童模式——记录 `childAccent`/`childSpeed`/`childWordPause`，清空 `activeUtterances`/`currentUtterance`/`currentUtteranceStarted`，停止合成器，仅当此前存在在途 utterance 才回退一格 `nextChildWordIndex`，保持标志置 false（恢复经 `togglePause` 儿童空队列分支 `scheduleNextChildWord` 从记录位置以新参数重启）；普通模式——记录 `normalText`（剩余文本）/`normalAccent`/`normalSpeed`/`normalBaseWordIndex`，清空 utterance 状态，置 `isQueuedSpeechPauseHeld = true; heldUtteranceFlushed = true`（恢复经保持分支重入队）。两个暂停路径均不调用 `startNormalSpeech`/`speakNextChildWord`（原路径会在暂停中出声或造成恢复双回退/永久挂起）。`startElevenLabsChildChunk` catch 增加 `if self.isPaused` 会话结束守卫（不设 `lastError` 词卡警报、不回退系统语音、不重启儿童序列）；`startElevenLabsSpeech`/`startDeepgramSpeech` 的暂停失败出口补 `isNormalSequenceActive = false`。
6. **Medium — 证据陈述更正（发现 6）。** 本文件轮 3 节的「Voice 4 覆盖」失实声明已就地更正（见该节更正块）：`gate2-v4-*.txt` 全部实际运行在 Samantha；探针入口新增 `PROBE_VOICE` 解析断言（解析失败即 FATAL 退出）；经 Apple 签名 `swift` 在真实 Voice 4 重跑 12 组合（`gate3-v4-*.txt`，24 条 en-US utterance 全部 gryphon、0 条 Samantha，12/12 PASS）。`owner-review-materials.md` 的失实/过期陈述（原 36/48/59/80 行）同步更正。`WordPhonicsPlayer` 类文档注释（原 274 行）与 `SpeechUtteranceStaleGate` 类文档、`WordPhonicsPlayer` 闸门注释更新为「冲刷确认 + 重试上限」现行口径。
- 次要附注（评审非阻断项）：`WordDetailView` 的 `voiceIdentifier` 声明移至 `speak` 之前，`#TrailingClosureMatching` 告警消除（无布局变化；唯一调用点经核验）。评审第 120 行所述「共享播放器 `.onDisappear` 快速切换弹框的低概率停止竞态」未处置，列入未决项。
- 构建（clean 全量重建，全新 derived data，Xcode 27.2 / 27B52）：macOS `xcodebuild -project ReadAlong.xcodeproj -scheme ReadAlong -configuration Debug -destination platform=macOS,arch=arm64 -derivedDataPath <fresh> clean build CODE_SIGN_IDENTITY= CODE_SIGNING_REQUIRED=NO CODE_SIGNING_ALLOWED=NO` 与 iOS Simulator 同命令 `-destination "generic/platform=iOS Simulator"` 均 `BUILD SUCCEEDED`，日志 `/private/var/folders/rx/8m126mm105v7bq5sf5fl8ms40000gn/T/opencode/build-logs/macos-debug-20261218-fix6-clean.log`、`ios-sim-debug-20261218-fix6-clean.log`。评审点名的两条告警均消除（`#ConformanceIsolation`、`#TrailingClosureMatching`，两平台 0 次出现）。clean 重建告警集与增量基线（fix4 日志）相比无新增：`SpeechController.swift:889–895`（既有 ElevenLabs 儿童合成任务闭包，本轮未触碰，fix4 日志已存在）的 5 条 explicit-self 告警（889、891×2、894、895 行；**2026-12-18 修复轮 5 更正：原文误记 4 条，fix6 clean 日志实测 5 条**）与 `AudioPlaybackController.swift`/`ElevenLabsSpeech.swift`（本轮未修改的已跟踪文件）的弃用/捕获告警均为基线候选既有，此前因增量构建未重编译这些文件而未在旧日志显示。`WordPhonics.swift`、`WordDetailView.swift`、`PreferencesView.swift` 零告警。
- 候选哈希（本轮后重算，绑定上述 clean 构建）：`ReadAlong/SpeechController.swift` `32ebef8e35dcada9733cd4b6bf9dd182d286da6e6e5a59af483ec491ad6fa573`、`ReadAlong/WordPhonics.swift` `0666569f9544a16c9fa854de987c25cde1ff3089bd3f260527cd1f654a698c06`、`ReadAlong/WordDetailView.swift` `2c0762304af5586b941575ff51bf26574055c4c50d0cad61842983c47314c579`、`ReadAlong/PreferencesView.swift` `23bf0d44ece546866b630c03920f1d687ce5acfd708b2ab0dd354e397124cfd2`（本轮新修改；评审时点与基线一致故未绑定）；`ReadAlong/ContentView.swift`、`ReadAlong.xcodeproj/project.pbxproj`、`Package.resolved` 与轮 3 绑定值逐字节一致（未变）。
- 本轮未做：运行时音频验收、人耳听验（仍仅 `/n/` + `pin` @ Samantha 获用户确认，合成参数未动——`phonicsSpeechRate = 0.8 * AVSpeechUtteranceDefaultSpeechRate`、展示/合成 IPA 与 `synthesisIPAUS` 覆盖原样）、iOS/iPadOS 运行态、实际控制器类单元测试（评审建议，未决）、冻结 `verification.md`（P06 处置待 Tester/owner）、proposal/spec（捆绑录音表述待 Analyst/owner）。不宣称 gate ③；本轮后候选需重新送审。

## Audio-source findings fix round 5 (2026-12-18)

轮 4 独立评审（`REQUEST_CHANGES`，证据 `/private/tmp/readalong-phonics-review-routing/agy-round4-final.txt`；评审绑定的 7 项候选哈希经核验与本工作树编辑前逐字节一致）提出五项可执行发现（2 High、3 Medium）与若干低严重度附注。本轮全部修复并处置低严重度附注，保留前四轮全部改动，未改词卡 UI 布局、未动已批准合成参数（`phonicsSpeechRate = 0.8 * AVSpeechUtteranceDefaultSpeechRate`）与拼读选声层级（选定 → 口音系统默认 → 最高质量非新奇），未提交、未推送：

1. **High — 每请求重试上限未真实生效 + 冲刷证据基线竞态（发现 1）。** 两处缺陷：(a) 轮 4 的 `currentUtteranceRetried` 上限是名义上的——`reEnqueueCurrentRequest()` 经 `speakNextChildWord()`/`startNormalSpeech()`/`enqueueDirectWord()` 重入队，这三条入队路径无条件重置 `currentUtteranceRetried = false`，重试副本可被再次重试，上限不成立；(b) 冲刷证据为单一「判定即递增」计数，判定（回调线程）与 `stopSpeaking` 执行（判定解锁后）之间存在竞态窗口：主线程可在「已计数、未停止」空隙入队新请求并快照基线（基线追平已递增计数），随后那次在途停止把新请求冲刷掉，终态确认因「计数未超过基线」误判无冲刷证据，假性失败/静默丢弃有效请求。修复：
   - `SpeechUtteranceStaleGate` 单一计数拆为「在途/已完成」双计数：`evaluateDidStart` 判定 `.stale`/`.heldCurrent` 时递增 `inFlightFlushStops`；调用方在 `stopSpeaking(at: .immediate)` 返回后经新增 `recordFlushStopCompleted()` 递减在途、递增 `completedFlushStops`（一一配对）。入队基线 `flushStopBaseline` 快照已完成计数；终态冲刷确认 `hasFlushStop(since:)` = 「已完成 > 基线 **或** 在途 > 0」——在途停止必然冲刷其后入队的请求，竞态窗口被覆盖。旧 `flushStopCountSnapshot` API 移除。
   - 三条入队路径与 `WordPhonicsPlayer.playPhase` 新增 `isRetry: Bool = false` 参数：仅 `!isRetry` 时重置 `currentUtteranceRetried`；`reEnqueueCurrentRequest()` 对三个目标、`handleDidFinish`/`handleDidCancel` 对 `playPhase(isRetry: true)` 均传 true，重试副本保留已重试标记——每请求至多一次的 Retry 上限真实成立。全新段（起始段、段推进、序列首词、下一词调度）以默认 false 重置。
   - `SpeechController` 与 `WordPhonicsPlayer` 的 delegate `didStart` 在闸门判定非 `.active` 并 `stopSpeaking` 后调用 `recordFlushStopCompleted()`。
2. **High — `com.apple.speech.synthesis.voice.` 整段前缀黑名单误伤自然声音（发现 2）。** 该命名空间下也有 Alex、Victoria、Bruce 等自然声音；宿主实测（只读 `swift` 核验）该命名空间已安装声音中仅 Fred/Junior/Kathy/Ralph 四个 MacinTalk 机器音色缺系统 novelty 特征。修复：新奇判定以 `voiceTraits.contains(.isNoveltyVoice)`（iOS 17+/macOS 14+）为主，叠加 `com.apple.eloquence.` 前缀、四个遗留机器音色**精确标识**与名称集合；整段前缀从 `noveltyIdentifierPrefixes` 移除。`EnglishVoiceOption` 新增存储属性 `isNoveltyVoice`，`available(for:)` 构造时以同一静态判定 `Self.isNoveltyVoice(voice)` 存入——设置选择器、回退选声、口音切换与播放选定层共享同一事实来源，不再各自推导。
3. **Medium — `handleDidStart` 两处竞态（发现 3）。** (3.1) `.heldCurrent` 无身份检查置 `heldUtteranceFlushed`：过期 u1 的保持回调在 u2 已入队后到达，污染 u2 的保持状态，恢复 u2 时在已排队请求之上重复入队。修复为仅当 `isQueuedSpeechPauseHeld && utterance === currentUtterance` 才标记。(3.2) `.active` 忽略 `isQueuedSpeechPauseHeld`：回调线程判定 `.active` 与主线程 `togglePause` 记录保持之间竞态——u1 判定活动后、主线程处理前已记录保持，u1 在主线程分支被置 started 并出声（暂停中发声），`finish(u1)` 以 `wasStarted == true` 早退，之后 Resume 挂起（`isSpeaking=true, isPaused=false, activeUtterances=[]`）。修复：`.active` 且 `utterance === currentUtterance && isQueuedSpeechPauseHeld` 时立即 `pauseSpeaking(at: .immediate)` 转入暂停保持——成功则清保持标记、置 started、同步闸门；失败则停止 u1 并置 `heldUtteranceFlushed = true`（u1 仍是当前请求，此处停止不会误杀后继；恢复时从保持位置以当前参数重启）。这是「主线程绝不二次 stop」原则的唯一例外（身份守卫保证不误杀），已写入 `handleDidStart` 文档注释与 design.md。
4. **Medium — 文章朗读回退选声被 Compact 系统默认遮蔽（发现 4）。** 轮 4 把 `fallbackVoice(for:)` 改为「系统默认优先」后，文章朗读无法使用已下载的高质量声音（宿主实测：en-US 系统默认 Samantha quality 1，已安装 gryphon neural quality 2）。修复恢复质量优先，同时保持拼读播放的系统默认优先口径（用户试听确认的 Samantha 原型，design.md 已分别注明）：`available(for: accent).first { !$0.isNoveltyVoice }`（`available(for:)` 按质量优先排序）→ 精确口音系统默认（完全一致 + 非新奇）→ nil（utterance 不设声音，不再显式选择可能不符的声音）。
5. **Medium — 儿童模式未重试的 `didStart` 前失败静默跳过剩余词（发现 5）。** `finish()` 在冲刷重入队未获授权/失败后仍落入 `scheduleNextChildWord()`，静默跳过剩余儿童词。修复：`wasCurrent && !wasStarted` 且重入队未获授权或 `reEnqueueCurrentRequest()` 返回 false 时，直接经新增 `endSpeechSession()`（会话结束清理：儿童序列重置、各活动标志与当前状态清空）干净结束会话并返回，不再进入儿童词调度；正常序列末词与儿童序列末词路径不受影响。
6. **低严重度附注（本轮处置）。** (a) 共享播放器 `.onDisappear` 归属竞态（轮 4 未决项）：`WordPhonicsPlayer` 新增 `playbackOwnerID`（`beginPlayback` 记录、`finish()` 清除），三个播放入口接受 `ownerID`，`WordDetailView` 以 popover token id 传入，`.onDisappear` 改用 `stop(ifOwnedBy:)`——快速切换词卡时旧词卡卸载动画晚于新词卡开始播放不再停掉新播放；归属不符时不做任何事。(b) 声音过滤口径一致性：`PreferencesView.hasHighQualityVoice` 只统计非新奇声音（避免「已检测到高质量声音」提示实际不可用）；`ContentView` 口音切换的选定声音重置条件补非新奇校验（与选择器排除口径一致）；`SpeechController` 两处选定声音层语言校验由 `==` 改为 `caseInsensitiveCompare`（与 `available(for:)`/`fallbackVoice` 口径一致）。

- 构建（clean 全量重建，全新 derived data，Xcode 27.2 / 27B52，命令同轮 4）：macOS `macos-debug-20261218-round5-clean.log`、iOS Simulator `ios-sim-debug-20261218-round5-clean.log`（`/private/var/folders/rx/8m126mm105v7bq5sf5fl8ms40000gn/T/opencode/build-logs/`）均 `BUILD SUCCEEDED`。告警集与 fix6 clean 基线相比无新增（逐行对比仅差一条工具链生成的 appintents 时间戳行）；`SpeechController.swift` 仍为 5 条既有 explicit-self 告警（ElevenLabs 儿童合成任务闭包，本轮未触碰；轮 4 节「4 条」为笔误，已就地更正）。
- 定向确定性检查（`/private/var/folders/rx/8m126mm105v7bq5sf5fl8ms40000gn/T/opencode/round5-checks.swift`）：**被测代码不是镜像重写**——`SpeechController-core-extracted.swift` 由 `awk '/^@MainActor$/{exit} {print}' ReadAlong/SpeechController.swift` 从候选源文件逐字节提取（L1–288：`EnglishAccent`/`EnglishVoiceOption`/`SendableUtteranceBox`/`SpeechUtteranceGateDecision`/`SpeechUtteranceStaleGate`，即实际参与编译的源码），harness 仅提供 `L10n` 垫片（两个展示字符串属性引用，检查不断言展示字符串）。闸门追踪 T1–T6 覆盖发现 1 的竞态形态（过期判定 → 在途期间基线不动 → 在途证据对窗口内入队请求可见 → 完成计数 → 重试副本新基线下证据不自发累积 → 无冲刷则确定性失败）与在途/完成一一配对；声音追踪 V1–V7 覆盖存储值与静态判定一致、质量优先排序、遗留命名空间全新奇判定、四个遗留 ID 精确覆盖、系统默认非新奇（过排除防护）、质量优先回退。结果 43 PASS + 1 诚实 SKIP（en-GB 系统默认已是最质量级，质量对比方向无空间）、0 FAIL，输出 `round5-checks-signed-swift.txt`。
  - **宿主运行环境是证据的一部分（轮 4 教训的推广）**：ad-hoc 签名编译二进制的 `speechVoices()` 枚举看不到神经声音——实测 en-US 28 个 vs Apple 签名 `swift` 运行 30 个（缺 gryphon），回退断言在两种运行方式下给出不同结果。本轮检查以 Apple 签名 `swift` 运行为准（`round5-checks-compiled.txt` 保留 ad-hoc 运行输出仅作对照）。检查不覆盖发现 3/5 的控制器级路径与任何运行态/UI 行为。
- 宿主声音事实（只读核验，`voice-inventory.swift`）：本机 191 个声音中非默认质量仅 3 个（均为 gryphon neural Premium：en-US `com.apple.ttsbundle.gryphon-neural_Nora_en-US_premium`「Voice 4」quality 2、zh-CN ×2）；`com.apple.speech.synthesis.voice.*` 已安装声音中仅 Fred/Junior/Kathy/Ralph 缺 novelty 特征；en-US/en-GB 系统默认均为 Compact（Samantha/Daniel，quality 1）；Alex 未安装——该命名空间自然声音的保留判定在本宿主只能静态核验前缀口径，无法直接验证（未决项）。
- 本轮未做：运行时音频验收、人耳听验（仍仅 `/n/` + `pin` @ Samantha 获用户确认，合成参数未动）；发现 3/5 的控制器级路径（`handleDidStart` 保持转入、`finish()` 会话结束路由）依赖合成器、在线 TTS 与 L10n，无法脱离应用编译，实际控制器类单元测试仍未决（同轮 4）；iOS/iPadOS 运行态；冻结 `verification.md`（P06 处置待 Tester/owner）；proposal/spec（捆绑录音表述待 Analyst/owner）。不宣称 gate ③；本轮后候选需重新送审。
- 候选哈希（本轮后重算，绑定上述 clean 构建与检查）：`ReadAlong/SpeechController.swift` `9150896cec54b2cfd2f213ed38127cd1583fa5ec9c762386ea3ce2543edc0a38`、`ReadAlong/WordPhonics.swift` `6f7d21bf10091daa5c8666df1bc423e0a83c45ad2e8356ec56ebc5c39f3f732f`、`ReadAlong/WordDetailView.swift` `e21a0e062ad11169a2e9c3b4b0c9ef481b4890e8dd163d8ce04aedbaafbbf486`、`ReadAlong/ContentView.swift` `e919afdddff57eefdcbcb15e67c8f3ca85367c762cb338e145d49221c5303ef7`、`ReadAlong/PreferencesView.swift` `9b8d241599814e2ad517f83c5a1eb93e513b2b582c007d8d5aa1bd1dfa584070`；`ReadAlong.xcodeproj/project.pbxproj`、`Package.resolved` 与轮 4 绑定值逐字节一致（未变）。

## Audio-source findings fix round 6 (2026-12-18)

轮 5 独立复审为 `REQUEST_CHANGES`（两项 Medium 状态机发现、一项 Low 证据计数；评审证据 `/private/tmp/readalong-phonics-review-routing/agy-round5-final.txt`）。本轮修正：暂停保持的儿童词在设置变更时按 `heldUtteranceFlushed` 一并回退索引；区分自动冲刷重试与用户主动 resume 重入队，前者保留一次性重试标记，后者重置预算；报告数字更正为 43 PASS / 1 SKIP / 0 FAIL。低风险项改为每次 popover presentation 独立 UUID 归属，并使 Automatic 回退逐个尝试按质量排序的可解析非新奇声音。第六轮绑定候选已完成 macOS 与 iOS Simulator Debug clean build（`/private/tmp/readalong-phonics-review-routing/macos-round6-clean.log`、`ios-round6-clean.log`，均 `BUILD SUCCEEDED`；Xcode 27.2 / 27B52）。`git diff --check` 通过。轮 5 源码抽取检查结果数字经逐行复核为 43 PASS / 1 SKIP / 0 FAIL（`/private/var/folders/rx/8m126mm105v7bq5sf5fl8ms40000gn/T/opencode/round5-checks-signed-swift.txt`）；该检查覆盖的是轮 5 源码，非本轮控制器变更。候选哈希：`ContentView.swift` `268003012002340af47dd7f3186560438bbc87abae4a331256f0479e9bcbf7d1`、`PreferencesView.swift` `9b8d241599814e2ad517f83c5a1eb93e513b2b582c007d8d5aa1bd1dfa584070`、`SpeechController.swift` `edca3f3f3cec69124f8646615f50dd48eac6ec58ad1e23533534efdc520450be`、`WordDetailView.swift` `e21a0e062ad11169a2e9c3b4b0c9ef481b4890e8dd163d8ce04aedbaafbbf486`、`WordPhonics.swift` `6f7d21bf10091daa5c8666df1bc423e0a83c45ad2e8356ec56ebc5c39f3f732f`、`project.pbxproj` `7339882839b7f78e6d1d0fb45b0325d986fa5195db405b393364c93ba08cdd0a`、`Package.resolved` `536b15be4b37880d08c4354eb579409a74e2d138dd11561fc9214724640a957e`。agy Gemini Neon 第六轮只读复审已完成并 PASS（证据 `/private/tmp/readalong-phonics-review-routing/agy-round6-final.txt`）：无可执行缺陷，7 个候选哈希逐字节与审查工作树一致；评审也确认两项 clean builds。记录中的低风险观察为 `WordPhonicsPlayer` 三级回退仍用 first 而非逐个验证 identifier，以及 owner 材料曾漏记 ContentView 的第六轮变化/保留旧轮次措辞；前者列为 Noted（fallbackVoice 主链已逐个尝试），后者已在材料中更正。未提交、未 push、未开 PR。
