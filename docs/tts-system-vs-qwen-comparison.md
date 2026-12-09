# 系统 TTS 与 Qwen3-TTS 同机对照记录

日期：2026-11-30。硬件与系统：Apple M1 Max（10 核 CPU / 64GB 内存），macOS 27.2.1。  
本记录为隔离评测结果，未修改 `ReadAlong/` 业务源码、`ReadAlong.xcodeproj`、已有 Qwen 原始测量或任何系统/全局设置。

## 1. 对照口径与工具

- **系统 TTS 基线**：纯 Swift 工具 `/private/tmp/englishreader-tts-comparison/SystemProbe.swift`（采用 `AVSpeechSynthesizer.write(_:toBufferCallback:toMarkerCallback:)` 离线产出 PCM，不自动出声；复现 `SpeechController.swift` 中 `EnglishVoiceOption.preferred(for: .american)` 选音规则、语速 `0.45`、音调 `1.0` 及独立大写 `I` 的 `aɪ` IPA 标注）。
  - 本机实际选中语音：`Albert`（`com.apple.speech.synthesis.voice.Albert`，`en-US`，质量 `default` / rawValue=1）。因本机未下载 Enhanced/Premium 美式语音，`EnglishVoiceOption.preferred` 在同质量下按名称升序选中了 macOS 遗留趣味音色 `Albert`。
  - 长文合成修复记录：`AVSpeechSynthesizer.write` 在长文内部句段边界会多次回调 `frameLength == 0`（832 词整篇共 24 次）；工具已以 `didFinish`（匹配 `ObjectIdentifier(utterance)`）判定结束，避免长文在首段被误截断。
- **Qwen3-TTS 对照**：同目录 `QwenProbe.swift`（`predict-woo/qwen3-tts.cpp` commit `134251fb`，`Qwen3-TTS-12Hz-0.6B-Base` F16，ICL streaming，温度 `0.9`，6 线程，固定参考音频 `readme_example_clone.wav`）。
- **交错驱动**：`PairDriver.swift`（`pair-driver`），同进程复用引擎，按 `system run 0 → qwen run 0 → ... → system run 5 → qwen run 5` 严格门控交错执行（第 0 轮为首次请求，第 1–5 轮为同进程暖启动）。
- **离线 ASR 与评分**：与既有 Qwen 评测完全相同的 `build/tts-evaluation/Transcribe`（`mlx-community/whisper-large-v3-turbo`，`HF_HUB_OFFLINE=1`，无原文提示，逐文件输出）与 `build/tts-evaluation/Score`。

## 2. 同机交错延迟对照（21 词短句，6 轮）

> 严格区分**模型加载**、**首 PCM 回调**（软件缓冲区就绪）、**首幅度阈值块（peak > 0.01）**与**真实声学首音**（未做环回录音，两套引擎的真实扬声器发声首音均未验证）。

| 指标 | 系统 TTS（`Albert`，en-US default，rate=0.45） | Qwen3-TTS 0.6B F16（ICL streaming，temp=0.9） |
| --- | --- | --- |
| 进程启动 / 模型加载 | OS 守护进程（`speechsynthesisd`，不单独计加载，首轮含 XPC/语音初始化） | **`14.2741 s`**（不计入单次请求） |
| 第 0 轮（首次请求）首 PCM | `0.2885 s` | `6.2430 s` |
| 第 0 轮首幅度 > 0.01 块 | `0.2888 s` | `6.2430 s` |
| 第 0 轮总合成耗时 / 音频时长 | `0.3772 s` / `6.357 s` | `14.8643 s` / `6.080 s` |
| 暖启动（第 1–5 轮）首 PCM 中位数（范围） | **`0.0046 s`**（`0.0042–0.0060 s`） | **`6.0031 s`**（`5.8491–6.1191 s`） |
| 暖启动首幅度 > 0.01 块中位数（范围） | **`0.0050 s`**（`0.0046–0.0063 s`） | **`6.0031 s`**（`5.8491–6.1191 s`） |
| 暖启动总合成耗时中位数（范围） | **`0.1029 s`**（`0.0971–0.1240 s`，约 61x 实时） | **`14.9029 s`**（`13.5692–15.9992 s`，约 0.43x 实时） |
| 采样率 / 格式 | `22050 Hz` / `float32` 单声道 | `24000 Hz` / `float32` 单声道 |

## 3. 离线 Whisper ASR 内容对照（整篇、分段、短句与发音挑战）

> ASR WER 仅为文本一致性代理，不等同于人工听感或音素准确度；数字/缩写类样例会受 Whisper 书写规范化影响，不以字面 WER 评价发音。

