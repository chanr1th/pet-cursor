import AppKit
import simd

enum Animal: String, Codable, CaseIterable, Identifiable {
    case cat, fox, bunny, bear, dog, picture, person
    var id: String { rawValue }
    var label: String { L("animal.\(rawValue)") }
    var word: String {
        switch self {
        case .cat: return "MEOW!"
        case .fox: return "YIP!"
        case .bunny: return "SQUEAK!"
        case .bear: return "ROAR!"
        case .dog: return "WOOF!"
        case .picture: return "HEY!"
        case .person: return "HELLO!"
        }
    }
}

enum Pattern: Int, Codable, CaseIterable, Identifiable {
    case solid, tabby, tuxedo, patches, points, spots, suit, hood
    var id: Int { rawValue }
    var label: String { L("pattern.\(self)") }
}

/// `ring`, the Qiankun Ring, is only for people. A collar with a bell, a bow and a cape are only for pets.
enum Accessory: String, Codable, CaseIterable, Identifiable {
    case none, collar, bow, santa, cape, glasses, sunglasses, birthday, ring, silk
    var id: String { rawValue }
    var label: String { L("wear.\(rawValue)") }
    /// What this kind of character can wear.
    static func of(_ a: Animal) -> [Accessory] { allCases.filter { a == .person ? ![.collar, .bow, .cape].contains($0) : $0 != .ring && $0 != .silk } }
}

/// Everything that makes one character look different from another. Colours are "RRGGBB".
struct Style: Codable, Identifiable, Equatable {
    var id = UUID().uuidString
    var name = "Midnight"
    var animal = Animal.cat
    var pattern = Pattern.solid
    var fur = "050505"
    var fur2 = "2A2A2A"
    var eye = "E5B437"
    var pupil = "050505"
    var pupilSize: Float = 0.68
    var eyeSize: Float = 1
    var outline = "FAFAF7"
    var outlineWidth: Float = 1
    var inner = "161616"
    var nose = false
    var accent = "E5B437"
    var accessory = Accessory.none
    var accessoryColor = "D8392F"
    var chub: Float = 1
    var head: Float = 1
    var ears: Float = 1
    var tail: Float = 1
    var fluff: Float = 1
    var word = "MEOW!"
    var emoji = "⛄"
    var imageFile: String? = nil
    var hero: Power? = nil          // optional, so styles saved before heroes existed still open
    var flat: Bool? = nil           // a pug's face, for dogs; optional for the same reason
    var bull: Bool? = nil           // and with it, a bulldog's broad jaw
    var folds: Bool? = nil          // or the folds and the dark mask of a real one. It is round, where the other two are flat like stickers
    var panda: Bool? = nil          // dark legs, shoulders, ears and eye patches, for bears with dark points
    var top: String? = nil, bottom: String? = nil, belt: String? = nil      // the clothes of a person. Skin and hair are fur and fur2
    var isPug: Bool { flat == true && animal == .dog }
    var isFolded: Bool { isPug && folds == true && bull != true }
    var isPanda: Bool { panda == true && animal == .bear }
    var isHuman: Bool { animal == .person }
    var vest: String { get { top ?? "DE2430" } set { top = newValue } }
    var trousers: String { get { bottom ?? "5A3527" } set { bottom = newValue } }
    var sash: String { get { belt ?? "F5A81C" } set { belt = newValue } }
    /// What is said about this character. People do some things in their own way, so some texts have a second one that ends in ".person".
    func text(_ key: String) -> String { L(isHuman && Lang.english?.texts[key + ".person"] != nil ? key + ".person" : key) }
    /// Ready-made colours for people, from light to dark.
    static let skins = ["FFE3D3", "FAD0B8", "F1BE98", "DDA071", "C28352", "A3673B", "7F4B2A", "5A3320", "3B2219"]
    static let hairs = ["17161B", "3A241B", "6B4226", "A5673A", "E0B566", "B23A24", "8C8C94", "DCD8D3", "3E86D0"]
    var power: Power { get { hero ?? .none } set { hero = newValue == .none ? nil : newValue } }

