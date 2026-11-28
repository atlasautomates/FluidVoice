import SwiftUI

/// Standalone recreation of the 21st.dev `loading-state` **Drive** variant.
///
/// Square 3×3 cells with a chevron wavefront, plus a shimmering label.
/// No elapsed timer. No Dots/Orbit. Pass a label string — this view does not
/// know about speech engines or overlays, so it can be copied into a SwiftUI
/// component library as-is.
///
/// `pixel-on` / `shimmer-text` were reconstructed from how the TypeScript
/// component drives them (the original 21st.dev listing shipped without the
/// CSS block): opacity 0.15 → 1 at 40% → 0.15 over 650ms ease-in-out; a
/// 200%-wide muted→foreground→muted gradient swept 1.4s linear.
struct TwentyFirstDriveLoadingState: View {
    let label: String
    var color: Color = .primary
    /// When set, wins over the environment. Canvas cannot write
    /// `accessibilityReduceMotion`, so previews pass this explicitly.
    var reduceMotion: Bool? = nil

    @Environment(\.accessibilityReduceMotion) private var environmentReduceMotion
    @Environment(\.font) private var environmentFont

    private var resolvedFont: Font {
        self.environmentFont ?? DriveMetrics.labelFont
    }

    private var isReduceMotion: Bool {
        self.reduceMotion ?? self.environmentReduceMotion
    }

    var body: some View {
        Group {
            if self.isReduceMotion {
                self.row(pixelOpacity: { _ in DriveMetrics.restOpacity }, shimmerProgress: nil)
            } else {
                TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { context in
                    self.row(
                        pixelOpacity: { index in
                            DriveMetrics.pixelOnOpacity(
                                elapsed: context.date.timeIntervalSinceReferenceDate,
                                delay: DriveMetrics.chevronDelay(index: index)
                            )
                        },
                        shimmerProgress: DriveMetrics.shimmerProgress(
                            elapsed: context.date.timeIntervalSinceReferenceDate
                        )
                    )
                }
            }
        }
        // TimelineView otherwise expands to the proposed width and the grid
        // paints at the leading edge of that wide frame — on the overlay that
        // put the chevron on the target-app icon instead of in the caption slot.
        .fixedSize()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(self.label)
    }

    /// Width of the 3×3 grid plus the gap before the label. Overlay chrome
    /// uses this to grow the window so the loader is not clipped into the icon.
    static var gridAndGapWidth: CGFloat {
        DriveMetrics.gridSide + DriveMetrics.stackGap
    }

    private func row(
        pixelOpacity: (Int) -> Double,
        shimmerProgress: Double?
    ) -> some View {
        let opacities = (0..<9).map(pixelOpacity)
        return HStack(spacing: DriveMetrics.stackGap) {
            self.grid(opacities: opacities)
            self.labelView(shimmerProgress: shimmerProgress)
        }
        .fixedSize(horizontal: true, vertical: false)
    }

    private func grid(opacities: [Double]) -> some View {
        VStack(spacing: DriveMetrics.cellGap) {
            ForEach(0..<3, id: \.self) { row in
                HStack(spacing: DriveMetrics.cellGap) {
                    ForEach(0..<3, id: \.self) { column in
                        RoundedRectangle(cornerRadius: DriveMetrics.cellCornerRadius, style: .continuous)
                            .fill(self.color)
                            .opacity(opacities[row * 3 + column])
                            .frame(width: DriveMetrics.cellSize, height: DriveMetrics.cellSize)
                    }
                }
            }
        }
        .frame(width: DriveMetrics.gridSide, height: DriveMetrics.gridSide)
        .accessibilityHidden(true)
    }

    private func labelView(shimmerProgress: Double?) -> some View {
        Text(self.label)
            .font(self.resolvedFont)
            .foregroundStyle(self.labelGradient(shimmerProgress: shimmerProgress))
            .lineLimit(1)
            .fixedSize(horizontal: true, vertical: false)
    }

    private func labelGradient(shimmerProgress: Double?) -> LinearGradient {
        let muted = self.color.opacity(DriveMetrics.mutedOpacity)
        let stops: [Gradient.Stop] = [
            .init(color: muted, location: 0.35),
            .init(color: self.color, location: 0.50),
            .init(color: muted, location: 0.65),
        ]

        guard let shimmerProgress else {
            return LinearGradient(colors: [self.color], startPoint: .leading, endPoint: .trailing)
        }

        // 200%-wide gradient: start/end span two view-widths. Progress 0 is CSS
        // `background-position: 100%`; progress 1 is `-100%`.
        let offset = 1.0 - 2.0 * shimmerProgress
        return LinearGradient(
            stops: stops,
            startPoint: UnitPoint(x: offset, y: 0.5),
            endPoint: UnitPoint(x: offset + 2, y: 0.5)
        )
    }
}

private enum DriveMetrics {
    static let cellSize: CGFloat = 4
    static let cellGap: CGFloat = 1.5
    static let cellCornerRadius: CGFloat = 1
    static let stackGap: CGFloat = 10
    static let gridSide: CGFloat = cellSize * 3 + cellGap * 2
    static let restOpacity = 0.15
    static let peakOpacity = 1.0
    static let peakAt = 0.40
    static let cycle: TimeInterval = 0.650
    static let delayStep: TimeInterval = 0.090
    static let shimmerDuration: TimeInterval = 1.4
    static let mutedOpacity = 0.45
    static let labelFont = Font.system(size: 13, weight: .medium)

    static func chevronDelay(index: Int) -> TimeInterval {
        let row = index / 3
        let column = index % 3
        return Double(column + abs(row - 1)) * self.delayStep
    }

    static func pixelOnOpacity(elapsed: TimeInterval, delay: TimeInterval) -> Double {
        // Phase-shift by delay without baking it into the cycle length, matching
        // CSS `animation-delay` on an infinite 650ms `pixel-on`.
        let shifted = elapsed - delay
        let unit = self.positiveRemainder(shifted, modulus: self.cycle) / self.cycle
        if unit <= self.peakAt {
            return self.lerp(self.restOpacity, self.peakOpacity, self.easeInOut(unit / self.peakAt))
        }
        return self.lerp(self.peakOpacity, self.restOpacity, self.easeInOut((unit - self.peakAt) / (1 - self.peakAt)))
    }

    static func shimmerProgress(elapsed: TimeInterval) -> Double {
        self.positiveRemainder(elapsed, modulus: self.shimmerDuration) / self.shimmerDuration
    }

    static func positiveRemainder(_ value: TimeInterval, modulus: TimeInterval) -> TimeInterval {
        let remainder = value.truncatingRemainder(dividingBy: modulus)
        return remainder >= 0 ? remainder : remainder + modulus
    }

    static func lerp(_ a: Double, _ b: Double, _ t: Double) -> Double {
        a + (b - a) * min(max(t, 0), 1)
    }

    /// CSS `ease-in-out` is cubic-bezier(0.42, 0, 0.58, 1); cubic ease-in-out is close.
    static func easeInOut(_ t: Double) -> Double {
        let x = min(max(t, 0), 1)
        return x < 0.5 ? 4 * x * x * x : 1 - pow(-2 * x + 2, 3) / 2
    }
}

#Preview("Drive loading") {
    TwentyFirstDriveLoadingState(label: "loading Nemotron...")
        .padding(20)
        .background(Color.black)
}
