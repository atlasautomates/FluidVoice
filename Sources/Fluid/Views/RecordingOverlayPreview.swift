import AppKit
import SwiftUI

/// Xcode Canvas host for the recording overlay. Open this file and resume
/// Canvas (⌥⌘↩). Changing caption copy, Drive metrics, or row layout updates
/// here without `./build.sh`, quitting the app, or holding fn.
///
/// This is not a second overlay implementation. It composes
/// `RecordingOverlayWaveformRow` / `RecordingOverlayCaptionSlot` — the same
/// views the live popup uses. The waveform is a static snapshot so Canvas
/// does not boot ASR or the audio pipeline.

private enum RecordingOverlayPreviewScene: String, CaseIterable, Identifiable {
    case parakeetReady = "Parakeet ready"
    case loadingNemotron = "loading Nemotron"
    case whisperReady = "Whisper ready"
    case edit = "Edit"
    case command = "Command"

    var id: String { self.rawValue }

    var mode: OverlayMode {
        switch self {
        case .parakeetReady, .loadingNemotron, .whisperReady:
            return .dictation
        case .edit:
            return .edit
        case .command:
            return .command
        }
    }

    var modeChipLabel: String {
        switch self.mode {
        case .dictation: return "Dictate"
        case .edit, .rewrite, .write: return "Edit"
        case .command: return "Command"
        }
    }

    var caption: OverlayEngineCaption {
        switch self {
        case .parakeetReady:
            return .ready(familyName: "Parakeet")
        case .loadingNemotron:
            return .loading(familyName: "Nemotron")
        case .whisperReady:
            return .ready(familyName: "Whisper")
        case .edit:
            return .modeWord("Edit")
        case .command:
            return .modeWord("Command")
        }
    }
}

private struct RecordingOverlayPreviewBars: View {
    let color: Color
    let layout: BottomOverlayView.LayoutConstants

    var body: some View {
        HStack(spacing: self.layout.barSpacing) {
            ForEach(0..<self.layout.barCount, id: \.self) { index in
                RoundedRectangle(cornerRadius: self.layout.barWidth / 2)
                    .fill(self.color)
                    .frame(width: self.layout.barWidth, height: self.peak(at: index))
            }
        }
        .frame(width: self.layout.waveformWidth, height: self.layout.waveformHeight)
    }

    private func peak(at index: Int) -> CGFloat {
        let fractions: [CGFloat] = [0.35, 0.7, 1.0, 0.55, 0.85, 0.4, 0.75, 0.5, 0.9, 0.45, 0.65]
        let t = fractions[index % fractions.count]
        return self.layout.minBarHeight + (self.layout.maxBarHeight - self.layout.minBarHeight) * t
    }
}

private struct RecordingOverlayPreviewChrome: View {
    let size: SettingsStore.OverlaySize
    let scene: RecordingOverlayPreviewScene
    var spokenSendState: SpokenSendIndicatorState = .hidden
    var reduceMotion: Bool = false

    private var layout: BottomOverlayView.LayoutConstants {
        BottomOverlayView.LayoutConstants.get(for: self.size)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: max(4, self.layout.vPadding / 2)) {
            if self.layout.showsTopControls {
                self.modeChip
            }

            RecordingOverlayWaveformRow(
                layout: self.layout,
                modeColor: self.scene.mode.notchColor,
                appIcon: Self.previewAppIcon,
                caption: self.layout.showsModeLabel ? self.scene.caption : nil,
                spokenSendState: self.spokenSendState,
                spokenSendSize: max(self.layout.modeFontSize + 3, 13),
                reduceMotion: self.reduceMotion
            ) {
                RecordingOverlayPreviewBars(
                    color: self.scene.mode.notchColor,
                    layout: self.layout
                )
            }
        }
        .padding(.horizontal, self.layout.hPadding)
        .padding(.vertical, self.layout.vPadding)
        .background(
            RoundedRectangle(cornerRadius: self.layout.cornerRadius, style: .continuous)
                .fill(Color.black)
        )
    }

    private var modeChip: some View {
        HStack(spacing: 5) {
            if self.size != .medium {
                Text("Mode:")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.white.opacity(0.5))
            }
            Text(self.scene.modeChipLabel)
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(.white.opacity(0.75))
            Image(systemName: "chevron.up")
                .font(.system(size: 8, weight: .semibold))
                .foregroundStyle(.white.opacity(0.45))
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Color.black)
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.14), lineWidth: 1)
                )
        )
    }

    private static let previewAppIcon: NSImage? = {
        let notes = "/System/Applications/Notes.app"
        guard FileManager.default.fileExists(atPath: notes) else { return nil }
        return NSWorkspace.shared.icon(forFile: notes)
    }()
}