    static let builtins: [Style] = [
        Style(id: "midnight"),
        Style(id: "marmalade", name: "Marmalade", pattern: .tabby, fur: "F08C2E", fur2: "B9531A", eye: "FFFFFF", pupil: "1A1210", pupilSize: 0.84, inner: "F6B07A", nose: false),
        Style(id: "tuxedo", name: "Tuxedo", pattern: .tuxedo, fur: "17181C", fur2: "FBFAF6", eye: "8CCB5E", pupil: "0B0B0B", pupilSize: 0.7, outline: "D9DCE3", inner: "E9A7A7", nose: true, accessory: .bow),
        Style(id: "calico", name: "Calico", pattern: .patches, fur: "FBF5EA", fur2: "E58A3A", eye: "5B9E6B", pupil: "171310", pupilSize: 0.74, outline: "C9BBA6", inner: "F2B6AC", nose: true),
        Style(id: "siamese", name: "Siamese", pattern: .points, fur: "EFE2CC", fur2: "4A382F", eye: "6FB6E8", pupil: "14202B", pupilSize: 0.62, inner: "6B5145", nose: false),
        Style(id: "smoke", name: "Smoke", pattern: .tabby, fur: "8E97A3", fur2: "59626F", eye: "F2D24B", pupil: "15181C", pupilSize: 0.66, inner: "C8A3A6", nose: true, accessory: .collar, chub: 1.1),
        Style(id: "fox", name: "Fox", animal: .fox, pattern: .tuxedo, fur: "E2642B", fur2: "FFF6EA", eye: "2A1712", pupil: "1A0E0A", pupilSize: 0.9, eyeSize: 0.85, inner: "3A2019", nose: true, ears: 1.05, tail: 1.05, fluff: 2.6, word: "YIP!"),
        Style(id: "bunny", name: "Bunny", animal: .bunny, pattern: .solid, fur: "FFF9F3", fur2: "F3DCD3", eye: "3A2B2B", pupil: "241919", pupilSize: 0.9, outline: "D9C6BF", inner: "F6B8BE", nose: true, accent: "F08CA0", word: "SQUEAK!"),
        Style(id: "bear", name: "Bear", animal: .bear, pattern: .solid, fur: "8A5A3A", fur2: "D9B48C", eye: "20130C", pupil: "160C07", pupilSize: 0.9, eyeSize: 0.8, inner: "D9B48C", nose: true, chub: 1.18, word: "ROAR!"),
        Style(id: "panda", name: "Panda", animal: .bear, pattern: .points, fur: "FBF8F1", fur2: "26262C", eye: "FFFFFF", pupil: "17130F", pupilSize: 0.82, eyeSize: 0.72, outline: "CFC9BC", inner: "3B3B44", nose: true, chub: 1.34, head: 1.12, ears: 0.95, word: "ROAR!", panda: true),
        Style(id: "puppy", name: "Pointer", animal: .dog, pattern: .patches, fur: "FFF4E2", fur2: "A86A3D", eye: "2A1B12", pupil: "1B110B", pupilSize: 0.9, outline: "CDB79C", inner: "A86A3D", nose: true, accessory: .collar, accessoryColor: "3E8EDE", word: "WOOF!"),
        Style(id: "pug", name: "Puppy", animal: .dog, fur: "F1D1A0", fur2: "60422D", eye: "FFFFFF", pupil: "1D1410", pupilSize: 0.65, eyeSize: 1.1, inner: "60422D", nose: true, chub: 1.32, head: 1.12, word: "WOOF!", flat: true),      // it was called Pug before there was one with folds, and the one above was the Puppy. They keep their ids for the people who chose them
        Style(id: "foldedpug", name: "Pug", animal: .dog, fur: "F1D1A0", fur2: "60422D", eye: "784A29", pupil: "1D1410", pupilSize: 0.65, eyeSize: 1.1, inner: "60422D", nose: true, chub: 1.32, head: 1.12, word: "WOOF!", flat: true, folds: true),
        Style(id: "bulldog", name: "Luiz", animal: .dog, pattern: .patches, fur: "F0E7E1", fur2: "A84C22", eye: "FFFFFF", pupil: "4A2817", pupilSize: 0.7, eyeSize: 0.95, inner: "A84C22", nose: true, chub: 1.4, head: 1.16, ears: 0.68, tail: 0.6, word: "WOOF!", flat: true, bull: true),
        Style(id: "santa", name: "Santa Paws", fur: "050505", accessory: .santa),
        Style(id: "frog", name: "Emoji", animal: .picture, word: "BRRR!", emoji: "⛄"),      // a snowman. It was a frog once, and keeps the id for the people who chose it
        Style(id: "nezha", name: "NeZha", animal: .person, fur: "FAD0B8", fur2: "17161B", eye: "8A2F16", inner: "F0846B", nose: true, accent: "F0405A", accessoryColor: "D8382E", word: "HELLO!"),
        // Heroes: fur2 is the suit, accessoryColor the cape and boots, accent the power.
        Style(id: "voltpaw", name: "Voltpaw", animal: .cat, pattern: .hood, fur: "FFD9A0", fur2: "4B2A9B", eye: "FFFFFF", pupil: "1B1036", pupilSize: 0.72, inner: "FFC83D", nose: true, accent: "27C4F5", accessory: .cape, accessoryColor: "FFC21F", word: "ZAP!", hero: .lightning),
        Style(id: "emberfox", name: "Emberfox", animal: .fox, pattern: .suit, fur: "E2642B", fur2: "2C2A33", eye: "FFFFFF", pupil: "1A0E0A", pupilSize: 0.75, eyeSize: 0.95, inner: "3A2019", nose: true, accent: "FF7A1A", accessory: .cape, accessoryColor: "E8352B", ears: 1.05, tail: 1.05, fluff: 2.6, word: "FWOOSH!", hero: .fire),
        Style(id: "frostbun", name: "Frostbun", animal: .bunny, pattern: .suit, fur: "FFFFFF", fur2: "3D8FD1", eye: "FFFFFF", pupil: "123A5E", pupilSize: 0.78, outline: "D3E6F2", inner: "A9DCF5", nose: true, accent: "5BC4F0", accessory: .cape, accessoryColor: "BFEAFB", word: "BRRR!", hero: .ice),
        Style(id: "bouldor", name: "Bouldor", animal: .bear, pattern: .suit, fur: "A8704A", fur2: "1F8A63", eye: "FFFFFF", pupil: "160C07", pupilSize: 0.75, eyeSize: 0.9, inner: "D9B48C", nose: true, accent: "E0A03A", accessory: .cape, accessoryColor: "E8702A", chub: 1.24, word: "BOOM!", hero: .quake),
        Style(id: "duskclaw", name: "Duskclaw", animal: .cat, pattern: .hood, fur: "8D8797", fur2: "1E1B2B", eye: "7CF0B4", pupil: "10131A", pupilSize: 0.5, inner: "4A3F6B", accent: "7A4FE0", accessory: .cape, accessoryColor: "5038B0", word: "POOF!", hero: .shadow),
        Style(id: "novahound", name: "Novahound", animal: .dog, pattern: .suit, fur: "FFF4E2", fur2: "0F8B8D", eye: "FFFFFF", pupil: "1B110B", pupilSize: 0.78, outline: "CDB79C", inner: "A86A3D", nose: true, accent: "FFC933", accessory: .cape, accessoryColor: "F0569A", word: "TA-DA!", hero: .stars),
    ]
    /// What people read. A style is saved with its English words, and words somebody typed are never translated.
    var title: String { let b = Style.builtins.first { $0.id == id }; return b?.name == name ? L("style.\(id)") : name }
    var says: String { Style.words[word].map { L("word.\($0)") } ?? word }
    /// How it says hello in any of the languages. Without a word of its own it borrows the one of its kind.
    func greets(_ l: Language?) -> String {
        let own = word.trimmingCharacters(in: .whitespaces).isEmpty ? animal.word : word
        return Style.words[own].map { l?.texts["word.\($0)"] ?? Lang.english?.texts["word.\($0)"] ?? own } ?? own
    }
    private static let words = ["MEOW!": "meow", "YIP!": "yip", "SQUEAK!": "squeak", "ROAR!": "roar", "WOOF!": "woof", "HEY!": "hey", "HELLO!": "hello", "RIBBIT!": "ribbit", "ZAP!": "zap", "FWOOSH!": "fwoosh", "BRRR!": "brrr", "BOOM!": "boom", "POOF!": "poof", "TA-DA!": "tada"]
    var isBuiltin: Bool { Style.builtins.contains { $0.id == id } }

