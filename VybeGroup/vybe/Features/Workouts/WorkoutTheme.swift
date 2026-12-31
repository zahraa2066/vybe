import SwiftUI

// Shared VYBE colours, with darker versions for dark mode.
enum Theme {
    static let background = adaptive(light: 0xF8F9FA, dark: 0x111315)
    static let text = adaptive(light: 0x1A1D1F, dark: 0xF1F3F5)
    static let secondary = adaptive(light: 0x6C757D, dark: 0xADB5BD)
    static let accent = adaptive(light: 0x2F4A3A, dark: 0x8FC3A4)

    static let card = adaptive(light: 0xFFFFFF, dark: 0x1C1E20)

    private static func adaptive(light: Int, dark: Int) -> Color {
        Color(UIColor { traits in
            let hex = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: CGFloat((hex >> 16) & 255) / 255,
                           green: CGFloat((hex >> 8) & 255) / 255,
                           blue: CGFloat(hex & 255) / 255, alpha: 1)
        })
    }
}

extension View {
    // White rounded card with a soft shadow.
    func card() -> some View {
        self.frame(maxWidth: .infinity, alignment: .leading)
            .padding()
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 16))
            .shadow(color: .black.opacity(0.06), radius: 6, y: 3)
    }
}

struct MainButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .frame(maxWidth: .infinity)
            .padding()
            .foregroundStyle(Theme.background)
            .background(Theme.accent, in: RoundedRectangle(cornerRadius: 12))
            .opacity(!isEnabled ? 0.4 : (configuration.isPressed ? 0.7 : 1))
    }
}
