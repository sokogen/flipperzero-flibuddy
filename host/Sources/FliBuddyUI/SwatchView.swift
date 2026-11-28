import FliBuddyCore
import SwiftUI

/// A filament colour dot with a 1 pt stroke of the primary label colour at 25 % (dark on light, light on dark, so black and white filament both keep an edge); a dashed
/// outline when the colour is unknown. Hidden from VoiceOver: the colour
/// name is read instead.
struct SwatchView: View {
    let swatch: Swatch?
    var size: CGFloat = 24
    /// The font of the row's first text line. The dot then sits centred on
    /// that line, however many lines the text block under it has, and the
    /// line grows with Dynamic Type while the dot keeps its size.
    var firstLine: Font?

    var body: some View {
        if let firstLine {
            Text(verbatim: "M")
                .font(firstLine)
                .hidden()
                .frame(width: size)
                .overlay { dot }
                .accessibilityHidden(true)
        } else {
            dot.accessibilityHidden(true)
        }
    }

    private var dot: some View {
        Group {
            if let swatch {
                Circle()
                    .fill(Color(.sRGB, red: swatch.red, green: swatch.green, blue: swatch.blue, opacity: swatch.alpha))
                    .overlay(Circle().strokeBorder(Color.primary.opacity(0.25), lineWidth: 1))
            } else {
                Circle()
                    .strokeBorder(.tertiary, style: StrokeStyle(lineWidth: 1, dash: [3]))
            }
        }
        .frame(width: size, height: size)
    }
}
