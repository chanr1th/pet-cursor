import SwiftUI

extension Font {
    /// The system font, with Nokora for Khmer.
    static func app(size: CGFloat, weight: Font.Weight = .regular, design: Font.Design = .default) -> Font {
        let weights: [Font.Weight: NSFont.Weight] = [.medium: .medium, .semibold: .semibold, .bold: .bold, .black: .black], w = weights[weight] ?? .regular
        let f = NSFont.systemFont(ofSize: size, weight: w), round = design == .rounded ? f.fontDescriptor.withDesign(.rounded).flatMap { NSFont(descriptor: $0, size: size) } : nil
        return Font(Lang.reading(round ?? f, w) as CTFont)
    }
}

/// How the settings look and move. Yarn is what everybody starts with.
enum Look: String, CaseIterable, Identifiable {
    case yarn, parts
    var id: String { rawValue }
    static var now = Look.yarn                                           // for drawings that don't know the model
    var accentHex: String { self == .yarn ? "C23A54" : "E5B437" }
    var pageHex: String { self == .yarn ? "EDC5C3" : "F1E0B2" }
    var accent: Color { .hex(accentHex) }
    var page: Color { .hex(pageHex) }                                    // behind the cards
    var card: Color { self == .yarn ? .hex("FBF1E6") : .hex("FFFAEC") }
    var tile: Color { self == .yarn ? .white : .hex("F7EBC8") }          // on a card
    var soft: Color { self == .yarn ? .hex("7B4349") : .hex("6E5A2B") }  // quiet text on the page
    var badge: String { self == .yarn ? "D9566D" : "F3CB57" }
    var icon: (String, String) { self == .yarn ? ("DE5F76", "A92C46") : ("F3CB57", "DDA526") }     // app icon, top and bottom
    var ink: Color { self == .yarn ? .white : .black }                    // on top of the accent
}
extension Color { static func hex(_ h: String) -> Color { Color(nsColor: NSColor(hex: h)) } }

/// The small drawings: handles of the "cat parts" sliders, and the tabs. Drawn on a square of 52.
enum Bit {
    case coat, eyeSize, pupilSize, body, head, ears, tail, fluff, extras, edge, size, opacity, volume

