import SwiftUI

struct PreferencesView: View {
    @ObservedObject var localWhisperConfiguration: LocalWhisperConfiguration
    @ObservedObject var elevenLabsSpeechConfiguration: ElevenLabsSpeechConfiguration
    @Binding var accent: EnglishAccent
    @Binding var selectedVoiceIdentifier: String
    @Binding var speed: Double
    @Binding var childMode: Bool
    @Binding var wordPause: Double
    @Binding var fontStyle: DisplayFontStyle
    @Binding var fontSize: Double
    @Binding var themeMode: String
    @ObservedObject private var l10n = LocalizationManager.shared
    @State private var isUsingCustomDeepgramModel = false
    @State private var selectedTab: PreferencesTab = .speech

    private enum PreferencesTab: String, CaseIterable, Identifiable {
        case speech
        case transcription
        case appearance
        case about

        var id: Self { self }

        var title: String {
            switch self {
            case .speech: return L10n.t("朗读语音", "Speech")
            case .transcription: return L10n.t("转写与音频", "Audio")
            case .appearance: return L10n.t("外观排版", "Appearance")
            case .about: return L10n.t("关于", "About")
            }
        }

        var systemImage: String {
            switch self {
            case .speech: return "speaker.wave.2"
            case .transcription: return "waveform"
            case .appearance: return "textformat.size"
            case .about: return "info.circle"
            }
        }
    }

    private var deepgramVoicePresets: [DeepgramVoicePreset] {
        [
            .init(id: "aura-2-thalia-en", name: l10n.t("Thalia · 清晰、有活力", "Thalia · Clear, Energetic")),
            .init(id: "aura-2-andromeda-en", name: l10n.t("Andromeda · 随和、自然", "Andromeda · Casual, Natural")),
            .init(id: "aura-2-helena-en", name: l10n.t("Helena · 亲切、温暖", "Helena · Caring, Warm")),
            .init(id: "aura-2-apollo-en", name: l10n.t("Apollo · 自信、自然", "Apollo · Confident, Natural")),
            .init(id: "aura-2-arcas-en", name: l10n.t("Arcas · 平稳、清晰", "Arcas · Smooth, Clear")),
            .init(id: "aura-2-aries-en", name: l10n.t("Aries · 温暖、有活力", "Aries · Warm, Energetic")),
            .init(id: "aura-2-amalthea-en", name: "Amalthea"),
            .init(id: "aura-2-asteria-en", name: "Asteria"),
            .init(id: "aura-2-athena-en", name: "Athena"),
            .init(id: "aura-2-atlas-en", name: "Atlas"),
            .init(id: "aura-2-aurora-en", name: "Aurora"),
            .init(id: "aura-2-callisto-en", name: "Callisto"),
            .init(id: "aura-2-cora-en", name: "Cora"),
            .init(id: "aura-2-cordelia-en", name: "Cordelia"),
            .init(id: "aura-2-delia-en", name: "Delia"),
            .init(id: "aura-2-draco-en", name: "Draco"),
            .init(id: "aura-2-electra-en", name: "Electra"),
            .init(id: "aura-2-hera-en", name: "Hera"),
            .init(id: "aura-2-iris-en", name: "Iris"),
            .init(id: "aura-2-luna-en", name: "Luna"),
            .init(id: "aura-2-odysseus-en", name: "Odysseus"),
            .init(id: "aura-2-orion-en", name: "Orion"),
            .init(id: "aura-2-orpheus-en", name: "Orpheus"),
            .init(id: "aura-2-zeus-en", name: "Zeus")
        ]
    }

    private var deepgramVoiceSelection: Binding<String> {
        Binding(
            get: {
                !isUsingCustomDeepgramModel
                    && deepgramVoicePresets.contains(where: { $0.id == elevenLabsSpeechConfiguration.deepgramModelID })
                    ? elevenLabsSpeechConfiguration.deepgramModelID
                    : "custom"
            },
            set: { selected in
                isUsingCustomDeepgramModel = selected == "custom"
                if selected != "custom" {
                    elevenLabsSpeechConfiguration.deepgramModelID = selected
                }
            }
        )
    }

