import FliBuddyCore
import SwiftUI

// The watch has its own capsule style (Watch/).
#if !os(watchOS)
extension View {
    /// The weight entry's Save. On iOS the card's primary action: a filled
    /// `CapsuleButtonStyle` capsule, like New. On the Mac tinted, or filled
    /// with Increase Contrast (`SaveEmphasis`), the design's 28 pt push button.
    func saveButtonStyle(minHeight: CGFloat = 44) -> some View {
        modifier(SaveButtonModifier(minHeight: minHeight))
    }
}

private struct SaveButtonModifier: ViewModifier {
    let minHeight: CGFloat
    @Environment(\.colorSchemeContrast) private var contrast

    func body(content: Content) -> some View {
        #if os(iOS)
        content.buttonStyle(CapsuleButtonStyle(role: .primary, minHeight: minHeight))
        #else
        switch SaveEmphasis.forContrast(increased: contrast == .increased) {
        case .prominent:
            content.buttonStyle(.borderedProminent).buttonBorderShape(Self.shape)
        case .tinted:
            #if os(macOS)
            // A bordered push button on the Mac does not take the tint.
            content.buttonStyle(MacTintedButtonStyle())
            #else
            content.buttonStyle(.bordered).buttonBorderShape(.capsule)
            #endif
        }
        #endif
    }

    #if os(macOS)
    private static let shape = ButtonBorderShape.automatic
    #else
    private static let shape = ButtonBorderShape.capsule
    #endif
}

#if os(iOS)
/// The one capsule of the iPhone and iPad. A card's primary action (Save,
/// New) is filled with the tint and white text; a secondary one (Link to
/// existing…) is `tertiarySystemFill` with tint text. Both are `minHeight`
/// high (44 on a card, 36 on a tile) and dim to 40 % when disabled, so a
/// disabled primary still reads as the primary. The label brings its font.
struct CapsuleButtonStyle: ButtonStyle {
    enum Role { case primary, secondary }

    var role: Role
    var minHeight: CGFloat = 44

    func makeBody(configuration: Configuration) -> some View {
        CapsuleButton(configuration: configuration, role: role, minHeight: minHeight)
    }
}

private struct CapsuleButton: View {
    let configuration: ButtonStyleConfiguration
    let role: CapsuleButtonStyle.Role
    let minHeight: CGFloat
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        configuration.label
            .foregroundStyle(role == .primary ? AnyShapeStyle(.white) : AnyShapeStyle(.tint))
            .padding(.horizontal, 16)
            .padding(.vertical, 6)
            .frame(minHeight: minHeight)
            .background(
                role == .primary ? AnyShapeStyle(.tint) : AnyShapeStyle(Color(.tertiarySystemFill)),
                in: .capsule
            )
            .contentShape(.capsule)
            .opacity(isEnabled ? (configuration.isPressed ? 0.7 : 1) : 0.4)
    }
}
#endif

#if os(macOS)
/// The tint at 14 % (24 % in dark mode) with tinted text, 28 pt high: a
/// 14 pt corner on macOS 26, 6 pt on earlier systems (macOS page). The
/// sides are 12, not the page's 16, so the entry stays in its 360 pt column.
private struct MacTintedButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        MacTintedButton(configuration: configuration)
    }
}

private struct MacTintedButton: View {
    let configuration: ButtonStyleConfiguration
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        configuration.label
            .foregroundStyle(.tint)
            .padding(.horizontal, 12)
            .frame(minHeight: 28)
            .background(.tint.opacity(colorScheme == .dark ? 0.24 : 0.14), in: shape)
            .contentShape(shape)
            .opacity(isEnabled ? (configuration.isPressed ? 0.7 : 1) : 0.45)
    }

    private var shape: RoundedRectangle {
        if #available(macOS 26, *) {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
        } else {
            RoundedRectangle(cornerRadius: 6, style: .continuous)
        }
    }
}
#endif
#endif