    func draw(_ g: GraphicsContext, _ side: CGFloat, _ f: CGFloat, _ s: Style) {
        var c = g; c.scaleBy(x: side / 52, y: side / 52)
        let fur = Color.hex(s.fur), two = Color.hex(s.fur2), dark = Color.hex(s.pupil), rim = GraphicsContext.Shading.color(.black.opacity(0.2))
        func oval(_ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat) -> Path { Path(ellipseIn: CGRect(x: x - rx, y: y - ry, width: rx * 2, height: ry * 2)) }
        func poly(_ p: [(CGFloat, CGFloat)]) -> Path { Path { q in q.addLines(p.map { CGPoint(x: $0.0, y: $0.1) }); q.closeSubpath() } }
        func line(_ p: Path, _ k: Color, _ w: CGFloat) { c.stroke(p, with: .color(k), style: StrokeStyle(lineWidth: w, lineCap: .round, lineJoin: .round)) }
        func curve(_ a: CGPoint, _ b: CGPoint, _ d: CGPoint, _ e: CGPoint) -> Path { Path { $0.move(to: a); $0.addCurve(to: e, control1: b, control2: d) } }
        func paw(_ z: CGFloat, _ k: Color) {
            if s.isHuman { Bit.face(c, 26, 28, z, s); return }
            var h = c; h.translateBy(x: 26, y: 27); h.scaleBy(x: z, y: z)
            for (x, y, rx, ry) in [(0, 7, 13, 10.5), (-15, -4, 4.8, 6.5), (-5.5, -12, 4.8, 6.5), (5.5, -12, 4.8, 6.5), (15, -4, 4.8, 6.5)] as [(CGFloat, CGFloat, CGFloat, CGFloat)] { h.fill(oval(x, y, rx, ry), with: .color(k)); h.stroke(oval(x, y, rx, ry), with: rim, lineWidth: 1) }
        }
        switch self {
        case .eyeSize: let r = 8 + 13 * f; c.fill(oval(26, 26, r, r), with: .color(.hex(s.eye))); c.stroke(oval(26, 26, r, r), with: rim, lineWidth: 1.5); c.fill(oval(26, 26, r * 0.6, r * 0.6), with: .color(dark)); c.fill(oval(28 + 3 * f, 23 - 3 * f, 2 + 2 * f, 2 + 2 * f), with: .color(.white))
        case .pupilSize: c.fill(oval(26, 26, 20, 20), with: .color(.hex(s.eye))); c.stroke(oval(26, 26, 20, 20), with: rim, lineWidth: 1.5); c.fill(oval(26, 26, 3 + 13 * f, 16), with: .color(dark)); c.fill(oval(31, 19, 3.5, 3.5), with: .color(.white))
        case .body where s.isHuman:
            let w: CGFloat = 9 + 6 * f, legs = Path { p in
                p.move(to: CGPoint(x: 26 - w * 0.8, y: 26)); p.addCurve(to: CGPoint(x: 26 - w * 0.45, y: 46), control1: CGPoint(x: 26 - w * 1.5, y: 34), control2: CGPoint(x: 26 - w * 1.2, y: 45)); p.addLine(to: CGPoint(x: 26, y: 37))
                p.addLine(to: CGPoint(x: 26 + w * 0.45, y: 46)); p.addCurve(to: CGPoint(x: 26 + w * 0.8, y: 26), control1: CGPoint(x: 26 + w * 1.2, y: 45), control2: CGPoint(x: 26 + w * 1.5, y: 34)); p.closeSubpath()
            }
            let arms = Path(roundedRect: CGRect(x: 26 - w - 3.5, y: 9, width: 2 * w + 7, height: 15), cornerRadius: 6)
            c.fill(arms, with: .color(fur)); c.stroke(arms, with: rim, lineWidth: 1); c.fill(legs, with: .color(.hex(s.trousers))); c.stroke(legs, with: rim, lineWidth: 1); Bit.vest(c, s, w)
            line(Path { $0.move(to: CGPoint(x: 26 - w * 0.8, y: 26.5)); $0.addLine(to: CGPoint(x: 26 + w * 0.8, y: 26.5)) }, .hex(s.sash), 4)
        case .body:
            let p = Path(roundedRect: CGRect(x: 16 - 10 * f, y: 13, width: 20 + 20 * f, height: 26), cornerRadius: 13)
            for x in [20 - 6 * f, 32 + 6 * f] { c.fill(oval(x, 39, 4.5, 4.5), with: .color(two)); c.stroke(oval(x, 39, 4.5, 4.5), with: rim, lineWidth: 1) }
            c.fill(p, with: .color(fur)); c.stroke(p, with: rim, lineWidth: 1)
        case .head: Bit.face(c, 26, 29, 0.62 + 0.5 * f, s)
        case .ears where s.isHuman:
            let ear = Bit.egg(14, 26, 5 + 5 * f, 7 + 7 * f, 8), hole = Bit.egg(14.5, 26, 2.6 + 3 * f, 4 + 4.4 * f, 8)
            for e in [ear, Bit.flip(ear, 26)] { c.fill(e, with: .color(fur)); c.stroke(e, with: rim, lineWidth: 1.5) }
            for e in [hole, Bit.flip(hole, 26)] { c.fill(e, with: .color(.hex(s.inner))) }
        case .ears: Bit.ears(c, f, s)
        case .tail: let p = curve(CGPoint(x: 10, y: 42), CGPoint(x: 14 + 22 * f, y: 46), CGPoint(x: 22 + 22 * f, y: 40 - 10 * f), CGPoint(x: 18 + 18 * f, y: 34 - 26 * f)); line(p, .black.opacity(0.2), 9.5); line(p, fur, 8)
        case .fluff:
            let p = curve(CGPoint(x: 13, y: 40), CGPoint(x: 32, y: 43), CGPoint(x: 39, y: 30), CGPoint(x: 32, y: 15))
            line(p, .black.opacity(0.2), 6.5 + 17 * f); line(p, fur, 5 + 17 * f); line(Path { $0.move(to: CGPoint(x: 33, y: 18)); $0.addLine(to: CGPoint(x: 32, y: 14)) }, two, 3 + 14 * f)
        case .edge: let r = 13 + 4 * f; line(oval(26, 26, r, r), .black.opacity(0.22), 2.5 + 8 * f); line(oval(26, 26, r, r), .hex(s.outline), 1 + 8 * f); c.fill(oval(26, 26, 12, 12), with: .color(fur))
        case .size: paw(0.45 + 0.6 * f, fur)
        case .opacity: c.opacity = 0.15 + 0.85 * f; paw(0.95, fur)
        case .volume:
            c.fill(oval(14, 26, 4 + 3 * f, 4 + 3 * f), with: .color(dark))
            for i in 0..<3 { let x = 23 + CGFloat(i) * 7, h = 7 + CGFloat(i) * 4; line(Path { $0.move(to: CGPoint(x: x, y: 26 - h)); $0.addQuadCurve(to: CGPoint(x: x, y: 26 + h), control: CGPoint(x: x + 7, y: 26)) }, dark.opacity(f > CGFloat(i) * 0.33 ? 1 : 0.15), 4) }
        case .coat where s.isHuman:
            let p = Path(roundedRect: CGRect(x: 15, y: 9, width: 22, height: 32), cornerRadius: 7); c.fill(p, with: .color(fur)); c.stroke(p, with: rim, lineWidth: 1)
            var h = c; h.translateBy(x: 26, y: 11); h.scaleBy(x: 1.25, y: 1.75); h.translateBy(x: -26, y: -11); Bit.vest(h, s, 11)
            line(Path { $0.move(to: CGPoint(x: 13.5, y: 41)); $0.addLine(to: CGPoint(x: 38.5, y: 41)) }, .hex(s.sash), 5)
        case .coat:
            let p = Path(roundedRect: CGRect(x: 8, y: 11, width: 36, height: 30), cornerRadius: 12); c.fill(p, with: .color(fur)); c.stroke(p, with: rim, lineWidth: 1); var h = c; h.clip(to: p)
            for x in [17.0, 26, 35] as [CGFloat] { h.stroke(Path { $0.move(to: CGPoint(x: x + 3, y: 9)); $0.addQuadCurve(to: CGPoint(x: x + 1, y: 30), control: CGPoint(x: x - 4, y: 20)) }, with: .color(two), style: StrokeStyle(lineWidth: 4.5, lineCap: .round)) }
        case .extras:
            let k = Color.hex(s.accessoryColor), b = poly([(26, 26), (8, 15), (8, 37)]), d = poly([(26, 26), (44, 15), (44, 37)])
            for p in [b, d] { line(p, .black.opacity(0.2), 6); line(p, k, 4); c.fill(p, with: .color(k)) }; c.fill(oval(26, 26, 6, 6), with: .color(k)); c.stroke(oval(26, 26, 6, 6), with: .color(.black.opacity(0.35)), lineWidth: 1.5)
        }
    }
    /// An open vest with a bright hem, `w` wide to both sides.
    private static func vest(_ c: GraphicsContext, _ s: Style, _ w: CGFloat) {
        let half = Path { p in
            p.move(to: CGPoint(x: 26 - w, y: 13)); p.addQuadCurve(to: CGPoint(x: 26 - w * 0.34, y: 9.5), control: CGPoint(x: 26 - w * 0.7, y: 9)); p.addLine(to: CGPoint(x: 26 - w * 0.24, y: 25)); p.addLine(to: CGPoint(x: 26 - w, y: 25)); p.closeSubpath()
        }
        for e in [half, flip(half, 26)] { c.fill(e, with: .color(.hex(s.vest))); c.stroke(e, with: .color(.hex(s.sash)), style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round)) }
    }
    private static func bow(_ a: (CGFloat, CGFloat), _ b: (CGFloat, CGFloat), _ d: (CGFloat, CGFloat)) -> Path { Path { $0.move(to: CGPoint(x: a.0, y: a.1)); $0.addQuadCurve(to: CGPoint(x: d.0, y: d.1), control: CGPoint(x: b.0, y: b.1)) } }
    private static func egg(_ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat, _ turn: CGFloat = 0) -> Path {
        Path(ellipseIn: CGRect(x: -rx, y: -ry, width: rx * 2, height: ry * 2)).applying(CGAffineTransform(translationX: x, y: y).rotated(by: turn * .pi / 180))
    }
    private static func shape(_ p: [(CGFloat, CGFloat)]) -> Path { Path { q in q.addLines(p.map { CGPoint(x: $0.0, y: $0.1) }); q.closeSubpath() } }
    private static func flip(_ p: Path, _ middle: CGFloat = 0) -> Path { p.applying(CGAffineTransform(a: -1, b: 0, c: 0, d: 1, tx: 2 * middle, ty: 0)) }
    /// Whose head it is. Dogs with a flat face, and the panda, don't look like the others of their kind.
    static func kind(_ s: Style) -> String { s.isPug ? (s.bull == true ? "bulldog" : s.folds == true ? "folds" : "pug") : s.isPanda ? "panda" : s.animal.rawValue }
    private static func earColour(_ s: Style) -> Color { .hex(s.isPug || s.isPanda || s.animal == .dog && s.pattern == .patches ? s.fur2 : s.fur) }
    private static func leftEar(_ kind: String) -> Path {
        switch kind {
        case "bunny": return egg(-6, -12, 3.6, 10, -8)
        case "bear", "panda": return egg(-12.5, -11, 5, 5)
        case "pug", "folds": return shape([(-7, -14), (-17.5, -11.5), (-15.5, -2)])
        case "bulldog": return shape([(-9, -14), (-18, -12.5), (-17, -5)])
        case "dog": return Path { p in
            p.move(to: CGPoint(x: -8, y: -13)); p.addCurve(to: CGPoint(x: -19.5, y: -2), control1: CGPoint(x: -13, y: -16.5), control2: CGPoint(x: -19.5, y: -11))
            p.addCurve(to: CGPoint(x: -15, y: 7.5), control1: CGPoint(x: -19.5, y: 4.5), control2: CGPoint(x: -17.5, y: 8)); p.addCurve(to: CGPoint(x: -8, y: -13), control1: CGPoint(x: -12, y: 6.5), control2: CGPoint(x: -12.5, y: -4)); p.closeSubpath()
        }
        default: return shape([(-17, -2), (-14, -23), (-3, -13)])
        }
    }
    private static let foxHead = Path { p in
        p.move(to: CGPoint(x: -18, y: -3)); p.addCurve(to: CGPoint(x: 18, y: -3), control1: CGPoint(x: -17, y: -18), control2: CGPoint(x: 17, y: -18))
        p.addCurve(to: CGPoint(x: 0, y: 16), control1: CGPoint(x: 18, y: 7), control2: CGPoint(x: 7, y: 11)); p.addCurve(to: CGPoint(x: -18, y: -3), control1: CGPoint(x: -7, y: 11), control2: CGPoint(x: -18, y: 7)); p.closeSubpath()
    }
    /// The ears for the slider and the tab, on the square of 52.
    private static func ears(_ c: GraphicsContext, _ f: CGFloat, _ s: Style) {
        let k = kind(s), hue = earColour(s), r = 4.5 + 5 * f, t = 30 - 25 * f, ear: Path; var hole: Path?
        switch k {
        case "bear", "panda": ear = egg(14, 40 - r, r, r); if k == "bear" { hole = egg(14, 40 - r, r * 0.55, r * 0.55) }
        case "bunny": let l = 9 + 11 * f; ear = egg(15, 45 - l, 5.5, l, -5); hole = egg(15, 45 - l, 2.6, l * 0.72, -5)
        case "dog": let l = 10 + 9 * f; ear = egg(13, 8 + l, 6.5, l, 12)
        case "pug", "folds", "bulldog": ear = shape([(23, 14), (5, 15), (9, 24 + 18 * f)])      // they fold down
        default: ear = shape([(5, 42), (14, t), (23, 42)]); hole = shape([(10, 40), (14, t + 10), (18, 40)])
        }
        for e in [ear, flip(ear, 26)] {
            c.stroke(e, with: .color(.black.opacity(0.2)), style: StrokeStyle(lineWidth: 6, lineCap: .round, lineJoin: .round)); c.stroke(e, with: .color(hue), style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round)); c.fill(e, with: .color(hue))
        }
        if let h = hole { for e in [h, flip(h, 26)] { c.fill(e, with: .color(.hex(s.inner))) } }
    }
    /// The pet's head from the front, for the switches, the languages and the slider. Every kind has its own; an emoji is its own head.
    static func face(_ g: GraphicsContext, _ x: CGFloat, _ y: CGFloat, _ z: CGFloat, _ s: Style) {
        var h = g; h.translateBy(x: x, y: y); h.scaleBy(x: z, y: z); let k = kind(s)
        if s.animal == .picture { if let i = Sticker.image(s) { h.draw(Image(decorative: i, scale: 1), in: CGRect(x: -22, y: -26, width: 44, height: 44)) }; return }
        if s.isHuman { human(h, s); return }
        let fur = Color.hex(s.fur), two = Color.hex(s.fur2), inner = Color.hex(s.inner), black = Color.hex("1B1412"), shade = Color.black.opacity(0.22), hue = earColour(s), hang = s.animal == .dog
        let ear = leftEar(k), head = k == "fox" ? foxHead : k == "bunny" ? egg(0, 4, 14.5, 11.5) : egg(0, 0, 18, 15)
        func both(_ p: Path, _ c: Color) { h.fill(p, with: .color(c)); h.fill(flip(p), with: .color(c)) }
        func rim(_ p: Path, _ c: Color, _ w: CGFloat) { for q in [p, flip(p)] { h.stroke(q, with: .color(c), style: StrokeStyle(lineWidth: w, lineCap: .round, lineJoin: .round)) } }
        func eyes(_ ex: CGFloat, _ ey: CGFloat, _ r: CGFloat) { both(egg(-ex, ey, r, r), .hex(s.eye)); both(egg(-ex, ey, r * 0.62, r * 0.62), .hex(s.pupil)) }
        func nose(_ ny: CGFloat, _ r: CGFloat, _ c: Color, mouth: Bool = true) {
            let low = ny + r + 1.6
            if mouth { rim(bow((0, ny), (0, ny + 1), (0, low)), black, 1); rim(bow((0, low), (-1.2, low + 1.8), (-3.4, low + 0.8)), black, 1) }
            h.fill(egg(0, ny, r, r * 0.72), with: .color(c))
        }
        rim(ear, shade, 5); h.stroke(head, with: .color(shade), lineWidth: 2.4)
        if !hang {
            both(ear, hue); rim(ear, hue, 3)
            if k == "fox" { both(shape([(-13.6, -10), (-13.2, -19), (-7.5, -13)]), inner) }; if k == "bear" { both(egg(-12.5, -11, 3, 3), inner) }; if k == "bunny" { both(egg(-6, -12, 1.9, 7.5, -8), inner) }
        }
        h.fill(head, with: .color(fur)); let whole = h; h.clip(to: head)
        switch k {
        case "fox": both(egg(-10.5, 10, 10.5, 7, 24), two); h.fill(egg(0, 13, 6, 5), with: .color(two))
        case "panda": both(egg(-7.8, -0.5, 5.4, 6.8, 28), two)
        case "bear": h.fill(egg(0, 7.5, 7.8, 5.8), with: .color(two))
        case "pug": h.fill(egg(0, 8, 10.5, 9), with: .color(two)); h.stroke(bow((-4.5, -7.5), (0, -10.5), (4.5, -7.5)), with: .color(two), lineWidth: 1.4)
        case "folds":
            let mask = Color.hex("3F2A1E"); both(egg(-8.6, -1, 5.6, 5.4), mask); h.fill(egg(0, 8.4, 9.5, 8), with: .color(mask))
            for y in [CGFloat(-7.5), -10.3] { h.stroke(bow((-4, y), (0, y - 2.4), (4, y)), with: .color(shade), lineWidth: 1.2) }
        case "bulldog": both(egg(-14, -6, 10.5, 12), two)
        case "dog": if s.pattern == .patches { h.fill(egg(8.5, -3, 8.5, 9), with: .color(two)) }; h.fill(egg(0, 8, 8, 6.5), with: .color(fur))
        default: break
        }
        h = whole
        switch k {
        case "fox": eyes(7.5, -1.5, 4); nose(12.6, 2.9, black, mouth: false)
        case "bunny": eyes(6.4, 3, 3.6); nose(7.6, 1.9, inner)
        case "bear": eyes(7.5, -2.5, 3.9); nose(5, 3.1, black)
        case "panda": eyes(7.4, -1, 3.3); nose(6, 3, black)
        case "dog": eyes(7.2, -2.5, 4.2); nose(4.6, 3.7, black)
        case "pug": eyes(8.6, -1.5, 5); nose(4.4, 3.5, black, mouth: false)
        case "folds": eyes(8.3, -1.5, 4.1); nose(3.6, 3.5, black, mouth: false)
        case "bulldog": eyes(8, -3, 4.3); both(egg(-4.9, 8.8, 5.8, 5), fur); rim(egg(-4.9, 8.8, 5.8, 5), shade, 1); nose(4, 4, black, mouth: false)
        default: eyes(7.5, 0, 4.5)
        }
        if hang { rim(ear, shade, 4.4); both(ear, hue); rim(ear, hue, 3) }
    }
    /// A person's head: two buns with ribbons, straight bangs, and a red mark between the brows.
    private static func human(_ h: GraphicsContext, _ s: Style) {
        let skin = Color.hex(s.fur), hair = Color.hex(s.fur2), red = Color.hex("D8232B"), black = Color.hex("1B1412"), shade = Color.black.opacity(0.22)
        func both(_ p: Path, _ c: Color) { h.fill(p, with: .color(c)); h.fill(flip(p), with: .color(c)) }
        func rim(_ p: Path, _ c: Color, _ w: CGFloat) { for q in [p, flip(p)] { h.stroke(q, with: .color(c), style: StrokeStyle(lineWidth: w, lineCap: .round, lineJoin: .round)) } }
        let bun = egg(-11.5, -17.5, 6, 5.8), ear = egg(-16.2, 3.5, 3.4, 4.4), face = egg(0, 1, 15.5, 14.5), cap = egg(0, -2, 16.6, 15.5), back = shape([(-14.5, -4), (-15, 15), (15, 15), (14.5, -4)])
        rim(bun, shade, 2.4); rim(ear, shade, 2.4); for p in [back, cap, face] { h.stroke(p, with: .color(shade), style: StrokeStyle(lineWidth: 2.4, lineJoin: .round)) }
        h.fill(back, with: .color(hair)); both(bun, hair); rim(bow((-7, -12.8), (-12, -11), (-17, -5.5)), red, 2.6); both(ear, skin); both(egg(-16.4, 3.6, 1.7, 2.6), .hex(s.inner)); h.fill(face, with: .color(skin))
        var bangs = h; bangs.clip(to: shape([(-20, -22), (20, -22), (20, 4), (13.4, 4), (12.6, -5), (-12.6, -5), (-13.4, 4), (-20, 4)])); bangs.fill(cap, with: .color(hair))
        both(egg(-6.4, 3.6, 4.7, 4.9), .black.opacity(0.3)); both(egg(-6.4, 3, 4.3, 4.3), .white); both(egg(-6.1, 3, 2.9, 2.9), .hex(s.eye)); both(egg(-6.1, 3, 1.6, 1.6), black)
        for x in [CGFloat(-7), 5.2] { h.fill(egg(x, 2, 0.8, 0.8), with: .color(.white)) }
        rim(bow((-10.2, -2.6), (-7, -4.2), (-3.4, -2.8)), hair, 1.1); h.fill(egg(0, -2.8, 0.9, 1.5), with: .color(red)); h.stroke(bow((-3.6, 9.6), (0, 12), (3.6, 9.6)), with: .color(black), style: StrokeStyle(lineWidth: 1.1, lineCap: .round))
    }
}
struct BitView: View {
    let part: Bit, f: CGFloat, style: Style; var side: CGFloat = 40
    var body: some View { Canvas { g, _ in part.draw(g, side, f, style) }.frame(width: side, height: side).accessibilityHidden(true) }
}
struct FaceView: View {
    let style: Style; var side: CGFloat = 26
    var body: some View { Canvas { g, _ in Bit.face(g, side / 2, side * 0.58, side / 44, style) }.frame(width: side, height: side).accessibilityHidden(true) }
}

