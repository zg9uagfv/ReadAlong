# ReadAlong · 英语伴读

一个使用原生 SwiftUI 打造的英语伴读应用，同时支持 macOS 与 iPad。导入文章或音频后，可边听边读、逐句跟读，并获得逐词高亮、点词查义与本地中文翻译支持。

## 功能图解

### 1. 沉浸阅读、大屏轻纸页卡片与悬浮播放胶囊
- **文档 / 音频标题头**：阅读区顶部展示文件名/标题及来源、时长、词数元信息。
- **全尺寸与分辨率自适应**：基于 `GeometryReader` 与 `displayScale` 自动适配 iPhone、iPad、14–16 寸笔记本与 27 寸及以上高分屏；大屏（`>= 960pt`）呈现轻纸页圆角阅读卡片与 1 物理像素细线描边，小屏（`< 960pt`）自动去框全宽铺满；超长无空格词（如 URL）自动词内折行。
- **零延迟点词与按句点播**：单击任意单词直接弹窗查义（音标、英英/英汉释义与发音），右键可高亮标记或从本句朗读；任意句子左侧悬停显示 `▶` 按钮，一键从句首跟读。
- **单行悬浮播放胶囊**：文本/TTS 模式按语速与儿童停顿实时换算为 `mm:ss` 估算时长（悬停显示精确词数）；原音频模式支持前后 15 秒、A-B 循环精听与胶囊直切 `原音 / TTS`；支持 macOS 快捷键 `Space`（播放/暂停）、`←`/`→`（上一句/下一句）、`⌘,`（偏好设置）。
- **本地中文翻译**：点击顶栏「译」按句显示苹果本地 Translation 翻译，不向第三方发送文章。

![主阅读界面与悬浮播放胶囊](docs/images/reader-main.png)

### 2. 8 套护眼主题与快捷设置弹窗
- 点击顶栏右上角 `...` 即可快速切换 **8 套护眼主题**（4 浅：温润纸感 / 纯净极简白 / 护眼豆沙绿 / 复古书页；4 深：深空夜读 / 北欧冷灰 / 暖咖书房 / 纯黑墨夜），并即时调节字号、字体、「儿童慢速模式」与「聚焦当前句」。

![快捷设置弹窗与 8 套主题色块](docs/images/quick-settings.png)

### 3. 文本编辑与一键导入 / 粘贴
- 点击顶栏铅笔图标进入编辑视图，可直接输入、粘贴或通过顶栏菜单导入 `.txt` / `.md` / 音频文件及自动排版；空编辑页提供「导入文件或音频」与「从剪贴板粘贴」快捷入口，点击「开始阅读」即刻进入伴读模式。

![文本编辑界面](docs/images/editor-view.png)

### 4. 最近阅读管理（续读、单条删除与清空）
- 点击顶栏时钟图标打开「最近阅读」，自动记录每篇文章的续读词位置与时间；支持单条删除（行尾垃圾桶按钮、左滑删除、右键菜单）及顶栏「清空」（带二次确认弹窗）。

![最近阅读管理](docs/images/recent-articles.png)

### 5. 偏好设置

在 macOS 阅读窗口按 `⌘,` 打开偏好设置。顶部的四个标签同时显示图标和名称，点击标签即可切换页面。

#### 朗读语音

选择系统语音、ElevenLabs 或 Deepgram，按需要调节语速。使用系统语音时，可以选择美式或英式口音。开启儿童慢速模式后，可直接输入每个单词后的停顿秒数。听导入的音频时，切换到 TTS 即可按这个节奏跟读。

![朗读语音页中的口音选择、语速和单词间停顿](docs/images/preferences-speech.png)

#### 转写与音频

在 Apple Silicon Mac 上，打开「使用内置 Core ML 高精度转写」后，应用会使用随包提供的 Cohere Transcribe 2.0 Nano 离线识别音频。模型返回逐词时间戳，播放原音时正文随之高亮。若本地转写失败，应用会尝试系统语音识别。

![转写与音频页中的 Core ML 开关、模型名称和运行方式](docs/images/preferences-transcription.png)

#### 外观排版

从八套主题中选择阅读底色和高亮色，再选择系统、衬线、圆体或等宽字体。拖动字号滑块，可在下方例句中预览效果。

![外观排版页中的主题色块、字体选择和字号预览](docs/images/preferences-appearance.png)

#### 关于

在「关于」查看当前版本、构建号和更新日志。图中为 ReadAlong 2.6（构建 1）。

![关于页显示 ReadAlong 2.6 和各版本的更新记录](docs/images/preferences-about.png)

> 点词查询使用在线词典与翻译服务，需要设备联网；查询结果会在本次运行期间缓存。

## 环境要求

- Xcode 16.2 或更高版本
- macOS 15+（Apple Silicon）或 iPadOS 18+ 真机（内置 Core ML 高精度转写仅适用于 Apple Silicon macOS）
- 使用系统语音识别回退时，首次需要授予“语音识别”权限

## 编译与运行

1. 使用 Xcode 打开 `ReadAlong.xcodeproj`。
2. 在 Scheme 中选择 `ReadAlong`，并选择 `My Mac` 或 iPad 模拟器/真机。
3. 点击 Run（`⌘R`）编译并启动。

也可在项目根目录通过命令行构建 macOS Release 版本：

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

## 本地高精度转写说明

macOS 使用 `FluidAudio` + `Cohere Transcribe 2.0 Nano`（Core ML / Apple Neural Engine）在应用内完成本地高精度转写。Core ML 模型（约 558 MB，已入 `.gitignore`，本地放置于 `ReadAlong/Models/cohere-transcribe-2.0-nano-coreml`）随 macOS 应用直接打包在 `.app/Contents/Resources/Models/cohere-transcribe-2.0-nano-coreml`，开箱即用且完全离线。若本地转写失败，ReadAlong 会自动改用系统语音识别；系统结果可能没有精确的逐词同步。iPad 使用系统语音识别。

## 相关文档

- [UI 优化方案与实施记录](docs/ui-refresh-proposal.md)
- [系统 TTS 与 Qwen3-TTS 同机对照记录（含 Core ML ASR 复核）](docs/tts-system-vs-qwen-comparison.md)
- [Qwen3-TTS 本地验证记录](docs/qwen-tts-evaluation.md)

## 开发说明

构建产物和模型权重（`ReadAlong/Models/`）不应提交。提交前请至少执行一次构建验证，并确认 API Key、个人音频与临时模型文件均未被加入 Git。
