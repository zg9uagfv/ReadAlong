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
    @State private var isUsingCustomDeepgramModel = false
    @State private var selectedTab: PreferencesTab = .speech

    private enum PreferencesTab: String, CaseIterable, Identifiable {
        case speech = "朗读语音"
        case transcription = "转写与音频"
        case appearance = "外观排版"
        case about = "关于"

        var id: Self { self }

        var systemImage: String {
            switch self {
            case .speech: return "speaker.wave.2"
            case .transcription: return "waveform"
            case .appearance: return "textformat.size"
            case .about: return "info.circle"
            }
        }
    }

    private let deepgramVoicePresets: [DeepgramVoicePreset] = [
        .init(id: "aura-2-thalia-en", name: "Thalia · 清晰、有活力"),
        .init(id: "aura-2-andromeda-en", name: "Andromeda · 随和、自然"),
        .init(id: "aura-2-helena-en", name: "Helena · 亲切、温暖"),
        .init(id: "aura-2-apollo-en", name: "Apollo · 自信、自然"),
        .init(id: "aura-2-arcas-en", name: "Arcas · 平稳、清晰"),
        .init(id: "aura-2-aries-en", name: "Aries · 温暖、有活力"),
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
        .navigationTitle("偏好设置")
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
                        Text(tab.rawValue)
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
            Section("朗读引擎") {
                Picker("引擎", selection: $elevenLabsSpeechConfiguration.provider) {
                    ForEach(SpeechProvider.allCases) { provider in
                        Text(provider.title).tag(provider)
                    }
                }
                .pickerStyle(.menu)

                if elevenLabsSpeechConfiguration.provider == .elevenLabs {
                    settingField("API Key", secureValue: $elevenLabsSpeechConfiguration.apiKey)
                    settingField("美式 Voice ID", value: $elevenLabsSpeechConfiguration.americanVoiceID)
                    settingField("英式 Voice ID", value: $elevenLabsSpeechConfiguration.britishVoiceID)
                    settingField("模型 ID", value: $elevenLabsSpeechConfiguration.modelID)
                    Button("填入免费示例声音") {
                        elevenLabsSpeechConfiguration.useSampleVoices()
                    }
                    .buttonStyle(ReaderOutlinedButtonStyle(isBlackTheme: ReaderTheme.isBlackTheme))
                    if elevenLabsSpeechConfiguration.settings(for: accent) == nil {
                        Label("请填写 API Key 和当前口音对应的 Voice ID。", systemImage: "exclamationmark.triangle")
                            .font(.caption)
                            .foregroundStyle(.orange)
                    }
                    Text("API Key 保存在本机钥匙串；Voice ID 可从 My Voices 复制。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else if elevenLabsSpeechConfiguration.provider == .deepgram {
                    settingField("API Key", secureValue: $elevenLabsSpeechConfiguration.deepgramAPIKey)
                    Picker("Deepgram 声音", selection: deepgramVoiceSelection) {
                        ForEach(deepgramVoicePresets) { voice in
                            Text(voice.name).tag(voice.id)
                        }
                        Divider()
                        Text("自定义模型 ID…").tag("custom")
                    }
                    .pickerStyle(.menu)
                    if deepgramVoiceSelection.wrappedValue == "custom" {
                        settingField("模型 / Voice ID", value: $elevenLabsSpeechConfiguration.deepgramModelID)
                    } else {
                        Text(elevenLabsSpeechConfiguration.deepgramModelID)
                            .font(.caption.monospaced())
                            .foregroundStyle(.secondary)
                    }
                    if elevenLabsSpeechConfiguration.deepgramSettings() == nil {
                        Label("请填写 Deepgram API Key 和模型名称。", systemImage: "exclamationmark.triangle")
                            .font(.caption)
                            .foregroundStyle(.orange)
                    }
                    Text("可从预设中选择 Aura-2 英语声音，也可切换到自定义模型 ID。API Key 保存在本机钥匙串。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    Picker("英语口音", selection: $accent) {
                        ForEach(EnglishAccent.allCases) { item in
                            Text(item.rawValue).tag(item)
                        }
                    }
                    .pickerStyle(.segmented)

                    Picker("系统声音", selection: $selectedVoiceIdentifier) {
                        Text("自动选择自然音色").tag("")
                        ForEach(EnglishVoiceOption.available(for: accent)) { voice in
                            Text(voice.displayName).tag(voice.identifier)
                        }
                    }

                    Label(
                        hasHighQualityVoice
                            ? "已检测到高质量 Enhanced / Premium 英语声音"
                            : "可在「系统设置 → 辅助功能 → 朗读内容 → 系统声音」下载 Enhanced / Premium 英语声音以获得更自然听感",
                        systemImage: hasHighQualityVoice ? "checkmark.circle" : "arrow.down.circle"
                    )
                    .font(.caption)
                    .foregroundStyle(.secondary)
                }
            }

            Section("语速与儿童模式") {
                LabeledContent("语速") {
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
                            .accessibilityLabel("语速倍率")
                            Text("×")
                        }
                        .frame(width: 64, alignment: .trailing)
                    }
                }

                Toggle("启用儿童慢速模式", isOn: $childMode)

                if childMode {
                    LabeledContent("单词间停顿") {
                        HStack {
                            Slider(value: $wordPause, in: 0.0...2.0, step: 0.5)
                            HStack(spacing: 2) {
                                TextField("", value: wordPauseInput, format: .number.precision(.fractionLength(0...2)))
                                    .textFieldStyle(.roundedBorder)
                                    .multilineTextAlignment(.trailing)
                                    .monospacedDigit()
                                    .frame(width: 52)
                                    .accessibilityLabel("单词间停顿秒数")
                                Text("秒")
                            }
                            .frame(width: 64, alignment: .trailing)
                        }
                    }
                }

                Text(elevenLabsSpeechConfiguration.provider == .elevenLabs
                    ? "先合成整段语音，再在本机按时间戳补足词间停顿；当前段的调整从下一段生效。"
                    : elevenLabsSpeechConfiguration.provider == .deepgram
                    ? "Deepgram 按自然语流分段合成；目前不支持逐词时间戳和词间停顿。"
                    : "系统语音逐词朗读，每个词结束后按设定时长停顿。导入音频时请切至“TTS”模式生效。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .scrollContentBackground(.hidden)
        .background(ReaderCanvasBackground(themeMode: themeMode))
    }

    private var transcriptionTab: some View {
        Form {
            Section("本地高精度转写（macOS）") {
                Toggle("使用内置 Core ML 高精度转写", isOn: $localWhisperConfiguration.localWhisperEnabled)
                LabeledContent("推理模型", value: "Cohere Transcribe 2.0 Nano")
                LabeledContent("运行方式", value: "Core ML / Apple Neural Engine（离线内置）")
                Text("模型已直接打包在应用内，开箱即用且完全离线，无需首次下载或 Python 环境，并自带逐词时间戳用于精准高亮。若本地转写失败，会自动回退至系统语音识别。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .scrollContentBackground(.hidden)
        .background(ReaderCanvasBackground(themeMode: themeMode))
    }

    private var appearanceTab: some View {
        Form {
            Section("界面主题") {
                VStack(alignment: .leading, spacing: 10) {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 8) {
                        ForEach(ReaderThemeMode.allCases, id: \.rawValue) { mode in
                            themeOption(mode.title, mode: mode)
                        }
                    }
                    Text(ReaderThemeMode.normalized(themeMode).description)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 4)
            }

            Section("阅读排版") {
                Picker("字体", selection: $fontStyle) {
                    ForEach(DisplayFontStyle.allCases) { style in
                        Text(style.rawValue).tag(style)
                    }
                }
                .pickerStyle(.segmented)

                LabeledContent("字号") {
                    HStack {
                        Slider(value: $fontSize, in: 14...34, step: 1)
                        Text("\(Int(fontSize)) pt")
                            .monospacedDigit()
                            .frame(width: 52, alignment: .trailing)
                    }
                }

                Text("The quick brown fox jumps over the lazy dog.")
                    .font(.system(size: min(fontSize, 26), design: fontStyle.design))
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
                        Text("ReadAlong · 英语伴读")
                            .font(.headline)
                        Text("版本 \(appVersion)（构建 \(buildNumber)）")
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

            Section("更新日志") {
                VStack(alignment: .leading, spacing: 8) {
                    Text("版本 2.6")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(brandColor)
                    changelogRow("阅读区新增文档/音频标题头、按句悬停播放按钮与零延迟单击查词")
                    changelogRow("转写进行中升级为居中大字号状态卡片，文本播放进度统一为 mm:ss 估算时间")
                    changelogRow("悬浮播放胶囊支持原音/TTS 快捷切换与键盘快捷键（Space / ← → / ⌘,）")
                    changelogRow("偏好设置重构为原生分页签，本地高精度转写升级为内置 Core ML 运行时")
                    Divider()
                    Text("版本 2.5")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(brandColor)
                    changelogRow("音频导入后可立即播放、暂停与拖动进度，识别中途可停止并保留已识别文字")
                    changelogRow("导入音频默认播放原音频，识别完成后可切换为 TTS 朗读识别文字")
                    changelogRow("语音设置支持直接输入数值")
                    Divider()
                    Text("版本 2.4")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(brandColor)
                    changelogRow("全新名称：ReadAlong · 英语伴读")
                    changelogRow("中文翻译改为仅使用苹果本地翻译")
                }
                .padding(.vertical, 4)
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
                }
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
        EnglishVoiceOption.available(for: accent).contains {
            $0.quality == .enhanced || $0.quality == .premium
        }
    }

    private var appVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "开发版"
    }

    private var brandColor: Color {
        ReaderTheme.primary
    }

    private var buildNumber: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "—"
    }

    private func changelogRow(_ text: String) -> some View {
        Label(text, systemImage: "checkmark.circle.fill")
            .font(.callout)
            .foregroundStyle(.secondary)
            .symbolRenderingMode(.hierarchical)
    }
}

private struct DeepgramVoicePreset: Identifiable {
    let id: String
    let name: String
}
