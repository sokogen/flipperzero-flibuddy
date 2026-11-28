import SwiftUI

/// Sizes `content` to one line of text in `font` (the surrounding font when
/// `nil`) and centres it there. The box carries that line's text baseline,
/// so a glyph without one, a spinner above all, sits on the text line beside
/// it in a `.firstTextBaseline` stack instead of hanging its bottom edge on
/// the baseline. The line follows Dynamic Type; the glyph keeps its size.
struct TextLineBox<Content: View>: View {
    var font: Font?
    var width: CGFloat
    @ViewBuilder var content: Content

    var body: some View {
        Text(verbatim: "M")
            .font(font)
            .hidden()
            .frame(width: width)
            .overlay { content }
    }
}