// ---- yarn
struct Ball: View {
    var color = Look.yarn.accent, side: CGFloat = 36
    var body: some View { Canvas { g, _ in Ball.draw(g, CGPoint(x: side / 2, y: side / 2), side / 2 - 1, color, 0) }.frame(width: side, height: side).accessibilityHidden(true) }
    static func draw(_ g: GraphicsContext, _ at: CGPoint, _ r: CGFloat, _ color: Color, _ turn: Double) {
        var c = g; c.translateBy(x: at.x, y: at.y); c.rotate(by: .degrees(turn)); c.scaleBy(x: r / 21, y: r / 21)
        let o = Path(ellipseIn: CGRect(x: -21, y: -21, width: 42, height: 42)); c.fill(o, with: .color(color)); c.stroke(o, with: .color(.black.opacity(0.18)), lineWidth: 1); c.clip(to: o)
        func arc(_ a: (CGFloat, CGFloat), _ b: (CGFloat, CGFloat), _ d: (CGFloat, CGFloat), _ k: Color) { c.stroke(Path { $0.move(to: CGPoint(x: a.0, y: a.1)); $0.addQuadCurve(to: CGPoint(x: d.0, y: d.1), control: CGPoint(x: b.0, y: b.1)) }, with: .color(k), style: StrokeStyle(lineWidth: 2.2, lineCap: .round)) }
        for (a, b, d) in [((-6, 20), (-14, 2), (-2, -20)), ((5, 20), (-2, 2), (9, -18))] as [((CGFloat, CGFloat), (CGFloat, CGFloat), (CGFloat, CGFloat))] { arc(a, b, d, .black.opacity(0.22)) }
        for (a, b, d) in [((-18, -8), (2, -18), (18, -4)), ((-20, 1), (2, -11), (21, 4)), ((-17, 10), (2, -2), (18, 11))] as [((CGFloat, CGFloat), (CGFloat, CGFloat), (CGFloat, CGFloat))] { arc(a, b, d, .white.opacity(0.55)) }
    }
}
/// A ball of yarn that rolls along and leaves a strand behind, which wobbles for a moment.
private struct Rope: View {
    let f: CGFloat
    @State private var from = Date.distantPast
    @State private var push = 0.0
    @State private var live = false
    @Environment(\.accessibilityReduceMotion) private var calm
    var body: some View {
        TimelineView(.animation(paused: !live)) { now in
            Canvas { g, z in
                let R: CGFloat = 18, t = now.date.timeIntervalSince(from), w = live ? push * exp(-t * 3.6) * cos(t * 26) : 0, x = R + f * (z.width - 2 * R), y = z.height / 2 + 7, n = max(1, Int((x / 20).rounded()))
                g.stroke(Path { $0.move(to: CGPoint(x: x, y: y)); $0.addLine(to: CGPoint(x: z.width - 4, y: y)) }, with: .color(.hex("D9C6B1")), style: StrokeStyle(lineWidth: 3, lineCap: .round, dash: [1, 8]))
                let p = Path { p in p.move(to: CGPoint(x: 4, y: y)); let s = (x - 4) / CGFloat(n), a = (4.5 + CGFloat(w) * 12) * (1 + (1 - f) * 0.5)
                    for i in 0..<n { p.addQuadCurve(to: CGPoint(x: 4 + s * CGFloat(i + 1), y: y), control: CGPoint(x: 4 + s * (CGFloat(i) + 0.5), y: y + (i % 2 == 0 ? a : -a))) } }
                g.stroke(p, with: .color(Look.yarn.accent), style: StrokeStyle(lineWidth: 5.5, lineCap: .round)); g.stroke(p, with: .color(.white.opacity(0.4)), style: StrokeStyle(lineWidth: 1.8, dash: [3, 6]))
                g.fill(Path(ellipseIn: CGRect(x: 0, y: y - 4.5, width: 9, height: 9)), with: .color(.hex("8B6A4A")))
                Ball.draw(g, CGPoint(x: x, y: z.height / 2), R - 1, Look.yarn.accent, Double(x / R) * 57)
            }
        }.onChange(of: f) { old, new in
            guard !calm else { return }
            let t = Date().timeIntervalSince(from), left = live ? push * exp(-t * 3.6) : 0
            push = max(-1, min(1, left + Double(new - old) * 5)); from = Date(); live = true; let mine = from
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) { if from == mine { live = false } }
        }
    }
}
private struct Wedge: Shape {
    func path(in r: CGRect) -> Path { Path { $0.addLines([CGPoint(x: 0, y: r.midY - 1.5), CGPoint(x: r.maxX, y: r.midY - 7), CGPoint(x: r.maxX, y: r.midY + 7), CGPoint(x: 0, y: r.midY + 1.5)]); $0.closeSubpath() } }
}

