
import SwiftUI

extension Color {
    
    init(hex: UInt32) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: 1)
    }
}


enum VYBEColor {
    static let green = Color(hex: 0x2E4A39)        // buttons, headings
    static let background = Color(hex: 0xFCFCFC)   // screen background
    static let panel = Color(hex: 0xF5F3EC)        // panels
    static let tile = Color(hex: 0xD8D7C7)         // selected chips, avatars, progress track
    static let text = Color(hex: 0x30362F)         // body text
    static let subtext = Color(hex: 0x74766E)      // secondary text
    static let border = Color(hex: 0xCFD1C5)       // outlines
    static let cardStroke = Color(hex: 0xDEDCD3)   // card outline
    static let pendingTint = Color(hex: 0xE3E7D8)  // badges
    static let error = Color(hex: 0xB3402F)        // not in Figma; chosen to suit the palette
}

extension Font {
    
    static func vybe(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight)
    }
}

enum VYBELayout {
    static let screenMargin: CGFloat = 25
    static let cornerCard: CGFloat = 16
    static let cornerButton: CGFloat = 16
    static let cornerField: CGFloat = 12
    static let buttonHeight: CGFloat = 50
    static let fieldHeight: CGFloat = 44
    static let chipHeight: CGFloat = 34
}

extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}
