import SwiftUI
import CoreText

/// Colours from design/tokens.json. The app is black like the Mac island; the receipt is paper (light theme).
enum Palette {
    static let black = Color.black
    static let surface = Color(hex: 0x16140F)      // paper, dark theme
    static let surfaceRaised = Color(hex: 0x221F18) // paper-raised, dark theme
    static let ink = Color(hex: 0xF3EEE2)
    static let inkMuted = Color(hex: 0xB3AB99)
    static let rule = Color(hex: 0x3A352B)
    static let bulb = Color(hex: 0xF2B705)
    static let onBulb = Color(hex: 0x1B1A17)
    static let turf = Color(hex: 0x1F4A20)
    static let turfStripe = Color(hex: 0x265627)
    static let turfLip = Color(hex: 0x3F8A3A)
    static let awning = Color(hex: 0xFF5A4E)
    static let chalk = Color(hex: 0xEDE6D6)

    // Receipt paper (light theme).
    enum Paper {
        static let ground = Color(hex: 0xFFFDF8)
        static let sunk = Color(hex: 0xEBE5D6)
        static let ink = Color(hex: 0x1B1A17)
        static let inkMuted = Color(hex: 0x5C564B)
        static let rule = Color(hex: 0xD9D3C5)
        static let estimate = Color(hex: 0x8A5300)
        static let silkClaude = Color(hex: 0xC3341F)
    }

    static func silk(_ s: Service) -> Color {
        switch s {
        case .claude, .claudeCode: return Color(hex: 0xFF7A63)
        case .chatgpt: return Color(hex: 0x9B93FF)
        case .grok: return Color(hex: 0xF3EEE2)
        }
    }
}

extension Color {
    init(hex: UInt32) {
        self.init(.sRGB, red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }
}

/// The design system's fonts, read straight from the bundled .woff2 files.
enum Fonts {
    static func register() {
        let urls = Bundle.main.urls(forResourcesWithExtension: "woff2", subdirectory: nil) ?? []
        for u in urls { CTFontManagerRegisterFontsForURL(u as CFURL, .process, nil) }
        #if DEBUG
        for u in urls {
            let descs = CTFontManagerCreateFontDescriptorsFromURL(u as CFURL) as? [CTFontDescriptor] ?? []
            for d in descs { print("[Derby font]", CTFontDescriptorCopyAttribute(d, kCTFontNameAttribute) ?? "?") }
        }
        #endif
    }
    /// Big Shoulders: signage only (wordmark, section signs). Always uppercase.
    /// (Names are the PostScript names iOS reports for the variable .woff2 files' instances.)
    static func sign(_ size: CGFloat) -> Font { .custom("BigShoulders-ExtraBold", size: size) }
    /// Atkinson Hyperlegible Next: everything you read.
    static func ui(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        let name: String
        switch weight {
        case .bold, .heavy, .black: name = "AtkinsonHyperlegibleNext-Regular_Bold"
        case .semibold: name = "AtkinsonHyperlegibleNext-Regular_SemiBold"
        case .medium: name = "AtkinsonHyperlegibleNext-Regular_Medium"
        default: name = "AtkinsonHyperlegibleNext-Regular"
        }
        return .custom(name, size: size)
    }
    /// Atkinson Hyperlegible Mono: numbers and provenance tags.
    static func mono(_ size: CGFloat) -> Font { .custom("AtkinsonHyperlegibleMonoExtraLight-Medium", size: size) }
    /// Shantell Sans: hand notes on the receipt.
    static func hand(_ size: CGFloat) -> Font { .custom("ShantellSansLight-Medium", size: size) }
}
