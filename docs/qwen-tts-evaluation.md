# Qwen3 TTS 本地验证记录

目标是实测首块音频延迟、英文发音可懂度、长文漏读重复及对齐后的高亮。此次是隔离原型，不接入或替换 ReadAlong 的现有 TTS。自编工具使用 Swift，源码与复现方法见 `scripts/tts-evaluation/README.md`。第三方推理仍为指定的 C++ 引擎。

## 固定配置

- 日期为 2026-11-30。硬件为 Apple M1 Max，10 核 CPU、64GB 内存，macOS 27.2.1。
- predict-woo/qwen3-tts.cpp 固定 commit `134251fbf573036f4aebb0a2283a4fbfe7c31633`，GGML 为 `24f8510f410bf5fa8b242aeef7c6143c167b7c86`，Release 构建。
- 默认示例模型 Qwen3-TTS-12Hz-0.6B-Base F16，6 CPU 线程，温度 0.9，top-k 50，repetition penalty 1.05，英文。本文不代表 Q8_0、1.7B 或其他 Swift 后端。
- 当前有效合成配置为带固定参考音频和对应文本的 ICL streaming。参考为上游公开示例 readme_example_clone.wav，约5.98秒。它是上游生成的示例，不是用户个人音频。
- 运行日志确认 transformer 和 decoder 使用 MTL0，CoreML code predictor 使用 CPU+NE。CoreML 导出流程两次崩溃，第二次固定 torch 2.7.0 后退出139；生成的 mlpackage 能被 C++ 运行时加载，但数值一致性检查没有通过，崩溃准确位置尚未定位。不能把此配置的质量结果外推为底层模型整体能力。
- 原始权重、模型、音频与记录暂存 `/private/tmp/englishreader-qwen-tts-eval`、`/private/tmp/englishreader-qwen-probe` 和 `/private/tmp/englishreader-qwen-aligner`。没有调用付费接口或使用真实用户文章、Keychain。

GGUF SHA-256：

```text
6d1caccab03511ebe7e960d1b8bd3577215565daccd07913ee4c1a76ce16ca97  qwen3-tts-0.6b-f16.gguf
f553f984c8c82ef1881f4fdb6ff0f68c02f3ac710fd971b63d044cf6ab1c5fd2  qwen3-tts-tokenizer-f16.gguf
```

## 首块音频测量

同进程共6次相同短句尝试。首次模型装载为2.9590秒，首次请求到首PCM为5.8343秒；后五次复用模型的首PCM中位数为5.6872秒，范围5.6499至6.0383秒。模型装载时间不计入请求计时。参考音频编码仍在每次请求内执行，未测预编码参考缓存方案。

每轮流式样本总数与最终返回样本数相同且非零，最终音频长5.36至6.24秒。原始记录见 `/private/tmp/englishreader-qwen-probe/default-icl/measurements.json`，独立 Tester 复核见 `/private/tmp/englishreader-qwen-tester/verification.log`。这些是尝试数，内容成功数须另由逐文件回译核对，不能由非空PCM推断。

首PCM是软件缓冲区就绪，不是扬声器发声。幅度超过0.01的首块也只是幅度阈值代理。没有环回录音，因此真实声学首音未验证。第一轮的后续两块各长2秒，但到达间隔约3.71秒和3.80秒；这说明该配置直接边到边播需要额外缓冲，不能用完成后的WAV播放效果证明实时流式连续性。

## 内容验证进度

832词原创整篇已生成234.64秒音频。无原文提示的 Whisper large-v3-turbo 回译与原文按词对齐得到 S=4、D=0、I=0，字面WER为0.48%。四处差异为 nine→9、eleven→11、Maya→Meyer、an→and。前两处属于写法差异；其余尚需听辨，不能直接归因于TTS。该样本未发现整词遗漏或插入，不代表全部长文场景均通过。

完整篇章推理中对进程采样1秒，调用栈显示主要时间在 CoreML/ANE prediction 和模型生成路径；此轮不用于速度对比。峰值物理占用快照约2.8GB，快照不能当作完整运行的内存上限。

逐文件重跑得到21份独立回译JSON，没有空回译或输出覆盖。六条相同短句中，仅首次回译与原文完全一致；其余五条均缺少开头的 The little，其中两条还有 waited→waded 的替换。这是重复出现的截首词风险信号，实际发音错误与ASR错误仍须回听区分。

十段长文合计832词，字面ASR差异为 S=4、D=6、I=0，WER为1.20%。删除项为 beyond、they、a、when、the、group，其中多项位于段首。没有发现新增词或大段重复，不能因此排除所有短语级重复。相同文本整篇与分段的差别提示：需要重点验证每个合成请求开头的处理，不能只看整篇成绩。

发音挑战样例的结果如下。数字样例不按字面编辑距离评价发音。