| 语料 | 系统 TTS（`Albert`）实测结果 | Qwen3-TTS 0.6B ICL 实测结果 | 关键观察 |
| --- | --- | --- | --- |
| **交错短句 × 6 轮**（21 词） | 6/6 轮完全一致：`WER=4.76%`（`S=1, D=0, I=0`，均为 `waited→waded`），**0 次吞首词** | **4/6 轮吞首词**：run 0/3 缺 `The little`（`D=2`, `9.52%`）；run 1/4 缺 `The`（`D=1`, `4.76%`）；run 2/5 完全匹配（`0.00%`） | 同机交错再次复现 Qwen 段首截断风险（QTT-001）；系统 TTS 确定性强且不丢词 |
| **832 词整篇（`long_whole`）** | 合成 `4.437 s` / 音频 `270.77 s`；`WER=5.53%`（`S=40, D=3, I=3`） | 音频 `234.64 s`；`WER=0.48%`（`S=4, D=0, I=0`，既有记录） | Qwen 在清晰度上显著优于默认 `Albert` 趣味音色；系统 TTS 速度高两个数量级 |
| **832 词 10 段分段（`long_parts`）** | 10 段总合成 `4.157 s` / 音频 `263.73 s`；汇总 `WER=6.13%`（`S=45, D=3, I=3`，各段 `2.41%–13.79%`），**无段首丢词模式** | 汇总 `WER=1.20%`（`S=4, D=6, I=0`，既有记录，多处删除位于段首） | 系统 TTS 整篇与分段缺失数持平（`D=3`）；`Albert` 替换错误偏高源于其老旧趣味音色本身（如 `flutes→loops`、`notice board→no disport`） |
| **`heteronyms`（23 词）** | `WER=0.00%`（23/23 完全一致，含句首 `Yesterday`） | 既有记录缺句首 `Yesterday`，其余一致 | 多音词 `read/record` 实际读音仍需人工试听区分 |
| **`contrasts`（20 词）** | `WER=30.00%`（`S=5, D=0, I=1`） | 既有记录 `0.00%` | `Albert` 音色在易混辅音与人名上易被 ASR 误识 |
| **`numbers` / `abbreviations`** | `numbers` `54.55%`（Whisper 改写为 `$12.50` / `November 23rd` / `8.30`）；`abbreviations` `16.00%`（`Dr.` 识别为 `Doctors`） | 既有记录同样触发数字格式改写，且 `abbreviations` 缺失 `Dr.` | 两套引擎均需保留原音频供人工回听，不以字面 WER 判优劣 |

> **附带产品发现**：在未下载 Enhanced/Premium 美式语音的 macOS 上，主应用当前的 `EnglishVoiceOption.preferred(for: .american)` 会按字母序选中趣味音色 `Albert`（`default` 质量），导致语音自然度与可懂度明显偏低。本次评测严格不修改业务代码，仅如实记录该基线现象。

## 4. 逐词高亮依赖与实际时间数据对比

| 维度 | 系统 TTS（`AVSpeechSynthesizer`） | Qwen3-TTS（`qwen3-tts.cpp`） |
| --- | --- | --- |
| 原生词边界能力 | **内置**：在线 `speak(_:)` 直接提供实时 `willSpeakRangeOfSpeechString`；离线 `write(_:toBufferCallback:toMarkerCallback:)` 提供 `AVSpeechSynthesisMarker`（`mark=.word`、`textRange`、`byteSampleOffset`） | **无**：仅输出原始 PCM，必须额外引入独立对齐模型（`ForcedAligner` / `mlx_qwen3_asr`）+ `AlignFormat` 词映射 + `AVAudioPlayer` 轮询 |
| 实测时间数据特征（832 词整篇） | 离线 `write` 捕获 `932` 条 `wordRangeEvents`（到达时间 `0.273–4.430 s`，为**离线生成时间而非播放词边界**）及 `932` 条 `markerEvents`（`byteSampleOffset` 无零间隔冲突，但在 24 个内部空块边界处归零重置 23 次，如需转绝对音频时间必须按段累计帧偏移） | `ForcedAligner` 输出 `832` 词（100% 覆盖），但存在 **55 个零时长词**与 **49 处共享/递减起点**；短句 `short-0` 已实测复现 `little`/`fox` 共享 `0.16 s` 导致高亮跳词，且丢首词音频仍会强行铺满 21 词时间戳 |
| 额外运行依赖与内存 | 零额外模型、零 Python/MLX 依赖 | 需额外维护 Python/MLX 或 Swift 端侧强制对齐模型，叠加 TTS 峰值内存（快照约 `2.8 GB`） |

## 5. 可试听样本与核对产物

全部 27 个对照 WAV 文件已复制到 Git 忽略目录 `build/tts-evaluation/results/system-comparison/` 并经 `afinfo` 逐一验证可播：

- 交错短句 6 轮对照：`build/tts-evaluation/results/system-comparison/interleaved-short/{system,qwen}/short-{0..5}.wav` 与 `measurements.json`
- 系统 TTS 发音挑战：`build/tts-evaluation/results/system-comparison/system-pronunciation/{contrasts,heteronyms,numbers,abbreviations}-0.wav`
- 系统 TTS 832 词整篇与 10 段：`build/tts-evaluation/results/system-comparison/system-long-whole/long_whole-0.wav`、`system-long-parts/long_part_{0..9}-0.wav`
- 离线 ASR 与评分 JSON：`build/tts-evaluation/results/system-comparison/asr/`、`scores/`

