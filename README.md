# ReadAlong · 英语伴读

一个使用原生 SwiftUI 打造的英语伴读应用，同时支持 macOS 与 iPad。导入文章或音频后，可边听边读、逐句跟读，并获得逐词高亮、点词查义与本地中文翻译支持。

![ReadAlong 主阅读界面（北欧冷灰主题 · 大屏轻纸页卡片与双语对照）](docs/images/reader-main.png)

## 核心功能

### 沉浸阅读与自适应排版
- **全尺寸与分辨率自适应**：基于 `GeometryReader` 与 `displayScale` 自动适配 iPhone、iPad、14–16 寸笔记本与 27 寸及以上高分屏；大屏（`>= 960pt`）自动呈现轻纸页圆角阅读框与 1 物理像素细线描边，小屏（`< 960pt`）自动去框全宽铺满。
- **8 套护眼阅读主题**（4 浅 + 4 深）：温润纸感、纯净极简白、护眼豆沙绿、复古书页、深空夜读、北欧冷灰、暖咖书房、纯黑墨夜；支持 4×2 色块网格预览与即时切换。
- **聚焦阅读与防抖滚动**：朗读时自动柔化非当前句（可在快捷设置中开关「聚焦当前句」），仅在切换句子时平滑居中滚动；自动整理空格、换行与英文标点，超长无空格词（如 URL）自动词内折行。
- **文档 / 音频标题头**：阅读区顶部展示文件名/文章标题与元信息（来源、时长、词数）。
- **零延迟点词与按句点播**：
  - **单击任意单词**：立即弹出词典卡片（音标、英英/英汉释义与单词发音），无双击等待延迟；
  - **右键单词**：高亮标记 / 取消高亮，或从本句开始朗读；
  - **句首悬停 `▶` 按钮**：任意句子左侧悬停即显，一键从该句开头朗读。
- **本地中文翻译**：调用苹果本地 Translation 框架按句对照翻译，不向第三方发送文章。

### 音频导入、本地转写与悬浮播放控制
- **单一导入入口**：自动识别 UTF-8 / ASCII 文本、Markdown（`.txt`、`.md`、`.markdown`）及系统支持的音频格式（`.mp3`、`.m4a`、`.wav` 等）；空编辑页支持一键「从剪贴板粘贴」。
- **单行悬浮播放胶囊**：
  - 原音频模式支持进度拖动、前后 15 秒、倍速调节与 A-B 循环精听（B 点须晚于 A 点至少 0.3 秒）；
  - 文本 / TTS 模式按当前语速与儿童停顿自动换算并显示 **`mm:ss` 估算播放时间**（悬停显示精确词数）；
  - 导入音频并转写完成后，可直接在胶囊上切换 **`原音` / `TTS`** 模式。
- **醒目转写状态**：刚导入音频且正文为空时，阅读区居中显示大号转写状态卡与「停止转写」按钮；后台继续转写时底部状态条以 `callout` 大字号清晰提示。
- **macOS 快捷键**：`Space` 播放/暂停、`←` / `→` 上一句/下一句、`⌘,` 打开偏好设置。
- **最近阅读管理**：自动记录阅读进度，支持单条删除（行尾按钮 / 左滑 / 右键）与带二次确认的「清空全部」。

### 偏好设置（原生 4 页签）
集中于 **朗读语音 / 转写与音频 / 外观排版 / 关于** 四个平铺页签，减少嵌套折叠：
- **系统语音**（默认）：支持美式/英式口音与系统音色选择，默认自动避开趣味音色并优先选择自然英语声音；儿童模式支持词间停顿与上下文弱读。
- **在线语音**：可选 ElevenLabs（`eleven_flash_v2_5`）或 Deepgram（Aura-2 预设与自定义模型 ID），API Key 仅保存在本机系统钥匙串。
- **内置本地高精度转写**：macOS 直接内置 `Cohere Transcribe 2.0 Nano`（Core ML / Apple Neural Engine）。

> 点词查询使用在线词典与翻译服务，需要设备联网；查询结果会在本次运行期间缓存。

## 环境要求

- Xcode 16.2 或更高版本
- macOS 15+（Apple Silicon）或 iPadOS 18+ 真机（内置 Core ML 高精度转写仅适用于 Apple Silicon macOS）
- 使用系统语音识别回退时，首次需要授予“语音识别”权限

## 编译与运行

1. 使用 Xcode 打开 `ReadAlong.xcodeproj`。
2. 在 Scheme 中选择 `ReadAlong`，并选择 `My Mac` 或 iPad 模拟器/真机。
3. 点击 Run（`⌘R`）编译并启动。

也可在项目根目录通过命令行构建 macOS Release / Debug 版本：

```bash
xcodebuild -project ReadAlong.xcodeproj \
  -scheme ReadAlong \
  -sdk macosx \
  -configuration Release \
  -scmProvider system \
  CODE_SIGNING_ALLOWED=NO build
```

## 打包安装

一条命令构建 Release 并生成 macOS 安装包：

```bash
scripts/package-make.sh           # 生成 build/ReadAlong-<版本>.pkg
scripts/package-make.sh install   # 生成后安装到 /Applications（需要管理员密码）
```

生成的安装包未做 Developer ID 签名与公证，仅适合本机或内部分发；对外分发需另行签名并公证。

## TTS 朗读引擎

在「偏好设置 → 朗读语音」中可选择「系统语音」「ElevenLabs」或「Deepgram」：

- **系统语音**：默认自动选择高质量或自然英语声音；可在「系统设置 → 辅助功能 → 朗读内容 → 系统声音」中下载 Enhanced / Premium 英语声音以获得更自然听感。儿童模式下逐词朗读并按设定停顿，常见功能词应用上下文弱读。
- **ElevenLabs**：填入 API Key 与 Voice ID（支持免费方案示例声音 Sarah / George），API Key 保存在钥匙串；儿童模式按词时间戳补足词间停顿，失败时自动回退至系统语音。
- **Deepgram**：填入 API Key 并从 Aura-2 预设中选择声音或填写自定义模型 ID，当前不支持逐词时间戳与词间停顿，失败时自动回退至系统语音。

## 本地高精度转写

macOS 使用 `FluidAudio` + `Cohere Transcribe 2.0 Nano`（Core ML / Apple Neural Engine）在应用内完成本地高精度转写。Core ML 模型（约 558 MB，已入 `.gitignore`，需本地放置于 `ReadAlong/Models/cohere-transcribe-2.0-nano-coreml`）随 macOS 应用直接打包在 `.app/Contents/Resources/Models/cohere-transcribe-2.0-nano-coreml`，开箱即用且完全离线，不需要首次下载、安装 Python、配置运行时路径或额外对齐模型。若本地转写失败，ReadAlong 会自动改用系统语音识别；系统结果可能没有精确的逐词同步。

iPad 使用系统语音识别。

## 相关文档

- [UI 优化方案与实施记录](docs/ui-refresh-proposal.md)
- [系统 TTS 与 Qwen3-TTS 同机对照记录（含 Core ML ASR 复核）](docs/tts-system-vs-qwen-comparison.md)
- [Qwen3-TTS 本地验证记录](docs/qwen-tts-evaluation.md)

## 开发说明

构建产物和模型权重（`ReadAlong/Models/`）不应提交。提交前请至少执行一次构建验证，并确认 API Key、个人音频与临时模型文件均未被加入 Git。
