import Foundation

enum OverlayEngineCaption: Equatable {
    case ready(familyName: String)
    case loading(familyName: String)
    case modeWord(String)

    var displayText: String {
        switch self {
        case let .ready(familyName):
            return familyName
        case let .loading(familyName):
            return "loading \(familyName)..."
        case let .modeWord(word):
            return word
        }
    }
}

func overlayEngineCaption(
    mode: OverlayMode,
    speechModel: SettingsStore.SpeechModel,
    isAsrReady: Bool,
    isLoadingModel: Bool,
    isDownloadingModel: Bool
) -> OverlayEngineCaption {
    switch mode {
    case .edit, .rewrite, .write:
        return .modeWord("Edit")
    case .command:
        return .modeWord("Command")
    case .dictation:
        let familyName = speechModel.overlayFamilyName
        let isEngineNotReady = !isAsrReady && (isLoadingModel || isDownloadingModel)
        if isEngineNotReady {
            return .loading(familyName: familyName)
        }
        return .ready(familyName: familyName)
    }
}