struct PlaySlider: View {
    let label: String, part: Bit, look: Look, style: Style, range: ClosedRange<Double>
    @Binding var value: Double
    var done: (() -> Void)?
    @State private var grab: CGFloat?
    @FocusState private var focused: Bool
    private var f: CGFloat { CGFloat(max(0, min(1, (value - range.lowerBound) / (range.upperBound - range.lowerBound)))) }
    private func put(_ x: CGFloat) { value = range.lowerBound + Double(max(0, min(1, x))) * (range.upperBound - range.lowerBound) }
    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(label).font(.app(size: 12.5, weight: .semibold))
            GeometryReader { g in
                let R: CGFloat = look == .yarn ? 18 : 20, run = max(1, g.size.width - 2 * R)
                ZStack(alignment: .leading) {
                    if look == .yarn { Rope(f: f) }
                    else {
                        Wedge().fill(Color.hex("E2E0DB")); Wedge().fill(look.accent).mask(alignment: .leading) { Rectangle().frame(width: R + f * run) }
                        BitView(part: part, f: f, style: style, side: 34).padding(3).background(Circle().fill(.white).shadow(color: .black.opacity(0.28), radius: 3, y: 1.5)).offset(x: f * run)
                    }
                }.contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 0).onChanged { d in
                    if grab == nil { let off = d.startLocation.x - (R + f * run); grab = abs(off) <= R ? off : 0 }
                    put((d.location.x - (grab ?? 0) - R) / run)
                }.onEnded { _ in grab = nil; done?() })
            }.frame(height: 40)
            .overlay { if focused { RoundedRectangle(cornerRadius: 10).stroke(Color.accentColor, lineWidth: 2) } }
            .focusable(interactions: .edit).focused($focused).focusEffectDisabled()
            .onMoveCommand { d in if d == .left || d == .right { put(f + (d == .right ? 0.04 : -0.04)); done?() } }
        }.accessibilityElement(children: .ignore).accessibilityLabel(label).accessibilityValue("\(Int((f * 100).rounded())) %")
        .accessibilityAdjustableAction { d in put(f + (d == .increment ? 0.05 : -0.05)); done?() }
    }
}

