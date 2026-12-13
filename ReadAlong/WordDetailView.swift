import SwiftUI

struct WordDetailView: View {
    let word: String
    let accent: EnglishAccent
    let speak: () -> Void

    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var l10n = LocalizationManager.shared
    @State private var definition: WordDefinition?
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            content
            .navigationTitle(accent.title)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(l10n.t("完成", "Done")) { dismiss() }
                }
            }
        }
        .frame(minWidth: 440, minHeight: 480)
        .task(id: word) {
            do {
                var result = try await DictionaryService.shared.lookup(word)
                definition = result
                result.chineseDefinition = await DictionaryService.shared.loadChineseDefinition(for: result)
                definition = result
            } catch {
                if let urlError = error as? URLError,
                   urlError.code == .timedOut || urlError.code == .cannotConnectToHost || urlError.code == .notConnectedToInternet {
                    errorMessage = l10n.t(
                        "在线词典连接超时。当前词典服务位于境外，请检查网络后重试。",
                        "Online dictionary request timed out. Please check your network connection and try again."
                    )
                } else {
                    errorMessage = error.localizedDescription
                }
            }
        }
    }

    @ViewBuilder
    private var content: some View {
        if let definition {
            definitionContent(definition)
        } else if let errorMessage {
            VStack(spacing: 12) {
                Image(systemName: "exclamationmark.magnifyingglass").font(.largeTitle).foregroundStyle(.secondary)
                Text(l10n.t("查询失败", "Lookup Failed")).font(.headline)
                Text(errorMessage).foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .padding()
        } else {
            ProgressView(l10n.t("正在查询 \(word)…", "Looking up \(word)…"))
        }
    }

    private func definitionContent(_ definition: WordDefinition) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                wordHeader(definition)
                sectionTitle(l10n.t("英英释义", "English Definitions"))
                ForEach(definition.meanings) { meaning in
                    meaningView(meaning)
                }
                sectionTitle(l10n.t("英汉释义", "Chinese Definitions"))
                Text(definition.chineseDefinition)
                    .font(.body)
                    .textSelection(.enabled)
                Label(l10n.t("来源：\(definition.sourceName)", "Source: \(definition.sourceName)"), systemImage: "network")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(24)
        }
    }

    private func wordHeader(_ definition: WordDefinition) -> some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 6) {
                Text(definition.word).font(.largeTitle.bold())
                Text(definition.phonetic).font(.title3).foregroundStyle(.secondary)
            }
            Spacer()
            Button(action: speak) {
                Label(l10n.t("发音", "Speak"), systemImage: "speaker.wave.2.fill")
            }
            .buttonStyle(ReaderFilledButtonStyle(isBlackTheme: ReaderTheme.isBlackTheme))
            .accessibilityLabel(l10n.t("朗读单词", "Speak word"))
        }
    }

    private func meaningView(_ meaning: WordDefinition.Meaning) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(meaning.partOfSpeech).font(.headline).foregroundStyle(.blue)
            ForEach(meaning.definitions.indices, id: \.self) { index in
                Text("\(index + 1). \(meaning.definitions[index])")
                    .fixedSize(horizontal: false, vertical: true)
            }
            if !meaning.examples.isEmpty {
                Text(l10n.t("例句", "Examples"))
                    .font(.subheadline.weight(.semibold))
                    .padding(.top, 2)
                ForEach(meaning.examples.indices, id: \.self) { index in
                    Text("• \(meaning.examples[index])")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private func sectionTitle(_ title: String) -> some View {
        Text(title).font(.title2.bold())
    }

}
