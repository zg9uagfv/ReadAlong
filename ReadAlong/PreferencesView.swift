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
    @State private var isTTSExpanded = false
    @State private var isTextDisplayExpanded = false
    @State private var isElevenLabsExpanded = true
    @State private var isUsingCustomDeepgramModel = false
    @State private var isChildModeExpanded = false
    @State private var isLocalWhisperExpanded = false
    @State private var isAboutExpanded = false
    @State private var isAppearanceExpanded = false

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
        Form {
            Section {
                HStack(spacing: 10) {
                    Image(systemName: "book.closed.fill")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(ReaderTheme.canvasText)
                        .frame(width: 34, height: 34)
                        .background(ReaderTheme.brandSurface, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                    VStack(alignment: .leading, spacing: 2) {
                        Text("ReadAlong")
                            .font(.system(size: 15, weight: .semibold))
                        Text(l10n.t("英语伴读", "English Reading Companion"))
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
                .padding(.vertical, 3)

                VStack(alignment: .leading, spacing: 6) {
                    Text(l10n.t("界面语言", "Interface Language"))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Picker(l10n.t("界面语言", "Interface Language"), selection: $l10n.language) {
                        ForEach(AppLanguage.allCases) { item in
                            Text(item.displayName(in: l10n.resolved)).tag(item)
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .frame(maxWidth: .infinity)
                }
                .padding(.vertical, 2)
            }

            Section {
                DisclosureGroup(isExpanded: $isTTSExpanded) {
                    VStack(alignment: .leading, spacing: 12) {
                        Text(l10n.t("朗读引擎", "Speech Engine"))
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                        Picker(l10n.t("朗读引擎", "Speech Engine"), selection: $elevenLabsSpeechConfiguration.provider) {
                            ForEach(SpeechProvider.allCases) { provider in
                                Text(provider.title).tag(provider)
                            }
                        }
                        .pickerStyle(.menu)
                        .labelsHidden()
                        .frame(maxWidth: .infinity, alignment: .leading)

                        if elevenLabsSpeechConfiguration.provider == .elevenLabs {
                            DisclosureGroup(isExpanded: $isElevenLabsExpanded) {
                                VStack(alignment: .leading, spacing: 10) {
                                    settingField("API Key", secureValue: $elevenLabsSpeechConfiguration.apiKey)
                                    settingField(l10n.t("美式 Voice ID", "US Voice ID"), value: $elevenLabsSpeechConfiguration.americanVoiceID)
                                    settingField(l10n.t("英式 Voice ID", "UK Voice ID"), value: $elevenLabsSpeechConfiguration.britishVoiceID)
                                    Button(l10n.t("填入免费示例声音", "Use Free Sample Voices")) {
                                        elevenLabsSpeechConfiguration.useSampleVoices()
                                    }
                                    .buttonStyle(ReaderOutlinedButtonStyle(isBlackTheme: ReaderTheme.isBlackTheme))
                                    settingField(l10n.t("模型 ID", "Model ID"), value: $elevenLabsSpeechConfiguration.modelID)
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
                                }
                                .padding(.top, 4)
                            } label: {
                                disclosureLabel(l10n.t("配置 ElevenLabs", "Configure ElevenLabs"), systemImage: "key.fill", isExpanded: $isElevenLabsExpanded)
                            }
                        } else if elevenLabsSpeechConfiguration.provider == .deepgram {
                            DisclosureGroup(isExpanded: $isElevenLabsExpanded) {
                                VStack(alignment: .leading, spacing: 10) {
                                    settingField("API Key", secureValue: $elevenLabsSpeechConfiguration.deepgramAPIKey)
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(l10n.t("Deepgram 声音", "Deepgram Voice"))
                                            .font(.caption.weight(.medium))
                                            .foregroundStyle(.secondary)
                                        Picker(l10n.t("Deepgram 声音", "Deepgram Voice"), selection: deepgramVoiceSelection) {
                                            ForEach(deepgramVoicePresets) { voice in
                                                Text(voice.name).tag(voice.id)
                                            }
                                            Divider()
                                            Text(l10n.t("自定义模型 ID…", "Custom Model ID…")).tag("custom")
                                        }
                                        .pickerStyle(.menu)
                                        .labelsHidden()
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                    }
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
                                }
                                .padding(.top, 4)
                            } label: {
                                disclosureLabel(l10n.t("配置 Deepgram", "Configure Deepgram"), systemImage: "waveform", isExpanded: $isElevenLabsExpanded)
                            }
                        } else {
                            Text(l10n.t("英语口音", "Accent"))
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                            Picker(l10n.t("英语口音", "Accent"), selection: $accent) {
                                ForEach(EnglishAccent.allCases) { item in
                                    Text(item.title).tag(item)
                                }
                            }
                            .pickerStyle(.segmented)
                            .labelsHidden()
                            .frame(maxWidth: .infinity, alignment: .leading)

                            Text(l10n.t("系统声音", "System Voice"))
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                            Picker(l10n.t("系统声音", "System Voice"), selection: $selectedVoiceIdentifier) {
                                Text(l10n.t("自动选择高品质", "Automatic (Highest Quality)")).tag("")
                                ForEach(EnglishVoiceOption.available(for: accent)) { voice in
                                    Text(voice.displayName).tag(voice.identifier)
                                }
                            }
                            .labelsHidden()
                            .frame(maxWidth: .infinity, alignment: .leading)

                            Label(
                                hasHighQualityVoice
                                    ? l10n.t("可使用已下载的高质量系统声音", "High-quality system voices are available")
                                    : l10n.t("可在系统设置中下载高质量英语声音", "Download higher-quality English voices in System Settings"),
                                systemImage: hasHighQualityVoice ? "speaker.wave.2" : "arrow.down.circle"
                            )
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                            .help(l10n.t(
                                "前往“系统设置 → 辅助功能 → 朗读内容 → 系统声音 → 管理声音”，下载 English (US) 或 English (UK) 的 Enhanced / Premium 声音。",
                                "Go to System Settings → Accessibility → Spoken Content → System Voice → Manage Voices to download Enhanced or Premium voices for English (US) or English (UK)."
                            ))
                        }

                        VStack(alignment: .leading, spacing: 6) {
                            Text(l10n.t("语速", "Speed"))
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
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
                        Text(elevenLabsSpeechConfiguration.provider == .system
                            ? l10n.t("点词与文章朗读使用设备声音。", "Word pronunciation and article reading use device voices.")
                            : l10n.t("在线语音已启用；请在上方配置对应服务的 API Key。", "Online speech is enabled; configure the API key above."))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                } label: {
                    disclosureLabel(l10n.t("TTS 发音", "TTS Speech"), systemImage: "speaker.wave.2.fill", isExpanded: $isTTSExpanded)
                }

            } header: {
                Label(l10n.t("常用阅读设置", "Reading Settings"), systemImage: "slider.horizontal.3")
            }

            Section {
                DisclosureGroup(isExpanded: $isTextDisplayExpanded) {
                    VStack(alignment: .leading, spacing: 10) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(l10n.t("字体", "Font"))
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                            Picker(l10n.t("字体", "Font"), selection: $fontStyle) {
                                ForEach(DisplayFontStyle.allCases) { style in
                                    Text(style.title).tag(style)
                                }
                            }
                            .pickerStyle(.segmented)
                            .labelsHidden()
                            .frame(maxWidth: .infinity)
                        }

                        VStack(alignment: .leading, spacing: 4) {
                            Text(l10n.t("字号", "Font Size"))
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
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
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, 4)
                } label: {
                    disclosureLabel(l10n.t("文字显示", "Typography"), systemImage: "textformat.size", isExpanded: $isTextDisplayExpanded)
                }

                DisclosureGroup(isExpanded: $isChildModeExpanded) {
                    VStack(alignment: .leading, spacing: 10) {
                        Toggle(l10n.t("启用儿童模式", "Enable Child Mode"), isOn: $childMode)
                        if childMode {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(l10n.t("单词间停顿", "Word Pause"))
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.secondary)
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
                                "系统语音逐词朗读，每个词结束后按设定时长停顿。",
                                "System speech reads word by word with the configured pause after each word."
                            ))
                            .font(.callout)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(l10n.t(
                            "儿童模式用于 TTS 朗读。导入音频时，请在播放区选择“TTS 朗读”；播放原音频不会改变其语速和停顿。",
                            "Child Mode applies to TTS reading. For imported audio, switch source to “TTS” in Quick Settings; original audio keeps its own pacing."
                        ))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, 4)
                } label: {
                    disclosureLabel(l10n.t("儿童模式", "Child Mode"), systemImage: "figure.and.child.holdinghands", isExpanded: $isChildModeExpanded)
                }

                DisclosureGroup(isExpanded: $isAppearanceExpanded) {
                    VStack(alignment: .leading, spacing: 9) {
                        Text(l10n.t("界面主题", "Theme"))
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                        HStack(spacing: 8) {
                            ForEach(ReaderThemeMode.allCases, id: \.rawValue) { mode in
                                themeOption(mode.title, mode: mode)
                            }
                        }
                        Text(ReaderThemeMode.normalized(themeMode).description)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.top, 4)
                } label: {
                    disclosureLabel(l10n.t("外观与主题", "Appearance & Theme"), systemImage: "circle.lefthalf.filled", isExpanded: $isAppearanceExpanded)
                }

                DisclosureGroup(isExpanded: $isLocalWhisperExpanded) {
                    VStack(alignment: .leading, spacing: 10) {
                        Toggle(isOn: $localWhisperConfiguration.localWhisperEnabled) {
                            Text(l10n.t("使用本地高精度转写（仅 macOS）", "Local High-Accuracy Transcription (macOS)"))
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Text(l10n.t(
                            "首次使用会下载所需模型。若本地转写失败，应用会自动改用系统语音识别；系统结果可能没有精确的逐词同步。",
                            "Uses the bundled Core ML model. If local transcription fails, the app falls back to system speech recognition, which may lack exact word-level sync."
                        ))
                            .font(.callout)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, 4)
                } label: {
                    disclosureLabel(l10n.t("本地高精度转写", "Local Transcription"), systemImage: "laptopcomputer", isExpanded: $isLocalWhisperExpanded)
                }

                DisclosureGroup(isExpanded: $isAboutExpanded) {
                    VStack(alignment: .leading, spacing: 14) {
                        HStack(spacing: 12) {
                            Image(systemName: "book.pages.fill")
                                .font(.title2)
                                .foregroundStyle(brandColor)
                                .frame(width: 42, height: 42)
                                .background(brandColor.opacity(0.12), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                            VStack(alignment: .leading, spacing: 2) {
                                Text(l10n.t("ReadAlong · 英语伴读", "ReadAlong · English Companion"))
                                    .font(.headline)
                                Text(l10n.t("版本 \(appVersion)（构建 \(buildNumber)）", "Version \(appVersion) (Build \(buildNumber))"))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }

                        Divider()

                        VStack(alignment: .leading, spacing: 8) {
                            Text(l10n.t("更新日志", "Changelog"))
                                .font(.subheadline.weight(.semibold))
                            Text(l10n.t("版本 2.6", "Version 2.6"))
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(brandColor)
                            changelogRow(l10n.t(
                                "全新极简聚焦界面：隐藏常驻侧栏与统计卡片，将主视觉留给阅读正文",
                                "Minimalist focus interface: hides persistent sidebars and stat cards to keep focus on the text"
                            ))
                            changelogRow(l10n.t(
                                "新增聚焦景深与自动淡隐顶栏，朗读时仅突出当前句与正在朗读的单词",
                                "Added sentence focus dimming and auto-fading top bar while reading aloud"
                            ))
                            changelogRow(l10n.t(
                                "底部播放栏重构为单行悬浮毛玻璃胶囊，常用设置收进右上角轻弹窗",
                                "Redesigned bottom bar as a floating frosted-glass capsule with quick settings in a popover"
                            ))
                            changelogRow(l10n.t(
                                "新增“温润纸感”“纯净极简白”“深空夜读”三套护眼主题",
                                "Added Warm Paper, Pure White, and Midnight eye-comfort themes"
                            ))
                            changelogRow(l10n.t(
                                "本地高精度转写升级为内置 Core ML 运行时",
                                "Upgraded local high-accuracy transcription to a bundled Core ML runtime"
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
                                "本地 Whisper 改为单进程增量转写，一次加载模型并逐段显示结果",
                                "Local Whisper runs in-process incrementally, loading the model once and streaming results"
                            ))
                            changelogRow(l10n.t(
                                "语音设置支持直接输入数值",
                                "Speech speed and pause settings support direct numeric input"
                            ))
                            changelogRow(l10n.t(
                                "新增“关于”面板与更新日志",
                                "Added About panel and changelog"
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
                                "移除大模型服务与远程翻译回退",
                                "Removed external LLM services and remote translation fallback"
                            ))
                            changelogRow(l10n.t(
                                "中文翻译改为仅使用苹果本地翻译",
                                "Chinese translation now uses Apple on-device Translation exclusively"
                            ))
                            changelogRow(l10n.t(
                                "保留本地 Whisper 与系统语音识别",
                                "Retained local Whisper and system speech recognition"
                            ))
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 4)
                } label: {
                    disclosureLabel(l10n.t("关于与版本信息", "About & Version"), systemImage: "info.circle", isExpanded: $isAboutExpanded)
                }
            }
        }
        .formStyle(.grouped)
        .font(.body)
        .scrollContentBackground(.hidden)
        .background(ReaderCanvasBackground(themeMode: themeMode))
        .tint(ReaderTheme.primary)
        .navigationTitle(l10n.t("偏好设置", "Preferences"))
    }

    private var speedMultiplier: Binding<Double> {
        Binding(
            get: { speed / 0.45 },
            set: { multiplier in
                speed = min(max(multiplier * 0.45, 0.18), 0.68)
            }
        )
    }

    private func disclosureLabel(_ title: String, systemImage: String, isExpanded: Binding<Bool>) -> some View {
        Button {
            isExpanded.wrappedValue.toggle()
        } label: {
            Label(title, systemImage: systemImage)
                .font(.body.weight(.semibold))
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func themeOption(_ title: String, mode: ReaderThemeMode) -> some View {
        let palette = ReaderThemePalette.palette(for: themeMode)
        let isSelected = ReaderThemeMode.normalized(themeMode) == mode
        return Button {
            themeMode = mode.rawValue
            ReaderTheme.setMode(mode.rawValue)
        } label: {
            HStack(spacing: 5) {
                if isSelected {
                    Image(systemName: "checkmark")
                        .font(.caption2.weight(.bold))
                }
                Text(title)
                    .font(.caption.weight(.semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
            .padding(.horizontal, 8)
            .frame(maxWidth: .infinity, minHeight: 32)
            .foregroundStyle(isSelected ? palette.canvasText : palette.secondaryText)
            .background(isSelected ? palette.accent.opacity(0.18) : palette.hoverSurface, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .stroke(isSelected ? palette.accent.opacity(0.6) : palette.capsuleBorder, lineWidth: 1)
            }
            .contentShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private func settingField(_ title: String, value: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)
            TextField(title, text: value)
                .textFieldStyle(.roundedBorder)
        }
    }

    @ViewBuilder
    private func settingField(_ title: String, secureValue: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)
            SecureField(title, text: secureValue)
                .textFieldStyle(.roundedBorder)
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