struct PlayToggle: ToggleStyle {
    let look: Look, style: Style; var plain = false          // plain: the label sits right beside it
    @Environment(\.isEnabled) private var enabled
    @Environment(\.accessibilityReduceMotion) private var calm
    func makeBody(configuration c: Configuration) -> some View {
        Button { withAnimation(calm ? nil : .spring(duration: 0.4, bounce: 0.35)) { c.isOn.toggle() } } label: {
            HStack(spacing: 10) {
                c.label.multilineTextAlignment(.leading); if !plain { Spacer(minLength: 0) }
                ZStack(alignment: .leading) {
                    if look == .yarn { Capsule().fill(c.isOn ? look.accent : .hex("D9C6B1")).frame(width: 48, height: 4).offset(x: 3); Ball(color: c.isOn ? look.accent : .hex("B9A58F"), side: 27).rotationEffect(.degrees(c.isOn ? 250 : 0)).offset(x: c.isOn ? 27 : 0) }
                    else { Capsule().fill(c.isOn ? look.accent : .hex("D2CFC8")).frame(width: 50, height: 26).offset(x: 2); FaceView(style: style, side: 30).offset(x: c.isOn ? 25 : -1, y: -1) }
                }.frame(width: 54, height: 30, alignment: .leading)
            }.contentShape(Rectangle()).opacity(enabled ? 1 : 0.45)
        }.buttonStyle(.plain).accessibilityRepresentation { Toggle(isOn: c.$isOn) { c.label } }
    }
}

