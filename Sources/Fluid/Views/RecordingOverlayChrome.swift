import AppKit
import SwiftUI

/// Engine caption: the family name, or the Drive loader while that engine loads.
struct RecordingOverlayCaptionSlot: View {
    let caption: OverlayEngineCaption
    let color: Color
    let fontSize: CGFloat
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
            }
        }
        .fixedSize(horizontal: true, vertical: false)
        .layoutPriority(1)
    }
}

#Preview("Caption slot") {
    VStack(alignment: .leading, spacing: 16) {
        RecordingOverlayCaptionSlot(caption: .ready(familyName: "Parakeet"), color: .white.opacity(0.85), fontSize: 11)
        RecordingOverlayCaptionSlot(caption: .loading(familyName: "Nemotron"), color: .white.opacity(0.85), fontSize: 11)
    }
    .padding(24)
    .background(Color.black)
}
