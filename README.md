# ReadAlong · 英语伴读

一个使用 SwiftUI 制作的英语伴读应用，同时支持 macOS 与 iPad。导入文章或音频后，可边听边读、跟读，并获得逐词高亮与点词学习支持。

## 功能

- 直接输入或粘贴英文文章
- 单一“选择文件”入口：自动识别 UTF-8/ASCII 文本、Markdown（`.txt`、`.md`、`.markdown`）和系统支持的音频文件；其他类型会给出格式提示
- 音频显示文件名与时长，并提供进度拖动、前后 15 秒、播放/暂停，以及 A-B 循环精听；播放速度与侧栏“语速”实时同步
- A-B 循环的 B 点须比 A 点晚至少 0.3 秒；更换、卸载音频或在原音频与 TTS 之间切换时会自动清除循环
- 连续调节朗读速度
- 开始、暂停、继续、停止及重新朗读
- 点词朗读，并显示音标、英英释义和英汉释义
- 自动整理粘贴文本的空格、换行与英文标点，并按句子排版
- 阅读字体、字号设置；单击句首单词从该句开头朗读并同步进度条，单击其他单词高亮，双击（iPad 上双击触碰）查词
- 可选择设备已安装的英语声音；点词发音使用所选系统声音，按词典式强读朗读单个单词
- 朗读时自动滚动保持当前单词可见；未读文本为黑色，已读文本高亮，当前词额外强调
- 音频按逐词时间戳生成阅读文本，并按语音停顿自动分段；文章与音频均提供统一的播放进度控制
- 音频导入后可立即播放、暂停和拖动进度；识别过程中可随时停止识别，已识别的文字会保留
- 导入音频默认播放原音频；识别完成后可切换为 TTS 朗读识别文字，儿童模式作用于 TTS；纯文本默认使用 TTS
- 转写进行中的说明固定显示在播放区；取消、失败等结束状态以可关闭的短暂提示显示，不会停留在页脚
- 儿童模式为常见功能词应用上下文弱读，避免将冠词 `a` 读成字母名
- 编辑与点词查询合并为同一文章区域；“进入阅读”后可直接点击任意单词
- 主窗口提供偏好设置入口，集中管理 TTS、儿童模式、字体与字号；TTS 默认使用系统语音，也可选 ElevenLabs 或 Deepgram
- 中文翻译使用苹果本地翻译功能，不会将文章发送至第三方服务
- macOS 可调用本地 Cohere Transcribe 2.0 Nano（Core ML / ANE）高精度转写，并将原生词级时间戳用于逐词高亮与进度同步

> 点词查询使用在线词典与翻译服务，需要设备联网；查询结果会在本次运行期间缓存。

## 环境要求

- Xcode 16.2 或更高版本
- macOS 15+（Apple Silicon）或 iPadOS 18+ 真机（本地高精度转写仅适用于 Apple Silicon macOS）
- 音频转写首次使用时需要授予“语音识别”权限

## 编译与运行

1. 使用 Xcode 打开 `ReadAlong.xcodeproj`。
2. 在 Scheme 中选择 `ReadAlong`，并选择 `My Mac` 或 iPad 模拟器/真机。
3. 点击 Run（`⌘R`）编译并启动。

也可在项目根目录通过命令行构建 macOS Debug 版本：

```bash
xcodebuild -project ReadAlong.xcodeproj \
  -scheme ReadAlong \
  -sdk macosx \
  -configuration Debug \
  CODE_SIGNING_ALLOWED=NO build
```

## 打包安装

一条命令构建 Release 并生成 macOS 安装包：

```bash
scripts/package-make.sh           # 生成 build/ReadAlong-<版本>.pkg
scripts/package-make.sh install   # 生成后安装到 /Applications（需要管理员密码）
```

生成的安装包未做 Developer ID 签名与公证，仅适合本机或内部分发；对外分发需另行签名并公证。

## 文件导入

点击“选择文件”后，应用会自动识别：

- 文本：`.txt`
- Markdown：`.md`、`.markdown`
- 音频：系统支持的格式，例如 `.mp3`、`.m4a`、`.wav`

其他类型会显示格式提示。文本会进入编辑器；音频会显示播放器并将转写结果写入阅读区。

## TTS 朗读引擎

在“偏好设置 → TTS 发音”中，先从“朗读引擎”选择“系统语音”、“ElevenLabs”或“Deepgram”；新安装或没有保存过选择时，默认使用“系统语音”。

选择“系统语音”时，可设置“英语口音”（美式或英式）和设备已安装的系统声音。选择 ElevenLabs 或 Deepgram 时，界面不会显示“英语口音”：这两种在线服务各自使用其声音配置；ElevenLabs 会沿用已保存的美式或英式 Voice ID 设置。

### ElevenLabs

在 ElevenLabs 账号中创建 API Key 后，选择“ElevenLabs”并填入 API Key。美式 Sarah 和英式 George 是已验证可在免费方案通过 API 使用的示例声音；也可从 My Voices 复制其他可用声音的 Voice ID。默认模型为 `eleven_flash_v2_5`。API Key 保存在系统钥匙串，朗读文本会发送至 ElevenLabs 并消耗账户额度；连接失败时会提示并改用系统声音。免费方案不能通过 API 使用 Voice Library 声音。

儿童模式使用所选 ElevenLabs 声音以较慢语速按约 25–50 词合成语段，再在本机按词时间戳补足设定的词间停顿；改变停顿时长从下一段生效。长文章会消耗更多额度，单词高亮跟随处理后的时间戳。若时间戳无法用于本机处理，该段自然连读并提示；若在线合成失败，则改用系统语音逐词朗读，每个词结束后按设定时长停顿。直接使用系统语音时也采用逐词朗读。关闭儿童模式时，普通朗读会将全文一次发送给 ElevenLabs。在线朗读的语速在下次开始时生效。

### Deepgram

选择“Deepgram”后，填入 Deepgram API Key，并从 Aura-2 英语声音预设中选择声音，或手动填写模型 / Voice ID。API Key 保存在系统钥匙串；朗读文本会发送至 Deepgram 并消耗账户额度。Deepgram 当前不提供逐词时间戳和词间停顿，儿童模式下会按自然语流分段合成；连接或合成失败时会提示并改用系统语音。

## 本地高精度转写

macOS 使用 FluidAudio + Cohere Transcribe 2.0 Nano（Core ML / Apple Neural Engine）在应用内完成本地高精度转写。Core ML 模型（约 558 MB）随 macOS 应用直接打包在 `.app/Contents/Resources/Models/cohere-transcribe-2.0-nano-coreml`，开箱即用且完全离线，不需要首次下载、安装 Python、配置运行时路径或额外对齐模型。若本地转写失败，ReadAlong 会自动改用系统语音识别；系统结果可能没有精确的逐词同步。

iPad 使用系统语音识别。

## 开发说明

构建产物和模型缓存不应提交。提交前请至少执行一次 Debug 构建，并确认 API Key、个人音频与临时模型文件均未被加入 Git。