/// Ready-made colours, and a well for any other one.
struct Swatches: View {
    let label: String, look: Look
    @Binding var hex: String
    var ready = Swatches.all
    static let all = ["050505", "FFFFFF", "8A5A3C", "F08A2C", "F3CB57", "D8382E", "F2A0B5", "8E4FD0", "3E86D0"]
    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(label).font(.app(size: 12.5, weight: .semibold))
            HStack(spacing: 4) {
                ZStack {
                    Circle().fill(AngularGradient(colors: [.red, .yellow, .green, .cyan, .blue, .purple, .red], center: .center)); Circle().fill(Color.hex(hex)).padding(5).overlay(Circle().stroke(.white, lineWidth: 1.5).padding(5))
                    ColorPicker(L("edit.anyColour"), selection: Binding(get: { Color.hex(hex) }, set: { hex = NSColor($0).hex }), supportsOpacity: false).labelsHidden().scaleEffect(0.7).opacity(0.02)
                }.frame(width: 27, height: 27).clipShape(Circle()).help(L("edit.anyColour"))
                ForEach(ready, id: \.self) { h in
                    let on = h.caseInsensitiveCompare(hex) == .orderedSame
                    Button { hex = h } label: {
                        Group { if look == .yarn { Ball(color: .hex(h), side: 24) } else { Circle().fill(Color.hex(h)).overlay(Circle().stroke(.black.opacity(0.18))).frame(width: 23, height: 23).padding(0.5) } }
                            .padding(1).overlay { if on { Circle().stroke(.black, lineWidth: 2).padding(-2) } }
                    }.buttonStyle(.plain).accessibilityLabel("\(label) #\(h)").accessibilityAddTraits(on ? .isSelected : [])
                }
            }
        }
    }
}

/// Choices as pictures of the character itself.
struct Tiles: View {
    struct Item: Identifiable { let id: String, label: String; var style: Style? = nil, symbol: String? = nil, picture: NSImage? = nil, on: Bool, pick: () -> Void }
    let label: String, look: Look, tint: Color, items: [Item]
    var across = 4
    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            if !label.isEmpty { Text(label).font(.app(size: 12.5, weight: .semibold)) }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: across), spacing: 6) {
                ForEach(items) { i in
                    Button(action: i.pick) {
                        VStack(spacing: 1) {
                            if let s = i.style { Image(nsImage: Thumbs.image(s, 50, face: s.isHuman)).frame(width: 50, height: 50) } else if let p = i.picture { Image(nsImage: p).frame(width: 46, height: 46) } else if let y = i.symbol { Image(systemName: y).font(.system(size: 21)).foregroundStyle(tint).shadow(color: .black.opacity(0.35), radius: 0.6).frame(height: 38) }
                            Text(i.label).font(.app(size: 10.5, weight: i.on ? .bold : .regular)).multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.8).fixedSize(horizontal: false, vertical: true).foregroundStyle(i.on ? look.ink : .black)
                        }.padding(4).frame(maxWidth: .infinity, maxHeight: .infinity).background(RoundedRectangle(cornerRadius: 10).fill(i.on ? look.accent : look.tile)).contentShape(Rectangle())
                    }.buttonStyle(.plain).accessibilityLabel(i.label).accessibilityAddTraits(i.on ? .isSelected : [])
                }
            }
        }
    }
}

