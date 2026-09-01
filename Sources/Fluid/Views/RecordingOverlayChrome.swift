import AppKit
import SwiftUI

/// Waveform-adjacent engine caption. Shared by the live overlay and Xcode
/// Canvas so placement and Drive/ready copy cannot drift.
struct RecordingOverlayCaptionSlot: View {
    let caption: OverlayEngineCaption
    let color: Color
    let fontSize: CGFloat
    var spokenSendState: SpokenSendIndicatorState = .hidden
    var spokenSendCountdownID: UInt64 = 0
    var spokenSendSize: CGFloat = 13
    var reduceMotion: Bool = false

    var body: some View {
        HStack(spacing: 5) {
            switch self.caption {
            case .loading:
                TwentyFirstDriveLoadingState(
                    label: self.caption.displayText,
                    color: self.color,
                    reduceMotion: self.reduceMotion
                )
                .font(.system(size: self.fontSize, weight: .semibold))
            case .ready, .modeWord:
                Text(self.caption.displayText)
                    .font(.system(size: self.fontSize, weight: .semibold))
                    .foregroundStyle(self.color)
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)

                if self.spokenSendState.isVisible {
                    SpokenSendIndicatorView(
                        state: self.spokenSendState,
                        color: self.color,
                        size: self.spokenSendSize
                    )
                    .id(self.spokenSendCountdownID)
                    .transition(.scale(scale: 0.8).combined(with: .opacity))
                }
            }
        }
        .fixedSize(horizontal: true, vertical: false)
        .layoutPriority(1)
        .animation(
            self.reduceMotion ? nil : .easeOut(duration: 0.14),
            value: self.spokenSendState
        )
    }
}

/// Icon + waveform + caption row. Waveform is injected so Canvas can swap a
/// static bar snapshot for `BottomWaveformView` (which reads live audio).
struct RecordingOverlayWaveformRow<Waveform: View>: View {
    let layout: BottomOverlayView.LayoutConstants
    let modeColor: Color
    let appIcon: NSImage?
    let caption: OverlayEngineCaption?
    var spokenSendState: SpokenSendIndicatorState = .hidden
    var spokenSendCountdownID: UInt64 = 0
    var spokenSendSize: CGFloat = 13
    var reduceMotion: Bool = false
    let waveform: Waveform

    init(
        layout: BottomOverlayView.LayoutConstants,
        modeColor: Color,
        appIcon: NSImage?,
        caption: OverlayEngineCaption?,
        spokenSendState: SpokenSendIndicatorState = .hidden,
        spokenSendCountdownID: UInt64 = 0,
        spokenSendSize: CGFloat = 13,
        reduceMotion: Bool = false,
        @ViewBuilder waveform: () -> Waveform
    ) {
        self.layout = layout
        self.modeColor = modeColor
        self.appIcon = appIcon
        self.caption = caption
        self.spokenSendState = spokenSendState
        self.spokenSendCountdownID = spokenSendCountdownID
        self.spokenSendSize = spokenSendSize
        self.reduceMotion = reduceMotion
        self.waveform = waveform()
    }

    private var isPillSize: Bool {
        !self.layout.showsModeLabel
    }

    var body: some View {
        HStack(spacing: self.isPillSize ? 4 : self.layout.hPadding / 1.5) {
            self.iconColumn

            self.waveform
                .frame(
                    width: self.isPillSize && self.spokenSendState.isVisible
                        ? 32
                        : self.layout.waveformWidth,
                    height: self.layout.waveformHeight
                )

            if self.isPillSize, self.spokenSendState.isVisible {
                SpokenSendIndicatorView(
                    state: self.spokenSendState,
                    color: self.modeColor,
                    size: 14
                )
                .id(self.spokenSendCountdownID)
                .transition(.scale(scale: 0.8).combined(with: .opacity))
            }

            if self.layout.showsModeLabel, let caption {
                RecordingOverlayCaptionSlot(
                    caption: caption,
                    color: self.modeColor,
                    fontSize: self.layout.modeFontSize,
                    spokenSendState: self.spokenSendState,
                    spokenSendCountdownID: self.spokenSendCountdownID,
                    spokenSendSize: self.spokenSendSize,
                    reduceMotion: self.reduceMotion
                )
            }
        }
        .fixedSize(horizontal: true, vertical: false)
    }

    private var iconColumn: some View {
        // Destination app only. Engine not-ready UI belongs in the caption
        // to the right of the waveform — a spinner here made the loader look
        // attached to the target app.
        VStack(spacing: 2) {
            if let appIcon {
                Image(nsImage: appIcon)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: self.layout.iconSize, height: self.layout.iconSize)
                    .clipShape(RoundedRectangle(cornerRadius: self.layout.iconSize / 4))
            } else if self.isPillSize {
                Circle()
                    .fill(self.modeColor.opacity(0.9))
                    .frame(
                        width: max(self.layout.iconSize * 0.45, 7),
                        height: max(self.layout.iconSize * 0.45, 7)
                    )
            }
        }
        .frame(width: self.layout.iconSize, height: self.layout.iconSize)
        .opacity((self.appIcon != nil || self.isPillSize) ? 1 : 0)
    }
}
