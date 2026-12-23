import SwiftUI
import LyromorphCore
#if canImport(Translation)
import Translation
#endif

struct ConditionalLyricTranslationModifier: ViewModifier {
    let model: AppModel
    let isEnabled: Bool

    func body(content: Content) -> some View {
        if isEnabled {
            content.modifier(LyricTranslationModifier(model: model))
        } else {
            content
        }
    }
}

struct LyricTranslationModifier: ViewModifier {
    let model: AppModel

    #if canImport(Translation)
    @State private var configuration: TranslationSession.Configuration?
    #endif

    private var requestKey: String {
        guard model.settings.showLyricTranslation,
              let trackID = model.playback.track?.persistentID,
              let lyrics = model.frameState.lyrics,
              !lyrics.lines.isEmpty,
              lyrics.quality != .instrumental else {
            return ""
        }
        return "\(trackID)|\(model.settings.translationTargetLanguage)|\(lyrics.providerID)|\(lyrics.lines.count)|\(model.lyricsContentRevision)"
    }

    func body(content: Content) -> some View {
        #if canImport(Translation)
        let lines = model.frameState.lyrics?.lines.enumerated().map { ($0.offset, $0.element.text) } ?? []
        let trackID = model.playback.track?.persistentID
        let targetCode = model.settings.translationTargetLanguage
        let isEnabled = model.settings.showLyricTranslation
        let action = LyricTranslator.makeAction(
            isEnabled: isEnabled,
            trackID: trackID,
            targetLanguage: targetCode,
            lines: lines,
            onResult: { result, id, lang in
                Task { @MainActor in
                    model.applyTranslatedLines(result, forTrackID: id, language: lang)
                }
            },
            onError: { message in
                Task { @MainActor in
                    model.translationStatus = message
                }
            }
        )
        content
            .onChange(of: requestKey, initial: true) { _, newKey in
                guard !newKey.isEmpty else {
                    configuration = nil
                    return
                }
                let target = Locale.Language(identifier: model.settings.translationTargetLanguage)
                configuration = TranslationSession.Configuration(source: nil, target: target)
                configuration?.invalidate()
            }
            .translationTask(configuration, action: action)
        #else
        content
        #endif
    }
}

#if canImport(Translation)
private enum LyricTranslator {
    nonisolated static func makeAction(
        isEnabled: Bool,
        trackID: String?,
        targetLanguage: String,
        lines: [(Int, String)],
        onResult: @escaping @Sendable ([Int: String], String, String) -> Void,
        onError: @escaping @Sendable (String) -> Void
    ) -> (TranslationSession) async -> Void {
        { session in
            guard isEnabled, let trackID, !lines.isEmpty else { return }
            let requests = lines.map { index, text in
                TranslationSession.Request(sourceText: text, clientIdentifier: String(index))
            }
            do {
                let responses = try await session.translations(from: requests)
                var map: [Int: String] = [:]
                for response in responses {
                    if let rawID = response.clientIdentifier, let index = Int(rawID) {
                        let targetText = response.targetText.trimmingCharacters(in: .whitespacesAndNewlines)
                        if !targetText.isEmpty {
                            map[index] = targetText
                        }
                    }
                }
                onResult(map, trackID, targetLanguage)
            } catch {
                onError("Translation unavailable: \(error.localizedDescription)")
            }
        }
    }
}
#endif