// ---- languages
/// A speech bubble with a tail.
struct Bubble: Shape {
    func path(in r: CGRect) -> Path {
        let b = CGRect(x: r.minX, y: r.minY, width: r.width, height: r.height - 6)
        return Path(roundedRect: b, cornerRadius: min(13, b.height / 2)).union(Path { $0.addLines([CGPoint(x: b.minX + b.width * 0.24, y: b.maxY - 3), CGPoint(x: b.minX + b.width * 0.2, y: r.maxY), CGPoint(x: b.minX + b.width * 0.42, y: b.maxY - 3)]); $0.closeSubpath() })
    }
}
/// Every language shows how your pet says hello in it.
struct LanguagePicker: View {
    @ObservedObject var model: Model
    var close: () -> Void
    private func say(_ l: Language?) -> String { model.current.greets(l) }
    private func card(_ id: String, _ word: String, _ name: String) -> some View {
        let on = model.language == id
        return Button { model.language = id; close() } label: {
            VStack(alignment: .leading, spacing: 3) {
                Text(word).font(.app(size: 17, weight: .black, design: .rounded)).lineLimit(1).minimumScaleFactor(0.6).padding(.horizontal, 10).padding(.bottom, 6).frame(maxWidth: .infinity).frame(height: 44)
                    .background(Bubble().fill(on ? model.look.accent : .white)).background(Bubble().stroke(.black.opacity(0.14), lineWidth: 1)).foregroundStyle(on ? model.look.ink : .black)
                HStack(spacing: 5) { FaceView(style: model.current, side: 22); Text(name).font(.app(size: 12.5, weight: on ? .bold : .medium)).lineLimit(1).minimumScaleFactor(0.75) }
            }.contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityElement(children: .ignore).accessibilityLabel(name).accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
    }
    private func act(_ t: String, _ icon: String, _ a: @escaping () -> Void) -> some View { Button { close(); DispatchQueue.main.async(execute: a) } label: { Label(t, systemImage: icon).font(.app(size: 12, weight: .semibold)).padding(.horizontal, 10).frame(maxWidth: .infinity, minHeight: 30, alignment: .leading).background(RoundedRectangle(cornerRadius: 9).fill(.black.opacity(0.06))).contentShape(Rectangle()) }.buttonStyle(.plain) }
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(L("language.title")).font(.app(size: 15, weight: .bold))
            ScrollView {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 2), alignment: .leading, spacing: 12) {
                    card("", say(Lang.match(Locale.preferredLanguages) ?? Lang.english), L("language.auto"))
                    ForEach(Lang.all) { l in card(l.id, say(l), l.file == nil || l.author.isEmpty ? l.name : "\(l.name) (\(l.author))") }
                }.padding(1)
            }.frame(height: min(330, CGFloat((Lang.all.count + 2) / 2) * 81 - 10))
            VStack(spacing: 6) {
                act(L("language.add"), "plus") { model.addLanguage() }; act(L("language.create"), "pencil") { model.createLanguage() }
                if Lang.now?.file != nil { act(L("language.remove"), "trash") { model.removeLanguage() } }
            }
        }.padding(16).frame(width: 316).background(model.look.card).foregroundStyle(.black).preferredColorScheme(.light)
    }
}

