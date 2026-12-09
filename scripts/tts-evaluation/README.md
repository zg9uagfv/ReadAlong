# Qwen TTS 隔离测量工具

自编测量、评分、对齐格式转换和预览均为 Swift。它们不接入 ReadAlong，也不改变偏好、Keychain 或在线语音配置。指定的第三方 qwen3-tts.cpp 引擎仍为 C++。模型转换和离线识别使用上游 Python 工具，不属于应用运行代码。

实测记录见 `../../docs/qwen-tts-evaluation.md`。权重和构建产物不得提交。

## 构建

先按 predict-woo/qwen3-tts.cpp 的说明构建 Release GGML、`qwen3tts_shared` 和模型。此次使用的源码路径为 `/private/tmp/englishreader-qwen-tts-eval`，模型为 0.6B Base F16；换用其他版本须重新验证 C API ABI。

以下命令从仓库根目录执行，输出在 Git 忽略的 build 目录。

```bash
mkdir -p build/tts-evaluation
xcrun swiftc -O -module-cache-path build/tts-evaluation/module-cache \
  -import-objc-header /private/tmp/englishreader-qwen-tts-eval/src/qwen3tts_c_api.h \
  -L /private/tmp/englishreader-qwen-tts-eval/build -lqwen3tts \
  -Xlinker -rpath -Xlinker /private/tmp/englishreader-qwen-tts-eval/build \
  scripts/tts-evaluation/Probe.swift -o build/tts-evaluation/probe
xcrun swiftc -O -module-cache-path build/tts-evaluation/module-cache \
  scripts/tts-evaluation/Score.swift -o build/tts-evaluation/score
xcrun swiftc -O -module-cache-path build/tts-evaluation/module-cache \
  scripts/tts-evaluation/AlignFormat.swift -o build/tts-evaluation/align-format
xcrun swiftc -O -module-cache-path build/tts-evaluation/module-cache \
  scripts/tts-evaluation/Transcribe.swift -o build/tts-evaluation/transcribe
xcrun swiftc -parse-as-library -O -module-cache-path build/tts-evaluation/module-cache \
  scripts/tts-evaluation/Preview.swift -o build/tts-evaluation/QwenHighlight
```

## 合成与计时

`probe MODEL_DIR SAMPLES_JSON OUTPUT_DIR REPEATS` 使用无参考的 plain 模式。再追加 `REFERENCE_WAV REFERENCE_TRANSCRIPT_TXT` 使用 ICL 模式。参考文本必须与参考音频实际内容一致。

```bash
build/tts-evaluation/probe \
  /private/tmp/englishreader-qwen-tts-eval/models \
  scripts/tts-evaluation/samples/short.json build/tts-evaluation/short 6 \
  /private/tmp/englishreader-qwen-tts-eval/examples/readme_example_clone.wav \
  scripts/tts-evaluation/samples/reference.txt
```

默认温度 0.9，可通过 `TTS_TEMPERATURE` 更改。模型加载时间与请求计时分开。第零轮为首次请求，后五轮为同进程复用模型，不代表操作系统文件缓存冷启动。每轮会保存 WAV 和 measurements.json。请求的音频 token 上限与输入词数关联，记录为 `requestedMaxAudioTokens`；早期原始记录中的字段名为 `maxAudioTokens`。本次源码的 ICL streaming 路径实际使用原文长度与参考音频速率计算自己的帧数上限，没有采用该请求值。不得把请求字段当成实际生效的限制。生成成功和有声音不代表内容完整。

`firstPCMSeconds` 为首个非空 PCM 回调的到达时间。`firstAboveAmplitudeThresholdChunkSeconds` 为首个峰值大于 0.01 的块到达时间，不是语音检测、块内起音或扬声器出声。早期原始结果中的 `firstVoicedChunkSeconds` 与后者定义相同，保留原始字段，不改写测量。

## 内容分析

`Transcribe.swift` 调用隔离构建的纯 Swift Core ML 转写器 `cohere-coreml-transcribe`（源码见 `scripts/tts-evaluation/cohere-coreml-transcribe/`，基于 `FluidInference/FluidAudio` commit `4f2da071b5c4d2fd948676163fb55a4a78e5de3c`），运行 `FluidInference/cohere-transcribe-2.0-nano-coreml`（INT8 Encoder v3 + FP16 Decoder v4 + FP16 词级对齐头，Apple Neural Engine），单进程加载一次模型并按 `<目录名>__<文件名>.json` 输出转写文本与词级时间戳，避免批量覆盖输出。

```bash
swift build --package-path scripts/tts-evaluation/cohere-coreml-transcribe -c release
cp scripts/tts-evaluation/cohere-coreml-transcribe/.build/release/cohere-coreml-transcribe build/tts-evaluation/
build/tts-evaluation/Transcribe \
  build/tts-evaluation/cohere-coreml-transcribe \
  /private/tmp/englishreader-cohere-nano-coreml/hybrid-q8-f16 \
  build/tts-evaluation/results/asr-cohere-coreml \
  build/tts-evaluation/results/default-icl ...
```

`score SAMPLES_JSON TRANSCRIPT_JSON SAMPLE_ID OUTPUT_JSON` 输出词序列编辑距离和 S/D/I。合法的空回译记为全部删除。该评分只转小写、统一撇号并删除其余标点；不进行数字、日期或缩写的语义展开。它是 ASR 文本一致性代理，不是发音质量分数。`Transcribe.swift` 为批量转写子进程设置 600 秒超时，可通过 `ASR_TIMEOUT_SECONDS` 调整。

`Prepare.swift` 从含 long.txt 的目录生成整篇及分段样本清单。使用提供的 samples 目录前，可先复制到 build 下的任务独占目录，避免生成文件混入源码。

## 对齐预览

使用 ForcedAligner 对生成音频和已知原文对齐后，提供如下原始 JSON。真实时间必须来自模型，不得人为填满漏读词。

```json
{"text":"source text","words":[{"text":"source","start":0.1,"end":0.5},{"text":"text","start":0.5,"end":0.9}]}
```

`align-format RAW_JSON OUTPUT_JSON` 保留原始时间，将模型清洗后的 token 校验并映射回按空白分割的显示词。词数或词内容不一致会报错，不静默补齐。示例时间仅说明格式，不是测试数据。

`QwenHighlight AUDIO_WAV ALIGNMENT_JSON` 启动独立 SwiftUI 预览。预览还会检查时间未超出实际音频。它使用 `AVAudioPlayer.currentTime`，支持暂停、seek 和 30ms/250ms 轮询，并采用 50ms 提前高亮。不会自动播放。映射覆盖完整只证明结构合法，不能证明发音、漏读或词边界准确。