    var body: some View {
        VStack(spacing: 0) {
            tabBar
            Divider()
            Group {
                switch selectedTab {
                case .speech:
                    speechTab
                case .transcription:
                    transcriptionTab
                case .appearance:
                    appearanceTab
                case .about:
                    aboutTab
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .font(.body)
        .tint(ReaderTheme.primary)
        .navigationTitle(l10n.t("偏好设置", "Preferences"))
    }

    private var tabBar: some View {
        HStack(spacing: 6) {
            ForEach(PreferencesTab.allCases) { tab in
                let isSelected = selectedTab == tab
                Button {
                    selectedTab = tab
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: tab.systemImage)
                            .font(.system(size: 12, weight: .semibold))
                        Text(tab.title)
                            .font(.system(size: 13, weight: isSelected ? .semibold : .medium))
                            .fixedSize(horizontal: true, vertical: false)
                    }
                    .foregroundStyle(isSelected ? ReaderTheme.primary : .secondary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(
                        isSelected ? ReaderTheme.primary.opacity(0.14) : Color.clear,
                        in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                    )
                    .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .center)
    }

    private var speechTab: some View {
        Form {
            Section(l10n.t("朗读引擎", "Speech Engine")) {
                Picker(l10n.t("引擎", "Engine"), selection: $elevenLabsSpeechConfiguration.provider) {
                    ForEach(SpeechProvider.allCases) { provider in
                        Text(provider.title).tag(provider)
                    }
                }
                .pickerStyle(.menu)

                if elevenLabsSpeechConfiguration.provider == .elevenLabs {
                    settingField("API Key", secureValue: $elevenLabsSpeechConfiguration.apiKey)
                    settingField(l10n.t("美式 Voice ID", "US Voice ID"), value: $elevenLabsSpeechConfiguration.americanVoiceID)
                    settingField(l10n.t("英式 Voice ID", "UK Voice ID"), value: $elevenLabsSpeechConfiguration.britishVoiceID)
                    settingField(l10n.t("模型 ID", "Model ID"), value: $elevenLabsSpeechConfiguration.modelID)
                    Button(l10n.t("填入免费示例声音", "Use Free Sample Voices")) {
                        elevenLabsSpeechConfiguration.useSampleVoices()
                    }
                    .buttonStyle(ReaderOutlinedButtonStyle(isBlackTheme: ReaderTheme.isBlackTheme))
                    if elevenLabsSpeechConfiguration.settings(for: accent) == nil {
                        Label(
                            l10n.t("请填写 API Key 和当前口音对应的 Voice ID。", "Enter your API key and a Voice ID for the selected accent."),
                            systemImage: "exclamationmark.triangle"
                        )
                            .font(.caption)
                            .foregroundStyle(.orange)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Text(l10n.t("API Key 保存在本机钥匙串；Voice ID 可从 My Voices 复制。", "API key is stored in the local Keychain; copy Voice IDs from My Voices."))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                } else if elevenLabsSpeechConfiguration.provider == .deepgram {
                    settingField("API Key", secureValue: $elevenLabsSpeechConfiguration.deepgramAPIKey)
                    Picker(l10n.t("Deepgram 声音", "Deepgram Voice"), selection: deepgramVoiceSelection) {
                        ForEach(deepgramVoicePresets) { voice in
                            Text(voice.name).tag(voice.id)
                        }
                        Divider()
                        Text(l10n.t("自定义模型 ID…", "Custom Model ID…")).tag("custom")
                    }
                    .pickerStyle(.menu)
                    if deepgramVoiceSelection.wrappedValue == "custom" {
                        settingField(l10n.t("模型 / Voice ID", "Model / Voice ID"), value: $elevenLabsSpeechConfiguration.deepgramModelID)
                    } else {
                        Text(elevenLabsSpeechConfiguration.deepgramModelID)
                            .font(.caption.monospaced())
                            .foregroundStyle(.secondary)
                    }
                    if elevenLabsSpeechConfiguration.deepgramSettings() == nil {
                        Label(
                            l10n.t("请填写 Deepgram API Key 和模型名称。", "Enter your Deepgram API key and model name."),
                            systemImage: "exclamationmark.triangle"
                        )
                            .font(.caption)
                            .foregroundStyle(.orange)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Text(l10n.t("可从预设中选择 Aura-2 英语声音，也可切换到自定义模型 ID。API Key 保存在本机钥匙串。", "Choose a preset Aura-2 English voice or switch to a custom model ID. API key is stored in the local Keychain."))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    Picker(l10n.t("英语口音", "Accent"), selection: $accent) {
                        ForEach(EnglishAccent.allCases) { item in
                            Text(item.title).tag(item)
                        }
                    }
                    .pickerStyle(.segmented)

                    Picker(l10n.t("系统声音", "System Voice"), selection: $selectedVoiceIdentifier) {
                        Text(l10n.t("自动选择自然音色", "Automatic (Highest Quality)")).tag("")
                        // 教学播放的所有路径（含「用户选定声音」层与各级回退）统一
                        // 排除新奇声音，见 `EnglishVoiceOption.isNoveltyVoice` 文档
                        // 注释；选择器同步隐藏，避免用户选中一个播放时会被静默
                        // 忽略的声音（第三轮评审发现 4.3 的处置决定）。
                        ForEach(EnglishVoiceOption.available(for: accent).filter { !$0.isNoveltyVoice }) { voice in
                            Text(voice.displayName).tag(voice.identifier)
                        }
                    }

                    Label(
                        hasHighQualityVoice
                            ? l10n.t("已检测到高质量 Enhanced / Premium 英语声音", "High-quality Enhanced / Premium English voices detected")
                            : l10n.t(
                                "可在「系统设置 → 辅助功能 → 朗读内容 → 系统声音」下载 Enhanced / Premium 英语声音以获得更自然听感",
                                "Download Enhanced / Premium English voices in System Settings → Accessibility → Spoken Content → System Voice for more natural speech"
                            ),
                        systemImage: hasHighQualityVoice ? "checkmark.circle" : "arrow.down.circle"
                    )
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                }
            }

            Section(l10n.t("语速与儿童模式", "Speed & Child Mode")) {
                LabeledContent(l10n.t("语速", "Speed")) {
                    HStack {
                        Slider(value: $speed, in: 0.18...0.68, step: 0.01)
                        HStack(spacing: 2) {
                            TextField(
                                "",
                                value: speedMultiplier,
                                format: .number.precision(.fractionLength(0...2))
                            )
                            .textFieldStyle(.roundedBorder)
                            .multilineTextAlignment(.trailing)
                            .monospacedDigit()
                            .frame(width: 52)
                            .accessibilityLabel(l10n.t("语速倍率", "Speed multiplier"))
                            Text("×")
                        }
                        .frame(width: 64, alignment: .trailing)
                    }
                }

                Toggle(l10n.t("启用儿童慢速模式", "Enable Child Slow Mode"), isOn: $childMode)

                if childMode {
                    LabeledContent(l10n.t("单词间停顿", "Word Pause")) {
                        HStack {
                            Slider(value: $wordPause, in: 0.0...2.0, step: 0.5)
                            HStack(spacing: 2) {
                                TextField("", value: wordPauseInput, format: .number.precision(.fractionLength(0...2)))
                                    .textFieldStyle(.roundedBorder)
                                    .multilineTextAlignment(.trailing)
                                    .monospacedDigit()
                                    .frame(width: 52)
                                    .accessibilityLabel(l10n.t("单词间停顿秒数", "Pause between words in seconds"))
                                Text(l10n.t("秒", "s"))
                            }
                            .frame(width: 64, alignment: .trailing)
                        }
                    }
                }

                Text(elevenLabsSpeechConfiguration.provider == .elevenLabs
                    ? l10n.t(
                        "先合成整段语音，再在本机按时间戳补足词间停顿；当前段的调整从下一段生效。",
                        "Synthesizes full segments first, then inserts word pauses locally using timestamps; changes apply from the next segment."
                    )
                    : elevenLabsSpeechConfiguration.provider == .deepgram
                    ? l10n.t(
                        "Deepgram 按自然语流分段合成；目前不支持逐词时间戳和词间停顿。",
                        "Deepgram synthesizes natural speech segments; word-level timestamps and pauses are not supported."
                    )
                    : l10n.t(
                        "系统语音逐词朗读，每个词结束后按设定时长停顿。导入音频时请切至“TTS”模式生效。",
                        "System speech reads word by word with the configured pause after each word. Switch to TTS mode for imported audio."
                    ))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .formStyle(.grouped)
        .scrollContentBackground(.hidden)
        .background(ReaderCanvasBackground(themeMode: themeMode))
    }

    private var transcriptionTab: some View {
        Form {
            Section(l10n.t("本地高精度转写（macOS）", "Local High-Accuracy Transcription (macOS)")) {
                Toggle(
                    l10n.t("使用内置 Core ML 高精度转写", "Use Bundled Core ML Transcription"),
                    isOn: $localWhisperConfiguration.localWhisperEnabled
                )
                LabeledContent(l10n.t("推理模型", "Model"), value: "Cohere Transcribe 2.0 Nano")
                LabeledContent(
                    l10n.t("运行方式", "Runtime"),
                    value: l10n.t("Core ML / Apple Neural Engine（离线内置）", "Core ML / Apple Neural Engine (Bundled Offline)")
                )
                Text(l10n.t(
                    "模型已直接打包在应用内，开箱即用且完全离线，无需首次下载或 Python 环境，并自带逐词时间戳用于精准高亮。若本地转写失败，会自动回退至系统语音识别。",
                    "The model is bundled inside the app for instant offline use without downloads or Python, providing word-level timestamps for accurate highlighting. Falls back to system speech recognition if local transcription fails."
                ))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .formStyle(.grouped)
        .scrollContentBackground(.hidden)
        .background(ReaderCanvasBackground(themeMode: themeMode))
    }

    private var appearanceTab: some View {
        Form {
            Section(l10n.t("界面语言", "Interface Language")) {
                Picker(l10n.t("界面语言", "Interface Language"), selection: $l10n.language) {
                    ForEach(AppLanguage.allCases) { item in
                        Text(item.displayName(in: l10n.resolved)).tag(item)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(maxWidth: .infinity)
            }

            Section(l10n.t("界面主题", "Theme")) {
                VStack(alignment: .leading, spacing: 10) {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 8) {
                        ForEach(ReaderThemeMode.allCases, id: \.rawValue) { mode in
                            themeOption(mode.title, mode: mode)
                        }
                    }
                    Text(ReaderThemeMode.normalized(themeMode).description)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.vertical, 4)
            }

            Section(l10n.t("阅读排版", "Typography")) {
                Picker(l10n.t("字体", "Font"), selection: $fontStyle) {
                    ForEach(DisplayFontStyle.allCases) { style in
                        Text(style.title).tag(style)
                    }
                }
                .pickerStyle(.segmented)

                LabeledContent(l10n.t("字号", "Font Size")) {
                    HStack {
                        Slider(value: $fontSize, in: 14...34, step: 1)
                        Text("\(Int(fontSize)) pt")
                            .monospacedDigit()
                            .frame(width: 52, alignment: .trailing)
                    }
                }

                Text("The quick brown fox jumps over the lazy dog.")
                    .font(.system(size: min(fontSize, 26), design: fontStyle.design))
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.vertical, 6)
            }
        }
        .formStyle(.grouped)
        .scrollContentBackground(.hidden)
        .background(ReaderCanvasBackground(themeMode: themeMode))
    }

    private var aboutTab: some View {
        Form {
            Section {
                HStack(spacing: 12) {
                    Image(systemName: "book.pages.fill")
                        .font(.title2)
                        .foregroundStyle(brandColor)
                        .frame(width: 44, height: 44)
                        .background(brandColor.opacity(0.12), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(l10n.t("ReadAlong · 英语伴读", "ReadAlong · English Companion"))
                            .font(.headline)
                        Text(l10n.t("版本 \(appVersion)（构建 \(buildNumber)）", "Version \(appVersion) (Build \(buildNumber))"))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Text("EN")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(ReaderTheme.primary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(ReaderTheme.badgeSurface, in: Capsule())
                }
                .padding(.vertical, 4)
            }

            Section(l10n.t("更新日志", "Changelog")) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(l10n.t("版本 2.6", "Version 2.6"))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(brandColor)
                    changelogRow(l10n.t(
                        "阅读区新增文档/音频标题头、按句悬停播放按钮与零延迟单击查词",
                        "Added document/audio header, per-sentence hover play buttons, and instant click-to-lookup"
                    ))
                    changelogRow(l10n.t(
                        "转写进行中升级为居中大字号状态卡片，文本播放进度统一为 mm:ss 估算时间",
                        "Upgraded transcription progress to a centered status card and unified playback progress to mm:ss"
                    ))
                    changelogRow(l10n.t(
                        "悬浮播放胶囊支持原音/TTS 快捷切换与键盘快捷键（Space / ← → / ⌘,）",
                        "Floating playback capsule supports Original/TTS switching and keyboard shortcuts (Space / ← → / ⌘,)"
                    ))
                    changelogRow(l10n.t(
                        "偏好设置重构为分页签并支持中/英文双语切换，本地高精度转写升级为内置 Core ML 运行时",
                        "Redesigned Preferences with tabbed navigation and Chinese/English bilingual UI; upgraded local transcription to bundled Core ML"
                    ))
                    Divider()
                    Text(l10n.t("版本 2.5", "Version 2.5"))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(brandColor)
                    changelogRow(l10n.t(
                        "音频导入后可立即播放、暂停与拖动进度，识别中途可停止并保留已识别文字",
                        "Imported audio plays immediately with scrubbing; transcription can be stopped while keeping recognized text"
                    ))
                    changelogRow(l10n.t(
                        "导入音频默认播放原音频，识别完成后可切换为 TTS 朗读识别文字",
                        "Imported audio plays original audio by default, with option to switch to TTS reading"
                    ))
                    changelogRow(l10n.t(
                        "语音设置支持直接输入数值",
                        "Speech speed and pause settings support direct numeric input"
                    ))
                    Divider()
                    Text(l10n.t("版本 2.4", "Version 2.4"))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(brandColor)
                    changelogRow(l10n.t(
                        "全新名称：ReadAlong · 英语伴读",
                        "Renamed to ReadAlong"
                    ))
                    changelogRow(l10n.t(
                        "中文翻译改为仅使用苹果本地翻译",
                        "Chinese translation now uses Apple on-device Translation exclusively"
                    ))
                }
                .padding(.vertical, 4)
            }

            Section(l10n.t("词典数据与许可", "Dictionary data and license")) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(l10n.t(
                        "离线美式音标来自 Open English Pronouncing Dictionary（OpenEPD），固定版本 f701f62f。数据按 CC BY-SA 4.0 提供。上游数据包括 Misaki（Apache 2.0）、CMUdict（BSD 风格许可）、WikiPron（含 Wiktionary 的 CC BY-SA 数据）和 wordfreq（MIT）。ReadAlong 随附的 OpenEPD 数据文件未修改；其中 read、beautiful、playground、uncomfortable 四个词在应用层使用经剑桥美式词典人工校对的发音覆盖，属应用层覆盖，不修改数据文件。",
                        "Offline US pronunciations are from the Open English Pronouncing Dictionary (OpenEPD), pinned at f701f62f. The dataset is provided under CC BY-SA 4.0. Upstream sources include Misaki (Apache 2.0), CMUdict (BSD-style), WikiPron (including CC BY-SA Wiktionary data), and wordfreq (MIT). The OpenEPD data file bundled with ReadAlong is unmodified; for four words (read, beautiful, playground, uncomfortable) the app applies a human-checked override verified against the Cambridge US dictionary — an app-level override that does not modify the dataset."
                    ))
                    Link("OpenEPD", destination: URL(string: "https://github.com/JackDanger/open-english-pronouncing-dictionary")!)
                    Link("CC BY-SA 4.0", destination: URL(string: "https://creativecommons.org/licenses/by-sa/4.0/")!)
                    Text("Phonics sounds: Phonicademy (phonicademy.com)")
                    Link("Phonicademy audio license", destination: URL(string: "https://phonicademy.com/audio-license")!)
                }
                .font(.footnote)
            }
        }
        .formStyle(.grouped)
        .scrollContentBackground(.hidden)
        .background(ReaderCanvasBackground(themeMode: themeMode))
    }

    private var speedMultiplier: Binding<Double> {
        Binding(
            get: { speed / 0.45 },
            set: { multiplier in
                speed = min(max(multiplier * 0.45, 0.18), 0.68)
            }
        )
    }

    private func themeOption(_ title: String, mode: ReaderThemeMode) -> some View {
        let palette = ReaderThemePalette.palette(for: themeMode)
        let swatch = ReaderThemePalette.palette(for: mode.rawValue)
        let isSelected = ReaderThemeMode.normalized(themeMode) == mode
        return Button {
            themeMode = mode.rawValue
            ReaderTheme.setMode(mode.rawValue)
        } label: {
            VStack(spacing: 6) {
                ZStack(alignment: .bottomTrailing) {
                    Circle()
                        .fill(swatch.bgTop)
                        .frame(width: 24, height: 24)
                        .overlay {
                            Circle()
                                .stroke(swatch.canvasText.opacity(0.24), lineWidth: 0.75)
                        }
                    Circle()
                        .fill(swatch.accent)
                        .frame(width: 9, height: 9)
                        .overlay {
                            Circle().stroke(swatch.bgTop, lineWidth: 1)
                        }
                }
                HStack(spacing: 3) {
                    if isSelected {
                        Image(systemName: "checkmark")
                            .font(.system(size: 9, weight: .bold))
                    }
                    Text(title)
                        .font(.caption.weight(isSelected ? .semibold : .medium))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                .padding(.horizontal, 4)
            }
            .frame(maxWidth: .infinity, minHeight: 58)
            .foregroundStyle(isSelected ? palette.canvasText : palette.secondaryText)
            .background(isSelected ? palette.accent.opacity(0.16) : palette.hoverSurface, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(isSelected ? palette.accent.opacity(0.65) : palette.capsuleBorder, lineWidth: 1)
            }
            .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private func settingField(_ title: String, value: Binding<String>) -> some View {
        LabeledContent(title) {
            TextField(title, text: value)
                .textFieldStyle(.roundedBorder)
                .frame(maxWidth: 280)
        }
    }

    @ViewBuilder
    private func settingField(_ title: String, secureValue: Binding<String>) -> some View {
        LabeledContent(title) {
            SecureField(title, text: secureValue)
                .textFieldStyle(.roundedBorder)
                .frame(maxWidth: 280)
        }
    }

    private var wordPauseInput: Binding<Double> {
        Binding(
            get: { wordPause },
            set: { pause in
                wordPause = min(max(pause, 0), 2)
            }
        )
    }

    private var hasHighQualityVoice: Bool {
        // 新奇声音在播放的所有路径被排除（见 `EnglishVoiceOption.isNoveltyVoice`），
        // 高质量提示只统计非新奇声音，避免「已检测到高质量声音」实际不可用
        // （第四轮评审低严重度附注）。
        EnglishVoiceOption.available(for: accent).contains {
            !$0.isNoveltyVoice && ($0.quality == .enhanced || $0.quality == .premium)
        }
    }

    private var appVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? l10n.t("开发版", "Dev")
    }

    private var brandColor: Color {
        ReaderTheme.primary
    }

    private var buildNumber: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "—"
    }

    private func changelogRow(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "checkmark.circle.fill")
                .font(.callout)
                .foregroundStyle(.secondary)
                .symbolRenderingMode(.hierarchical)
                .padding(.top, 2)
            Text(text)
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

private struct DeepgramVoicePreset: Identifiable {
    let id: String
    let name: String
}