    static func random(_ a: Animal) -> Style {
        func hex(_ h: CGFloat, _ s: CGFloat, _ b: CGFloat) -> String { NSColor(hue: h.truncatingRemainder(dividingBy: 1), saturation: s, brightness: b, alpha: 1).hex }
        var s = Style()
        s.id = UUID().uuidString
        s.name = L("surprise.names").split { ",，、".contains($0) }.map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }.randomElement() ?? "Biscuit"
        s.animal = a
        if a == .picture { s.emoji = ["🐸", "🐼", "🐷", "🐵", "🐧", "🦉", "🦄", "🐢"].randomElement()! }
        s.word = s.animal.word
        s.pattern = Pattern.allCases.filter { $0.rawValue < 6 }.randomElement()!
        let h = CGFloat.random(in: 0...1), dark = Bool.random()
        s.fur = hex(h, .random(in: 0.15...0.7), dark ? .random(in: 0.1...0.35) : .random(in: 0.75...1))
        s.fur2 = hex(h + .random(in: -0.08...0.08), .random(in: 0.2...0.7), dark ? .random(in: 0.6...1) : .random(in: 0.3...0.6))
        s.eye = hex(h + 0.5, 0.65, 0.95)
        s.pupil = "101010"
        s.pupilSize = .random(in: 0.6...0.85)
        s.inner = hex(0.98, 0.3, 0.92)
        s.nose = Bool.random()
        s.accent = s.eye
        s.accessory = Accessory.of(a).randomElement()!
        s.accessoryColor = hex(h + 0.35, 0.75, 0.85)
        s.chub = .random(in: 0.88...1.22); s.head = .random(in: 0.9...1.15)
        s.ears = .random(in: 0.8...1.25); s.tail = .random(in: 0.7...1.2)
        s.fluff = s.animal == .fox ? 2.4 : .random(in: 0.9...1.9)
        if a == .person { s.dress(h, hex) }
        return s
    }
    /// Skin, hair and clothes by chance. `h`: the colour that the vest and the sash go with.
    private mutating func dress(_ h: CGFloat, _ hex: (CGFloat, CGFloat, CGFloat) -> String) {
        fur = Style.skins.randomElement()!; fur2 = Style.hairs.randomElement()!; pattern = .solid; inner = hex(0.02, 0.55, 0.92)
        eye = ["8A2F16", "5B3A1E", "2F6B4B", "2F62A8", "4A4A55"].randomElement()!; pupilSize = .random(in: 0.62...0.78); head = .random(in: 0.94...1.08)
        vest = hex(h, .random(in: 0.6...0.85), .random(in: 0.65...0.95)); trousers = hex(h + .random(in: 0.3...0.7), .random(in: 0.3...0.6), .random(in: 0.25...0.5))
        sash = hex(h + .random(in: 0.08...0.2), .random(in: 0.65...0.9), 0.96); accent = vest
    }
}

extension NSColor {
    convenience init(hex: String) {
        let v = UInt32(hex, radix: 16) ?? 0
        self.init(srgbRed: CGFloat(v >> 16 & 255) / 255, green: CGFloat(v >> 8 & 255) / 255, blue: CGFloat(v & 255) / 255, alpha: 1)
    }
    var hex: String {
        guard let c = usingColorSpace(.sRGB) else { return "000000" }
        let f = { (x: CGFloat) in Int((min(max(x, 0), 1) * 255).rounded()) }
        return String(format: "%02X%02X%02X", f(c.redComponent), f(c.greenComponent), f(c.blueComponent))
    }
    var rgba: SIMD4<Float> {
        let c = usingColorSpace(.sRGB) ?? .black
        return SIMD4(Float(c.redComponent), Float(c.greenComponent), Float(c.blueComponent), 1)
    }
}
