import SwiftUI
import CoreText

/// Colours from design/tokens.json (copied into the app by sync-design.sh), night theme: the app is always dark like
/// the Mac. Read once at launch; the fallbacks are the same values, for a build without the file. The receipt is paper.
enum Palette {
    private static let night: [String: UInt32] = {
        guard let u = Bundle.main.url(forResource: "tokens", withExtension: "json"),
              let d = try? Data(contentsOf: u),
              let j = try? JSONSerialization.jsonObject(with: d) as? [String: Any],
              let color = j["color"] as? [String: Any], let tokens = color["tokens"] as? [[String: Any]] else { return [:] }
        var out: [String: UInt32] = [:]
        for t in tokens {
            guard let name = t["name"] as? String, let v = t["value"] as? [String: String], var hex = v["dark"], hex.hasPrefix("#") else { continue }
            hex.removeFirst()
            if hex.count == 6, let n = UInt32(hex, radix: 16) { out[name] = n }
        }
        return out
    }()
    private static func token(_ name: String, _ fallback: UInt32) -> Color { Color(hex: night[name] ?? fallback) }

    static let black = Color.black
    static let surface = token("paper", 0x14170F)
    static let surfaceRaised = token("paper-raised", 0x1E2217)
    static let ink = token("ink", 0xF3EBD8)
    static let inkMuted = token("ink-muted", 0xB9B199)
    static let rule = token("rule", 0x343A28)
    static let paperSunk = token("paper-sunk", 0x0C0E08)
    static let bulb = token("bulb", 0xF5C400)
    static let onBulb = token("on-bulb", 0x1B1A17)
    static let turf = token("turf", 0x1F4A20)
    static let turfStripe = token("turf-stripe", 0x265627)
    static let turfLip = token("turf-lip", 0x3F8A3A)
    static let awning = token("awning", 0xFF5A4E)
    static let chalk = token("awning-white", 0xEDE6D6)
    static let redInk = token("red-ink", 0xFF8A7F)
    static let onRedInk = token("on-red-ink", 0x1B1A17)
    static let line = token("line", 0x7F846A)

    // Receipt paper (light theme).
    enum Paper {
        static let ground = Color(hex: 0xFFFDF8)
        static let sunk = Color(hex: 0xEBE5D6)
        static let ink = Color(hex: 0x1B1A17)
        static let inkMuted = Color(hex: 0x5C564B)
        static let rule = Color(hex: 0xD9D3C5)
        static let estimate = Color(hex: 0x8A5300)
        static let silkClaude = Color(hex: 0xE2412D)
    }

    static func silk(_ s: Service) -> Color {
        switch s {
        case .claude, .claudeCode: return token("silk-claude", 0xE2412D)
        case .chatgpt: return token("silk-chatgpt", 0x3346B8)
        case .grok: return token("silk-grok", 0xF3EEE2)
        case .gemini: return token("silk-gemini", 0xF5C400)
        case .other: return token("silk-imported", 0xEF7FB0)
        }
    }
    static func onSilk(_ s: Service) -> Color {
        switch s {
        case .claude, .claudeCode: return token("on-silk-claude", 0xFBF6EA)
        case .chatgpt: return token("on-silk-chatgpt", 0xFBF6EA)
        case .grok: return token("on-silk-grok", 0x24201A)
        case .gemini: return token("on-silk-gemini", 0x24201A)
        case .other: return token("on-silk-imported", 0x24201A)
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