## 6. 明确保留的未验证缺口

1. **人工试听未执行**：尚未对 `Albert` 与 Qwen 样本进行人工听辨，无法区分 `waited→waded`、多音词 `read/record` 及长文替换项中 TTS 发音缺陷与 Whisper 误识的各自占比。
2. **真实声学首音未验证**：所有首音指标均为软件 PCM 回调 / 幅度阈值代理，无硬件环回录音。
3. **人工词边界精度未验证**：未对两套引擎抽样 30 个词边界做人工标注，未报告中位数或 P95 边界误差。
4. **增强型系统语音未测**：本机未安装 Enhanced/Premium 美式系统语音（如 Samantha Enhanced / Zoe Premium），未自动下载，因此本对照仅代表本机开箱默认选音（`Albert`），不代表 macOS 高质量系统语音上限。

## 7. Core ML ASR 替换复核（`CohereLabs/cohere-transcribe-2.0-nano`）

日期：2026-12-09。评测链路离线 ASR（`scripts/tts-evaluation/Transcribe.swift`）已由 `mlx-community/whisper-large-v3-turbo` 替换为纯 Swift Core ML 运行时 `FluidInference/cohere-transcribe-2.0-nano-coreml`（INT8 Encoder v3 + FP16 Decoder v4 + FP16 词级对齐头，基于 `FluidInference/FluidAudio` commit `4f2da071`，无需 Python 运行时），并在 Apple Neural Engine（`cpu-ane`）上一次性重跑全部 48 个评测 WAV 与 `Score` 评分。

### 实测资源占用与速度（`/usr/bin/time -l`，48 个 WAV 合计约 19 分钟音频）

- **模型磁盘体积**：`585 MB`（`/private/tmp/englishreader-cohere-nano-coreml`）
- **单进程总耗时**：`98.60 s`（含首次 Core ML 编译/加载 `27.42 s`，实际推理约 `71 s`，稳定速度 **`15x–34x` 实时**，同时输出原生词级时间戳）
- **CPU 占用**：`10.61 s user + 4.13 s sys`（`98.60 s` 墙钟内平均约 **15% 单核 CPU**，计算主要卸载到 ANE）
- **内存占用**：**最大常驻集（Max RSS）`491 MB`（~469 MiB），峰值内存足迹（Peak Footprint）`622 MB`（~594 MiB）**

### Core ML Cohere Transcribe 2.0 Nano 评分汇总

| 语料 | 系统 TTS（`Albert`） | Qwen3-TTS 0.6B ICL | 相对 Whisper large-v3-turbo 变化 |
| --- | --- | --- | --- |
| **交错短句 × 6 轮**（21 词） | 6/6 轮稳定 `WER=4.76%`（`S=1, D=0, I=0`，正确听出 `waited`，仅 `and→that`），**0 次吞首词** | **4/6 轮吞首词**（run 0/3 缺 `The little`，run 1/4 缺 `The`，run 2/5 `0.00%`） | 独立 ASR 再次 100% 复现 Qwen 段首截断（QTT-001），排除 Whisper 单一引擎误判 |
| **Qwen `default-icl` 短句 × 6 轮** | — | 6/6 轮均有段首缺词（`D=1–2`，`WER 4.76%–9.52%`） | 与既有吞首词结论一致 |
| **832 词整篇（`long_whole`）** | `WER=6.01%`（`S=44, D=4, I=2`，`11.49 s`，`23.6x` 实时，830 词时间戳） | **`WER=0.36%`**（`S=3, D=0, I=0`，`15.76 s`，`14.9x` 实时，832 词时间戳） | Qwen 整篇由 `0.48%` 降至 `0.36%`；系统 `Albert` 维持 ~6% |
| **832 词 10 段分段（`long_parts`）** | `WER=5.17%`（`S=40, D=3, I=0`） | `WER=1.80%`（`S=3, D=4, I=8`） | 系统 TTS 分段由 `6.13%` 降至 `5.17%`，仍无段首丢词模式 |
| **`contrasts`（20 词）** | **`WER=5.00%`**（仅 `thin→thim`） | `WER=15.00%`（`mother-in-law's` 分词拆成 `mother in law's` 计入 `I=2, S=1`） | 显著修正了 Whisper 对 `Albert` 音色 `contrasts` 的 `30.00%` 误识 |
| **`heteronyms`（23 词）** | `WER=0.00%`（23/23 完全一致） | `WER=4.35%`（`Yesterday→Today`） | 仍需人工试听区分 `read/record` 实际读音 |

完整输出保留在 Git 忽略目录 `build/tts-evaluation/results/asr-cohere-coreml/` 与 `build/tts-evaluation/results/scores-cohere-coreml/`。