// ---- the menu in the menu bar
/// A card with cat ears.
private struct Ears: Shape {
    static let up: CGFloat = 24
    func path(in r: CGRect) -> Path {
        let y = r.minY + Self.up; var p = Path(roundedRect: CGRect(x: r.minX, y: y, width: r.width, height: r.height - Self.up), cornerRadius: 24)
        let ears: [(CGFloat, CGFloat, CGFloat)] = [(r.minX + 6, r.minX + 22, r.minX + 78), (r.maxX - 6, r.maxX - 22, r.maxX - 78)]
        for (a, tip, b) in ears {
            let base = y + 24, s: CGFloat = a < b ? 1 : -1
            let p1 = CGPoint(x: a - 6 * s, y: base), p2 = CGPoint(x: tip - 5 * s, y: r.minY + 7), p3 = CGPoint(x: tip + 7 * s, y: r.minY + 5), top = CGPoint(x: tip - 2 * s, y: r.minY - 4), p4 = CGPoint(x: b, y: base)
            let ear = Path { q in q.move(to: p1); q.addLine(to: p2); q.addQuadCurve(to: p3, control: top); q.addLine(to: p4); q.closeSubpath() }
            p = p.union(ear)
        }
        return p
    }
}
struct CatMenu: View {
    @ObservedObject var model: Model
    var yarnOut: Bool, treat: () -> Void, throwYarn: () -> Void, customize: () -> Void, quit: () -> Void
    static let edge: CGFloat = 18                                  // room for the shadow
    var body: some View {
        let s = model.current, look = model.look, pic = s.animal == .picture, fur = pic ? "F3CB57" : s.isHuman ? s.vest : (s.pattern.rawValue >= 6 ? s.fur2 : s.fur), dark = NSColor(hex: fur).luma < 0.55
        VStack(spacing: 0) {
            HStack(spacing: 6) {
                VStack(alignment: .leading, spacing: 5) {
                    Text(s.title).font(.app(size: 19, weight: .bold, design: .rounded)).lineLimit(1).minimumScaleFactor(0.7)
                    Toggle(isOn: $model.enabled) { Text(L(model.enabled ? "state.on" : "state.off")).font(.app(size: 13, weight: .semibold)) }.toggleStyle(PlayToggle(look: look, style: s, plain: true))
                        .padding(.leading, 11).padding(.trailing, 6).frame(height: 36).background(Capsule().fill(.white)).foregroundStyle(.black).accessibilityLabel("Pet Cursor").help("⌃⌥⌘C")
                }.foregroundStyle(dark ? .white : .black)
                Spacer(minLength: 0)
                Image(nsImage: Thumbs.image(s, 104)).frame(width: 104, height: 100).opacity(model.enabled ? 1 : 0.45).accessibilityHidden(true)
            }.padding(.leading, 20).padding(.trailing, 12).padding(.top, Ears.up + 6).padding(.bottom, 4)

            VStack(alignment: .leading, spacing: 13) {
                ScrollViewReader { sc in
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            ForEach(model.custom.reversed() + Style.builtins) { x in
                                Button { model.selected = x.id } label: { Image(nsImage: Thumbs.image(x)).resizable().frame(width: 50, height: 50).padding(3).background(RoundedRectangle(cornerRadius: 14).fill(x.id == model.selected ? look.accent.opacity(0.4) : .black.opacity(0.05))) }
                                    .buttonStyle(.plain).id(x.id).help(x.title).accessibilityLabel(x.title).accessibilityAddTraits(x.id == model.selected ? .isSelected : [])
                            }
                        }.padding(.horizontal, 16)
                    }.onAppear { sc.scrollTo(model.selected, anchor: .center) }
                }
                Group {
                    HStack(spacing: 8) {
                        big(L("menu.treat"), treat) { Image(nsImage: Plaything.treatPicture(s, 32)) }
                        big(L(yarnOut ? "menu.yarnAway" : "menu.yarnThrow"), throwYarn) { Ball(color: look == .yarn ? .hex("F3CB57") : Look.yarn.accent, side: 30) }
                    }.disabled(!model.enabled).opacity(model.enabled ? 1 : 0.45)
                    PlaySlider(label: L("cursor.size"), part: .size, look: look, style: s, range: 36...150, value: $model.size)
                    Toggle(isOn: $model.lasers) { Text(s.text("menu.laser")).font(.app(size: 12.5, weight: .semibold)) }.toggleStyle(PlayToggle(look: look, style: s))
                    Toggle(isOn: Binding(get: { model.sounds }, set: { model.sounds = $0; model.sample() })) { Text(L("menu.sounds")).font(.app(size: 12.5, weight: .semibold)) }.toggleStyle(PlayToggle(look: look, style: s))
                    HStack(spacing: 8) {
                        foot(L("menu.customize"), "paintbrush.fill", customize).keyboardShortcut(",", modifiers: .command)
                        foot(L("menu.quit"), "power", quit).keyboardShortcut("q", modifiers: .command)
                    }
                }.padding(.horizontal, 16)
            }.padding(.vertical, 14).background(look.card)
        }.frame(width: 300).foregroundStyle(.black).background(Color.hex(fur)).clipShape(Ears())
        .background(Ears().fill(Color.hex(fur)).shadow(color: .black.opacity(0.35), radius: 9, y: 4)).overlay(Ears().stroke(.black.opacity(0.12), lineWidth: 1))
        .padding(Self.edge).preferredColorScheme(.light)
    }
    /// The two things you can do for your pet.
    private func big<P: View>(_ t: String, _ a: @escaping () -> Void, @ViewBuilder _ picture: () -> P) -> some View {
        let pic = picture()
        return Button(action: a) {
            HStack(spacing: 7) { pic.frame(width: 32, height: 32); Text(t).font(.app(size: 12.5, weight: .bold)).lineLimit(2).minimumScaleFactor(0.8).multilineTextAlignment(.leading); Spacer(minLength: 0) }
                .padding(.horizontal, 9).frame(height: 48).background(RoundedRectangle(cornerRadius: 15).fill(model.look.accent)).foregroundStyle(model.look.ink).contentShape(Rectangle())
        }.buttonStyle(.plain)
    }
    private func foot(_ t: String, _ icon: String, _ a: @escaping () -> Void) -> some View {
        Button(action: a) { HStack(spacing: 6) { Image(systemName: icon).font(.system(size: 11)); Text(t).font(.app(size: 12, weight: .semibold)).lineLimit(2).minimumScaleFactor(0.75).multilineTextAlignment(.leading) }.padding(.horizontal, 6).frame(maxWidth: .infinity).frame(height: 36).background(RoundedRectangle(cornerRadius: 12).fill(.black.opacity(0.07))).contentShape(Rectangle()) }.buttonStyle(.plain)
    }
}
extension NSColor { var luma: CGFloat { let c = usingColorSpace(.sRGB) ?? self; return 0.3 * c.redComponent + 0.59 * c.greenComponent + 0.11 * c.blueComponent } }

/// Holds the menu under the icon, and closes it when you click anywhere else.
final class MenuPanel: NSPanel {
    private var eyes: [Any] = [], gone: (() -> Void)?
    override var canBecomeKey: Bool { true }
    private static func holding(_ p: CGPoint) -> NSScreen? { NSScreen.screens.first { $0.frame.contains(p) } }
    static func screen(_ r: CGRect) -> CGRect { (holding(CGPoint(x: r.midX, y: r.midY)) ?? NSScreen.main)?.visibleFrame ?? .zero }
    /// Where the icon is. macOS sometimes says it is off the screen; then it is where the mouse just clicked.
    private static func place(_ b: NSStatusBarButton) -> CGRect {
        let r = b.window?.convertToScreen(b.convert(b.bounds, to: nil)) ?? .zero; if holding(CGPoint(x: r.midX, y: r.midY)) != nil { return r }
        let m = NSEvent.mouseLocation, s = (holding(m) ?? NSScreen.main)?.visibleFrame ?? .zero; return CGRect(x: m.x - 14, y: s.maxY, width: 28, height: 24)
    }
    init<V: View>(_ v: V, under b: NSStatusBarButton, gone: @escaping () -> Void) {
        let h = NSHostingView(rootView: v), z = h.fittingSize, at = MenuPanel.place(b), s = MenuPanel.screen(at)
        super.init(contentRect: CGRect(x: max(s.minX - 8, min(s.maxX - z.width + 8, at.midX - z.width / 2)), y: min(at.minY, s.maxY) - z.height + CatMenu.edge - 3, width: z.width, height: z.height), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        self.gone = gone; contentView = h; isOpaque = false; backgroundColor = .clear; hasShadow = false; level = .popUpMenu; isReleasedWhenClosed = false; collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        let clicks: NSEvent.EventTypeMask = [.leftMouseDown, .rightMouseDown]
        if let m = NSEvent.addGlobalMonitorForEvents(matching: clicks, handler: { [weak self] _ in if !at.contains(NSEvent.mouseLocation) { self?.close() } }) { eyes.append(m) }
        if let m = NSEvent.addLocalMonitorForEvents(matching: clicks, handler: { [weak self, weak b] e in if let self, e.window !== self, e.window !== b?.window { self.close() }; return e }) { eyes.append(m) }
    }
    override func cancelOperation(_ sender: Any?) { close() }
    override func close() { guard gone != nil else { return }; eyes.forEach(NSEvent.removeMonitor); eyes = []; super.close(); let g = gone; gone = nil; g?() }
}