private struct RecordingOverlayPlayground: View {
    @State private var size: SettingsStore.OverlaySize = .medium
    @State private var scene: RecordingOverlayPreviewScene = .loadingNemotron
    @State private var showSpokenSend = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Recording overlay")
                .font(.headline)
            Text("Live popup uses this same caption row. Flip size and scene here; edit Drive or caption slot and Canvas will refresh.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            Picker("Size", selection: self.$size) {
                ForEach(SettingsStore.OverlaySize.allCases, id: \.self) { size in
                    Text(size.displayName).tag(size)
                }
            }
            .pickerStyle(.segmented)

            Picker("Scene", selection: self.$scene) {
                ForEach(RecordingOverlayPreviewScene.allCases) { scene in
                    Text(scene.rawValue).tag(scene)
                }
            }

            Toggle("Spoken-send (ready only)", isOn: self.$showSpokenSend)

            RecordingOverlayPreviewChrome(
                size: self.size,
                scene: self.scene,
                spokenSendState: self.showSpokenSend ? .detected : .hidden
            )
            .frame(maxWidth: .infinity, alignment: .center)
            .padding(.top, 8)
        }
        .padding(24)
        .frame(minWidth: 560, minHeight: 320)
        .background(Color(nsColor: .windowBackgroundColor))
    }
}

#Preview("Overlay playground") {
    RecordingOverlayPlayground()
}

#Preview("Medium · loading Nemotron") {
    RecordingOverlayPreviewChrome(size: .medium, scene: .loadingNemotron)
        .padding(40)
        .background(Color.gray.opacity(0.35))
}

#Preview("Medium · Parakeet ready") {
    RecordingOverlayPreviewChrome(size: .medium, scene: .parakeetReady)
        .padding(40)
        .background(Color.gray.opacity(0.35))
}

#Preview("Small · loading Nemotron") {
    RecordingOverlayPreviewChrome(size: .small, scene: .loadingNemotron)
        .padding(40)
        .background(Color.gray.opacity(0.35))
}

#Preview("Reduce motion · loading") {
    RecordingOverlayPreviewChrome(size: .medium, scene: .loadingNemotron, reduceMotion: true)
        .padding(40)
        .background(Color.gray.opacity(0.35))
}

#Preview("Caption slot") {
    VStack(alignment: .leading, spacing: 16) {
        RecordingOverlayCaptionSlot(
            caption: .ready(familyName: "Parakeet"),
            color: .white.opacity(0.85),
            fontSize: 12
        )
        RecordingOverlayCaptionSlot(
            caption: .loading(familyName: "Nemotron"),
            color: .white.opacity(0.85),
            fontSize: 12
        )
        RecordingOverlayCaptionSlot(
            caption: .modeWord("Edit"),
            color: Color(red: 0.4, green: 0.6, blue: 1.0),
            fontSize: 12
        )
        RecordingOverlayCaptionSlot(
            caption: .modeWord("Command"),
            color: Color(red: 1.0, green: 0.35, blue: 0.35),
            fontSize: 12
        )
    }
    .padding(24)
    .background(Color.black)
}