| 样例 | 实际回译观察 | 结论范围 |
| --- | --- | --- |
| th/v/w/r/l、缩写和连字符组合句 | 与原文规范化后完全一致 | 可懂度筛查通过；音素和重音仍未听辨 |
| read/record多音词句 | 开头Yesterday未被回译识别，其余文本一致 | 需要听辨首词及多音词读法，ASR拼写无法区分read的两个读音 |
| 拼写形式数字日期 | 回译改写为金额、日期和时间数字 | 属于格式差异，不能把字面S/D/I当作TTS错误 |
| Dr./BBC/$12.50等原始缩写 | 回译缺Dr.，并出现额外the；数值格式有改写 | 保留原音频和文本，待回听确认 |

可试听音频与原始记录已复制到 Git 忽略的 `build/tts-evaluation/results/`，包括 default-icl、pronunciation、long-whole、long-parts、asr-v2、scores 和对齐JSON。源语料位于 `scripts/tts-evaluation/samples/`。

## 对齐和高亮

ForcedAligner对两条短句分别输出21个原文token，对整篇输出832个，映射覆盖率100%。两条短句各有1个零时长词；整篇有55个零时长词。仅结构覆盖完整，不能宣称词边界准确。回译缺少开头词的短句仍然得到完整21词时间戳，说明强制对齐不能作为没有漏读的证据。

已通过 CUA 实际操作独立SwiftUI预览：加载真实短句音频和对齐结果，播放、暂停、拖动到2.50秒、切换30ms/250ms、恢复播放以及播放结束均观察到正确的软件状态。暂停时播放时钟保持不动，2.50秒的quiet高亮和恢复后moment高亮均已截图观察。操作记录见 `build/tts-evaluation/results/ui-verification.md`，截图与AX证据在本会话。

同时复现了一个高亮缺陷：little的start=end=0.16秒，fox的start也为0.16秒。实际seek到0.16秒、30ms模式下高亮直接落到第3词fox。当前lastIndex规则不能单独显示little。降低UI轮询间隔不能修复这种共享起点的对齐问题。本轮保留模型原始时间，没有通过均分、插值或伪造时间把问题隐藏掉。

没有人工听辨30个词边界，因此没有报告边界误差中位数或P95。没有修改主应用，也没有将独立预览当作ReadAlong已接入的证据。

## 采用建议

固定配置下，整篇离线预生成值得继续评估；约5.69秒的首PCM延迟、慢于播放消耗速度的块到达、重复出现的截首词信号，以及已复现的高亮跳词，使它暂不适合直接替换即时点词或精确逐词教学引擎。这是该版本、该参考音频及该配置的结论，不是对Qwen3-TTS所有后端或量化版本的判定。

继续接入前应处理三个本地待办：QTT-001核对流式请求段首截断，QTT-002验证或修复CoreML导出数值校验崩溃，QTT-003解决共享起点导致的高亮跳词并用人工边界标注验收。没有向上游发送Issue或其他消息。

## 已发现并处理的测量问题

- plain+greedy 短句输出约20.46秒，但回译只识别21词中的7词。该配置作为失败记录单列，不把静音或不完整内容计为有效性能样本。
- ICL+greedy 出现重复检测并截为1.28秒。后续使用引擎默认温度0.9，不混合汇总两种采样配置。
- 上游 mlx_whisper CLI 的多文件输入覆盖了输出文件名，旧bulk JSON排除出短句和分段评分。Swift Transcribe 工具改为每个文件独立调用并指定唯一文件名。
- Score 允许合法空回译进入统计，实际空输入验证得到 D=21、WER=1.0，避免把全漏读从汇总中排除。
- ICL streaming 的源代码使用参考速率计算自己的帧数上限，并未使用调用方请求的max_audio_tokens。结果中的该字段只表示请求值，不是实际生效限制。

## 代码与验证边界

独立 Reviewer 已核对工具，并复核空回译、阈值指标命名和逐文件输出修订。独立 Tester 对5个Swift工具编译退出码均为0；实跑空回译评分及真实计时JSON结构校验通过。后续仅改请求上限元数据名称和预览文件选择入口，主Agent重新编译并实际运行了更新后的UI。生产Swift源码、Xcode工程、依赖锁与现有偏好均未修改。

听感自然度、英文重音、多音词发音、真实声学首音和人工词边界误差尚未验证。ASR回译不能代替试听，强制对齐覆盖率不能证明没有漏读。自动推送未启用，本任务未提交或推送。

测量使用 Explain the Number 原则，将首PCM、幅度阈值块和真实声学首音分开。采用 Prove It Works 原则，在真实生成结果上检查回译覆盖问题，并实际操作高亮预览，未用编译或文件存在代替运行验证。

## 审查注意点

reviewed by inherited Codex

独立审查与编写者使用同一Codex模型家族，没有跨家族审查。local-vllm/Qwen3.8-27B探测连续HTTP502，未承担编码任务，按项目降级规则由当前Codex及Codex子Agent完成。原始TSV前六行的时间是回溯填写的近似值，后续已有更正；精确经过时间采用原始计时JSON。CoreML数值一致性、发音听辨和人工词边界仍是待验证项。审查通过不代表这些缺口已消除。
