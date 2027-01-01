import AppKit
import simd

/// What the character plays with when it is left alone.
enum Plaything: String, CaseIterable, Identifiable {
    case none, any, yarn, mouse, feather, laser, fish, bone, bamboo, ball, juice, bored, shuttlecock, spear, pig, pee, opera, soup, club
    var id: String { rawValue }
    var label: String { L("toy.\(rawValue)") }
    /// Everything that pets have. People have their own games.
    static let real: [Plaything] = [.yarn, .mouse, .feather, .laser, .fish, .bone, .bamboo, .ball, .juice, .bored]
    /// What suits each animal. Juice and being bored are for everybody, and a picture can be anything.
    static func of(_ a: Animal) -> [Plaything] {
        switch a {
        case .cat: return [.yarn, .mouse, .feather, .laser, .fish, .juice, .bored]
        case .dog: return [.ball, .bone, .juice, .bored]
        case .fox: return [.mouse, .feather, .ball, .juice, .bored]
        case .bunny: return [.ball, .yarn, .juice, .bored]
        case .bear: return [.fish, .ball, .juice, .bored]
        case .picture: return real
        case .person: return [.shuttlecock, .spear, .club, .pig, .soup, .opera, .pee, .juice, .bored]
        }
    }
    /// What suits one character: a panda is a bear, but it would rather have bamboo.
    static func of(_ s: Style) -> [Plaything] { s.isPanda ? [.bamboo, .fish, .juice, .bored] : of(s.animal) }
    /// The chosen toy, or the first one that suits the pet.
    func fit(_ suits: [Plaything]) -> Plaything { self == .none || self == .any || suits.contains(self) ? self : suits[0] }
    func pick(_ suits: [Plaything]) -> Plaything { self == .any ? suits.randomElement()! : self == .none ? suits[0] : self }

    /// Where the toy is after `t` seconds of play, in cat space (x forward, y left, z up). The cat's pose follows the same clock.
    /// `hold`: how much it sticks to the nose or the mouth, which this pose has at `face`.
    struct Spot { var p = V3(42, 0, 8), turn: Float = 0, back = false, hold: Float = 0, face = V3(0, 0, 0) }
    func spot(_ t: Float) -> Spot {
        var s = Spot()
        switch self {
        case .mouse:
            let u = fmod(t, 5.6), g = 2 * Float.pi * smooth(u / 2.8)
            s.p = V3(48 + 7 * sin(2 * g), 22 * sin(g), 5); s.back = u < 2.8 && cos(g) < 0
            if u > 3.1, u < 4.6 { s.p.y = sin(t * 42) * 0.7; s.turn = sin(t * 31) * 0.05 }
        case .feather:
            s.p = V3(37 + 3 * sin(t * 2.3), 15 * sin(t * 1.9), 47 + 9 * sin(t * 3.1)); s.turn = 0.45 * sin(t * 1.9 + 1.2) + 0.12 * sin(t * 9)
        case .laser:                                            // darts about, lets itself be caught, and then sits on the nose, where nobody looks for it
            let u: Float = fmod(t, 7), n: Int = min(4, Int(u / 0.62)), wait: V3 = Self.stops[4], paws: V3 = wait + V3(0, 0, 9)
            s.face = V3(30, 0, 62)
            if u < 3.3 {
                let from: V3 = Self.stops[(n + 4) % 5], k: Float = smooth((u - 0.62 * Float(n)) / 0.19)
                s.p = from + (Self.stops[n] - from) * k; s.p.y += sin(t * 31) * 0.4
            } else if u < 4.2 {
                let k: Float = smooth((u - 3.3) / 0.15)
                s.p = wait + (paws - wait) * k
            } else {
                let k: Float = smooth((u - 4.2) / 0.3), back: Float = smooth((u - 6.3) / 0.3), up: V3 = paws + (s.face - paws) * k
                s.hold = k * (1 - back); s.p = up + (wait - up) * back
            }
        case .fish:
            let u = fmod(t, 6.4), floor = V3(42, 0, 6), held = V3(-1, 0, 53)
            if u < 2.1 { let q = frac(u / 0.7), hop = 4 * q * (1 - q); s.p = floor + V3(0, 0, 13 * hop); s.turn = sin(q * 2 * .pi) * 0.5 }
            else if u < 5.4 { let k = smooth((u - 2.1) / 0.4); s.p = floor + (held - floor) * k + V3(0, sin(t * 15) * 0.8 * k, sin(t * 15) * 1.2 * k + 10 * sin(k * .pi)); s.turn = k * (0.25 + sin(t * 15) * 0.09) }
            else { let k = smooth((u - 5.4) / 0.5); s.p = held + (floor - held) * k + V3(0, 0, 10 * sin(k * .pi)); s.turn = (1 - k) * 0.25 }
        case .bone:                                             // gnawed between the paws, shaken, tossed up and caught again
            let u: Float = fmod(t, 6.6), low = V3(37, 0, 15), held = V3(39, 0, 41), ground = V3(40, 0, 8)
            s.face = held
            if u < 3.4 {
                s.p = low + V3(0, sin(t * 9) * 0.6, sin(t * 18) * 0.5); s.turn = 1.05 + sin(t * 9) * 0.07
            } else if u < 5 {
                let k: Float = smooth((u - 3.4) / 0.4), wild: Float = Self.between(u, 3.8, 4.8), swing: Float = sin(t * 25 + 0.6) * 0.24
                s.hold = k; s.p = low + (held - low) * k; s.p.y += sin(t * 25) * 5.5 * wild
                s.turn = 1.05 * (1 - k) + swing * wild
            } else if u < 6 {
                let q: Float = u - 5
                s.hold = 1 - q; s.p = held + (ground - held) * q; s.p.z += 230 * q * (1 - q)
                s.turn = 2 * .pi * q
            } else {
                let k: Float = smooth((u - 6) / 0.5)
                s.p = ground + (low - ground) * k; s.turn = 1.05 * k
            }
        case .ball:                                             // four times up from the nose, down to the floor, and back up with a paw
            let u: Float = fmod(t, 6.6), nose = V3(30, 0, 80), ground = V3(44, 0, 10)
            s.face = nose; s.turn = t * 2.2
            if u < 3.2 {
                let q: Float = frac(u / 0.8), aside: Float = sin(u * .pi / 1.6) * 2.5, high: Float = 144 * q * (1 - q)
                s.hold = 1; s.p = nose + V3(0, aside, high)
            } else if u < 5.7 {
                let v: Float = u - 3.2
                var z: Float = 0
                if v < 0.7 { z = 70 + 57.5 * v - 225 * v * v } else if v < 1.38 { z = 225 * (v - 0.7) * (1.38 - v) } else if v < 1.78 { z = 225 * (v - 1.38) * (1.78 - v) }
                s.hold = 1 - clamp01(v / 0.7); s.p = nose + (ground - nose) * min(1, v / 1.78); s.p.z = 10 + max(0, z)
            } else {
                let v: Float = u - 5.7, k: Float = v / 0.9
                s.hold = clamp01(k); s.p = ground + (nose - ground) * k; s.p.z = 10 + 280.3 * v - 225 * v * v
            }
        case .bamboo:                                           // eaten from the top, held in both paws
            let m = Self.munch(t), chew: Float = sin(t * 17) * m.bite, high: Float = 0.5 * chew - 13 * m.down
            s.hold = 1; s.face = V3(24, 0, 52); s.p = V3(24, 0, 52 + high); s.turn = 0.4 - 0.16 * m.down + chew * 0.02
        case .juice: s.p = V3(25, 0, 26 - 5 * Self.drink(t).down)
        case .bored: s.p = V3(38, 0, 44)                        // there is nothing here but a sigh
        default:
            let (a, q, high) = Self.bat(t); let e = 1 - (1 - q) * (1 - q)
            s.p = V3(42, a * 12 * (1 - 2 * e), 8.5 + (high ? 34 : 4) * 4 * q * (1 - q)); s.turn = -s.p.y / 8.5
        }
        return s
    }
    /// One tap of the ball: from which side, how far along, and whether it flies up this time.
    static func bat(_ t: Float) -> (side: Float, along: Float, high: Bool) { let c = t / 0.75, n = Int(c); return (n % 2 == 0 ? 1 : -1, frac(c), n % 5 == 4) }
    /// Three sips through the straw, a sigh of delight, and the glass is full again. `down`: the glass is lowered, and the straw out of the mouth.
    static func drink(_ t: Float) -> (sip: Float, level: Float, down: Float) {
        let u: Float = fmod(t, 8)
        var sip: Float = 0, level: Float = 1
        for n in 0..<3 {
            let q: Float = clamp01((u - 0.5 - 1.3 * Float(n)) / 1.05)
            sip += sin(q * .pi); level -= 0.29 * smooth(q)
        }
        level += 0.87 * smooth((u - 5.9) / 1.1)
        let lower: Float = smooth((u - 4.5) / 0.5), lift: Float = smooth((u - 7.2) / 0.6)
        return (sip, level, lower * (1 - lift))
    }
    /// Three big bites of bamboo, a moment to chew with delight, and there is a new stalk. `left`: how much of it there is, `down`: it is out of the mouth.
    static func munch(_ t: Float) -> (bite: Float, left: Float, down: Float) {
        let u: Float = fmod(t, 7.4); var bite: Float = 0, left: Float = 1
        for n in 0..<3 { let q: Float = clamp01((u - 0.5 - 1.35 * Float(n)) / 1.1); bite += sin(q * .pi); left -= 0.27 * smooth(q) }
        left += 0.81 * smooth((u - 5.5) / 0.9)
        let away: Float = smooth((u - 4.7) / 0.5), back: Float = smooth((u - 6.6) / 0.6)
        return (bite, left, away * (1 - back))
    }
    /// How far the sigh of a bored one has come, 0 to 1.
    static func sigh(_ t: Float) -> Float { clamp01((fmod(t, 9) - 5.6) / 2.2) }

    // ---- treats. One is given from the menu, whenever somebody likes to.
    /// What each animal likes best. Everybody without a favourite gets a fish.
    static func treat(_ s: Style) -> Plaything { s.animal == .dog ? .bone : s.animal == .bear ? .bamboo : .fish }
    /// It falls from above, bounces twice, is picked up, and is gone after three bites. Then there is a moment of delight.
    static let meal: Float = 5.6, bites: [Float] = [1.95, 2.8, 3.65]
    private static let snap: Float = 0.3        // from opening the mouth until it closes, and a piece is gone
    static func eat(_ t: Float) -> (bite: Float, left: Float) {
        var bite: Float = 0, left: Float = 1
        for b in bites { bite += sin(clamp01((t - b) / 0.72) * .pi); left -= smooth((t - b - snap + 0.05) / 0.1) / 3 }
        return (bite, max(0, left))
    }
    /// The mouth closed between these two moments, which is what can be heard.
    static func crunch(_ before: Float, _ now: Float) -> Bool { bites.contains { before < $0 + snap && now >= $0 + snap } }
    /// How high it is above the floor before it is picked up.
    private static func drop(_ t: Float) -> Float {
        func hop(_ from: Float, _ secs: Float, _ high: Float) -> Float { let q: Float = clamp01((t - from) / secs); return 4 * high * q * (1 - q) }
        return t < 0.5 ? 150 * (1 - 4 * t * t) : hop(0.5, 0.38, 22) + hop(0.88, 0.2, 6)
    }
    /// 0 = on the floor, 1 = at the mouth.
    private static func raised(_ t: Float) -> Float { smooth((t - 1.25) / 0.45) }

    /// Looks up, follows it down, picks it up with both paws, and sits there eating.
    static func dine(_ p: inout Pose, _ t: Float) {
        let (bite, left) = eat(t), z: Float = drop(t), sway: Float = sin(t * 1.9), chew: Float = sin(t * 17), full: Float = between(t, 4.3, 5.5)
        p.hip = V3(-8, 0, 17); p.hipR = 18.5; p.chestR = 14.5; p.tailBase = V3(-13, 0, -10); p.tailUp = -0.1; p.tailCurl = 0.1; p.tailWave = 0
        if t < 1.02 {
            p.chest = V3(2, 0, 38); p.head = V3(8, 0, 62); p.headPitch = max(-0.3, min(0.55, (z - 45) * 0.007)); p.earBack = -0.12; p.gaze = 0
            p.fl = V3(13, 6, 5); p.fr = V3(13, -6, 5); p.hl = V3(4, 11, 5); p.hr = V3(4, -11, 5); p.tailSide = 0.6 + sin(t * 13) * 0.35; p.tailSideCurl = 0.15
            return
        }
        p.hl = V3(12, 14, 5); p.hr = V3(12, -14, 5); p.tailSide = 0.85 + sway * 0.15; p.tailSideCurl = 0.25
        if t < 1.36 { p.chest = V3(9, 0, 29); p.head = V3(20, 0, 46); p.headPitch = -0.28; p.fl = V3(38, 7, 9); p.fr = V3(38, -7, 9); return }
        let nod: Float = 0.6 * chew * (bite + full), grip: Float = left > 0.02 ? 49 - 13 * left : 33
        p.chest = V3(1, sway * 0.5, 37); p.head = V3(6, sway * 1.4, 61 - 1.8 * bite + nod)
        p.headPitch = -0.06 - 0.12 * bite + 0.2 * full; p.headRoll = sway * (0.05 + 0.1 * full)
        p.fl = V3(24, 6, grip); p.fr = V3(24, -6, grip - 5 * left); p.mouth = 0.45 * bite * bite + full * (0.12 + 0.1 * chew)
    }
    /// Where the laser dot stops on the floor. It waits for the jump at the last one.
    static let stops: [V3] = [V3(46, 17, 1), V3(50, -15, 1), V3(40, 12, 1), V3(52, -18, 1), V3(44, 0, 1)]
    /// 1 between two moments, 0 outside, with soft ends.
    static func between(_ x: Float, _ from: Float, _ to: Float) -> Float { smooth((x - from) / 0.2 + 0.5) * (1 - smooth((x - to) / 0.2 + 0.5)) }

    /// The pose that goes with the toy.
    func pose(_ p: inout Pose, _ t: Float) {
        let y = spot(t).p.y, z = spot(t).p.z
        p.tailBase = V3(-13, 0, -4); p.tailUp = 0.35; p.tailCurl = 0.1; p.tailSide = sin(t * 5) * 0.6; p.tailSideCurl = sin(t * 5 - 0.9) * 0.12
        switch self {
        case .mouse:
            let u = fmod(t, 5.6)
            p.tailBase = V3(-11, 0, 5); p.tailUp = 1
            if u < 2.8 {                                        // low in front, back end wiggling
                let w: Float = u > 1.7 ? 1 : 0.3
                p.hip = V3(-15, sin(t * 17) * 2.6 * w, 33); p.chest = V3(9, 0, 20); p.head = V3(20, y * 0.22, 35); p.headPitch = -0.12; p.headYaw = y * 0.034
                p.fl = V3(25, 6, 5); p.fr = V3(25, -6, 5); p.tailSide = sin(t * 9) * 0.5
            } else if u < 3.1 {                                 // jump
                p.lift = 15 * sin((u - 2.8) / 0.3 * .pi); p.squash = 0.07
                p.hip = V3(-10, 0, 35); p.chest = V3(15, 0, 33); p.head = V3(28, 0, 49); p.headPitch = -0.25; p.fl = V3(36, 6, 20); p.fr = V3(36, -6, 20)
            } else if u < 4.6 {                                 // got it
                let b = sin(t * 12) * 1.3
                p.hip = V3(-13, 0, 36); p.chest = V3(15, 0, 21); p.head = V3(25, 0, 38 + b); p.headPitch = -0.3 + b * 0.04; p.headRoll = sin(t * 6) * 0.12
                p.fl = V3(42, 6, 7); p.fr = V3(42, -6, 7); p.squash = u < 3.25 ? -0.1 : 0; p.tailSide = sin(t * 11) * 0.5
            } else {                                            // let it go
                p.hip = V3(-14, 0, 28); p.chest = V3(6, 0, 29); p.head = V3(17, 0, 51); p.headRoll = 0.2; p.headPitch = -0.1; p.fl = V3(24, 7, 5); p.fr = V3(20, -7, 5)
            }
        case .feather:
            let c = t / 0.7, q = frac(c), jump = Int(c) % 4 == 3, left = y > 0
            p.hip = V3(-9, 0, 18); p.chest = V3(3, 0, 38); p.head = V3(9, y * 0.18, 63); p.hipR = 18; p.chestR = 14
            p.fl = V3(13, 6, 5); p.fr = V3(13, -6, 5); p.hl = V3(3, 11, 5); p.hr = V3(3, -11, 5); p.headYaw = y * 0.03; p.headPitch = 0.1 + (z - 47) * 0.02; p.headRoll = y * 0.01
            if jump, q < 0.6 {
                let k = sin(q / 0.6 * .pi); p.lift = 9 * k; p.hip.z += 8 * k; p.squash = 0.06 * k; p.fl = V3(31, y + 5, z - 8); p.fr = V3(31, y - 5, z - 8)
            } else if q < 0.45 { let to = V3(30, y, z - 6 + 6 * cos(q / 0.45 * .pi)); if left { p.fl = to } else { p.fr = to } }
            else { let up = V3(23, left ? 8 : -8, 27); if left { p.fl = up } else { p.fr = up } }
        case .laser:
            let u: Float = fmod(t, 7), q: Float = frac(u / 0.62), look: Float = Self.between(u, 4.6, 5.3) - Self.between(u, 5.5, 6.2)
            if u < 3.1 || u > 6.5 {                             // low in front, always one swipe too late
                let w: Float = u > 2.3 && u < 3.1 ? 1 : 0.3
                p.tailBase = V3(-11, 0, 5); p.tailUp = 1; p.tailSide = sin(t * 9) * 0.5; p.gaze = max(-1, min(1, y / 14))
                p.hip = V3(-15, sin(t * 17) * 2.6 * w, 31); p.chest = V3(8, 0, 21); p.head = V3(19, y * 0.22, 37); p.headPitch = -0.16; p.headYaw = y * 0.034; p.fl = V3(24, 6, 5); p.fr = V3(24, -6, 5)
                if u < 2.4 && q > 0.5 {
                    let hit = V3(37, y * 0.7, q < 0.72 ? 19 : 7)
                    if y > 0 { p.fl = hit } else { p.fr = hit }
                }
            } else if u < 3.4 {                                 // jump
                p.lift = 14 * sin((u - 3.1) / 0.3 * .pi); p.squash = 0.07
                p.hip = V3(-10, 0, 35); p.chest = V3(15, 0, 33); p.head = V3(28, 0, 49); p.headPitch = -0.25; p.fl = V3(36, 5, 20); p.fr = V3(36, -5, 20)
            } else if u < 4.3 {                                 // got it
                p.hip = V3(-13, 0, 35); p.chest = V3(15, 0, 21); p.head = V3(25, 0, 39); p.headPitch = -0.32; p.fl = V3(41, 5, 7); p.fr = V3(41, -5, 7)
                p.squash = u < 3.55 ? -0.1 : 0; p.tailUp = 0.9; p.tailSide = sin(t * 11) * 0.5
            } else {                                            // where did it go?
                p.hip = V3(-9, 0, 18); p.chest = V3(3, 0, 38); p.head = V3(9, look * 3, 62); p.hipR = 18; p.chestR = 14; p.gaze = look; p.headYaw = look * 0.38; p.headRoll = look * 0.16; p.headPitch = 0.06
                p.fl = V3(13, 6, 5); p.fr = V3(13, -6, 5); p.hl = V3(3, 11, 5); p.hr = V3(3, -11, 5)
            }
        case .fish:
            let u = fmod(t, 6.4)
            if u < 2.1 {
                let q = frac(u / 0.7), left = Int(u / 0.7) % 2 == 0
                crouch(&p); p.head.z += (z - 6) * 0.35; p.headPitch = -0.3 + (z - 6) * 0.025
                let paw = q < 0.25 ? V3(38, left ? 3 : -3, 9) : V3(28, left ? 7 : -7, 5 + 14 * smooth((q - 0.6) / 0.3)); if left { p.fl = paw } else { p.fr = paw }
            } else if u < 5.4 {                                 // on its back, hugging and kicking
                let k = sin(t * 15) * 6
                p.rollX = .pi * 0.92; p.lift = 2; p.hip = V3(-16, 0, 33); p.chest = V3(12, 0, 34); p.head = V3(31, 0, 33); p.headPitch = -0.6; p.headYaw = 0.3
                p.fl = V3(13, 9, -4); p.fr = V3(13, -9, -4); p.hl = V3(-15 + k, 7, -2); p.hr = V3(-15 - k, -7, -2); p.tailUp = 0; p.tailCurl = 0.03; p.tailBase = V3(-13, 0, 0)
            } else { crouch(&p) }
        case .bone:
            let u: Float = fmod(t, 6.6), wild: Float = Self.between(u, 3.8, 4.8)
            if u < 3.4 || u > 6.1 {                             // lying down with it
                let gnaw: Float = sin(t * 18), tilt: Float = sin(t * 1.9)
                p.hip = V3(-12, 0, 17); p.chest = V3(6, 0, 20); p.head = V3(19, tilt * 1.5, 38 + gnaw * 0.9); p.hipR = 17; p.chestR = 14; p.headPitch = -0.16 + sin(t * 9) * 0.05; p.headRoll = tilt * 0.22
                p.fl = V3(33, 7, 8); p.fr = V3(33, -7, 8); p.hl = V3(-4, 12, 5); p.hr = V3(-4, -12, 5); p.mouth = u < 3.4 ? 0.22 + 0.2 * gnaw : 0; p.tailSide = sin(t * 7) * 0.6
            } else {
                p.hip = V3(-13, 0, 31); p.chest = V3(11, 0, 32); p.head = V3(21, y * 0.4, 51); p.headYaw = sin(t * 25) * 0.3 * wild; p.headRoll = sin(t * 25 + 0.6) * 0.1 * wild; p.headPitch = u < 5 ? 0 : (z - 45) * 0.012
                p.fl = V3(17, 7, 5); p.fr = V3(17, -7, 5); p.hl = V3(-16, 8, 5); p.hr = V3(-16, -8, 5); p.earBack = 0.4 * wild; p.tailUp = 0.9; p.tailSide = sin(t * 12) * 0.5
                if u > 4.85 && u < 5.1 { p.head.z += 5; p.headPitch = 0.45 }
            }
        case .ball:
            let u: Float = fmod(t, 6.6), q: Float = frac(u / 0.8)
            if u < 3.35 || u > 6 {                              // sits and looks up, and pushes when it lands
                let landed: Float = max(0, 1 - q / 0.16), ready: Float = clamp01((q - 0.8) / 0.2), push: Float = u < 3.3 ? landed - 0.6 * ready : 0
                p.hip = V3(-9, 0, 18); p.chest = V3(3, 0, 38 + push * 2); p.head = V3(9, y * 0.5, 62 + push * 5); p.hipR = 18; p.chestR = 14; p.headPitch = 0.4 + (z - 80) * 0.005; p.headRoll = -y * 0.03; p.squash = push * 0.05
                p.fl = V3(13, 6, 5); p.fr = V3(13, -6, 5); p.hl = V3(3, 11, 5); p.hr = V3(3, -11, 5); p.tailSide = sin(t * 7.85) * 0.6
            } else {
                let wiggle: Float = Self.between(u, 4.9, 5.6), high: Float = z - 10
                crouch(&p); p.headPitch = -0.25 + high * 0.012; p.head.z += high * 0.12 - 8 * wiggle; p.chest.z -= 6 * wiggle
                p.hip.y += sin(t * 19) * 2.6 * wiggle; p.hip.z += 9 * wiggle; p.tailUp = 0.35 + 0.6 * wiggle
                if u > 5.6 { p.fr = V3(41, -2, 6 + min(26, (u - 5.6) * 90)) }
            }
        case .bamboo:
            let m = Self.munch(t), sway: Float = sin(t * 1.9), chew: Float = sin(t * 17), full: Float = Self.between(fmod(t, 7.4), 4.7, 6.2), bite: Float = m.bite, down: Float = m.down
            let nod: Float = 0.5 * chew * (bite + full), high: Float = 61 + 1.5 * down - 1.4 * bite + nod, grip: Float = z + chew * 0.4 * bite
            p.hip = V3(-8, 0, 17); p.chest = V3(1, sway * 0.5, 37); p.head = V3(6, sway * 1.2, high); p.hipR = 18.5; p.chestR = 14.5; p.headPitch = -0.06 - 0.1 * bite + 0.24 * down; p.headRoll = sway * (0.05 + 0.07 * down)
            p.fl = V3(24, 6, grip - 14); p.fr = V3(24, -6, grip - 20); p.hl = V3(12, 14, 5); p.hr = V3(12, -14, 5); p.mouth = 0.3 * bite * (0.6 + 0.4 * chew) + full * (0.14 + 0.12 * chew)
            p.tailBase = V3(-13, 0, -10); p.tailUp = -0.1; p.tailSide = 0.85 + sway * 0.12; p.tailSideCurl = 0.25
        case .juice:
            let (sip, _, down) = Self.drink(t), up: Float = 1 - down, sway: Float = sin(t * 2.2), high: Float = 62 + 2 * down - 0.8 * sip
            p.shades = 1; p.hip = V3(-8, 0, 17); p.chest = V3(1, sway * 0.6, 38); p.head = V3(6, sway * 1.4, high); p.hipR = 18.5; p.chestR = 14.5 + 0.5 * sip
            p.headPitch = 0.02 + 0.3 * down; p.headRoll = sway * (0.05 + 0.09 * down); p.straw = 1; p.mouth = 0.5 * Self.between(fmod(t, 8), 5, 6.3) + (0.16 + 0.1 * sip) * up; p.slurp = (0.1 + 0.3 * sip) * up
            p.fl = V3(22, 9.5, z - 2 + sway * 0.5); p.fr = V3(22, -9.5, z - 2 - sway * 0.5); p.hl = V3(11, 13, 5); p.hr = V3(11, -13, 5)
            p.tailBase = V3(-13, 0, -10); p.tailUp = -0.1; p.tailSide = 0.85 + sway * 0.12; p.tailSideCurl = 0.25
        case .bored:
            let u: Float = fmod(t, 9), look: Float = Self.between(u, 0.6, 2.6) - Self.between(u, 3.1, 5.3)
            let breath: Float = Self.between(u, 5.5, 6.1), slump: Float = Self.between(u, 6.2, 8.2), tap: Float = Self.between(u, 3.3, 4.9) * abs(sin(t * 9))
            let heavy: Float = 0.5 + 0.08 * abs(look), trunk: Float = 37 + 2.5 * breath - 3 * slump, high: Float = 61 + 3 * breath - 6 * slump
            p.ribbon = 1; p.gaze = look; p.lid = heavy - 0.12 * breath + 0.22 * slump
            p.hip = V3(-8, 0, 17); p.chest = V3(4, 0, trunk); p.head = V3(9 + 2 * slump, look * 2, high); p.hipR = 18.5; p.chestR = 14.5 + 1.6 * breath - 0.6 * slump
            p.headYaw = look * 0.2; p.headRoll = 0.16 * slump - look * 0.1; p.headPitch = 0.1 + 0.14 * breath - 0.28 * slump; p.earBack = 0.25 + 0.2 * slump
            p.fl = V3(12, 5, 5); p.fr = V3(13, -6, 5 + 5 * tap); p.hl = V3(5, 11, 5); p.hr = V3(5, -11, 5)
            p.tailBase = V3(-13, 0, -10); p.tailUp = -0.1; p.tailSide = 0.85 + sin(t * 1.4) * 0.25; p.tailSideCurl = 0.25
        default:
            let (a, q, high) = Self.bat(t)
            crouch(&p); p.head.y = y * 0.3; p.headYaw = y * 0.035; p.headRoll = -y * 0.008
            if high { p.head.z += (z - 8) * 0.3; p.headPitch += (z - 8) * 0.022 }
            let hit = V3(36, a * (12 - 10 * min(1, q / 0.25)), 11), wait = V3(30, -a * 13, 7 + 11 * smooth((q - 0.45) / 0.3))
            if q < 0.35 { if a > 0 { p.fl = hit } else { p.fr = hit } }
            if q > 0.45 { if a > 0 { p.fr = wait } else { p.fl = wait } }
        }
    }
    private func crouch(_ p: inout Pose) {
        p.hip = V3(-11, 0, 18); p.chest = V3(6, 0, 30); p.head = V3(17, 0, 50); p.hipR = 18; p.chestR = 14; p.headPitch = -0.22
        p.fl = V3(19, 7, 5); p.fr = V3(19, -7, 5); p.hl = V3(-1, 11, 5); p.hr = V3(-1, -11, 5)
    }
    func happy(_ t: Float) -> Bool {
        switch self {
        case .mouse: let u = fmod(t, 5.6); return u > 3.2 && u < 4.6
        case .laser: let u = fmod(t, 7); return u > 3.5 && u < 4.2
        case .fish: let u = fmod(t, 6.4); return u > 2.6 && u < 5.3
        case .bone: let u = fmod(t, 6.6); return u > 0.6 && u < 3.2
        case .bamboo: let u = fmod(t, 7.4); return u > 4.8 && u < 6.2
        case .juice: let u = fmod(t, 8); return u > 5 && u < 6.3
        default: return false
        }
    }

    // ---- drawings
    /// The treat: on its way down, on the floor, and then at the mouth, where it gets shorter with every bite.
    private static func serve(_ c: CGContext, _ a: Animator, _ f: RigFrame, _ what: Plaything) {
        let t: Float = a.toyTime, h: Float = a.heading, k = CGFloat(a.toyShow), up = CGFloat(raised(t)), high = CGFloat(drop(t)), side: CGFloat = cos(h) <= 0 ? -1 : 1
        let now = eat(t), bite = CGFloat(now.bite), left = CGFloat(now.left)
        guard k >= 0.02 else { return }
        let x: CGFloat = 120 + 40 * CGFloat(cos(h)), ground: CGFloat = 58 + 40 * CGFloat(sin(h)) * 0.42, to = CGPoint(x: CGFloat(f.mouth.x), y: CGFloat(f.mouth.y))
        let p = CGPoint(x: x + (to.x - x) * up, y: ground + (high + 6) * 0.9075 * (1 - up) + (to.y - ground) * up), wag = CGFloat(sin(t * 17))
        if left > 0.02 {
            let far: CGFloat = max(0.35, 1 - high / 160), w: CGFloat = 27 * far
            c.saveGState(); c.setFillColor(NSColor(white: 0, alpha: 0.15 * k * far * (1 - up)).cgColor); c.fillEllipse(in: CGRect(x: x - w / 2 + 2, y: ground - 4, width: w, height: 6.5 * far)); c.restoreGState()
            // Lying on the floor it is on its side. At the mouth it stands up, and its upper end is where the teeth are.
            let fall: CGFloat = t < 0.5 ? CGFloat(0.5 - t) * 9 : 0, turn: CGFloat = (.pi / 2 * (1 - up) - 0.12 * up + fall + wag * 0.03 * bite) * side, gone: CGFloat = 30 * (1 - left)
            c.saveGState(); c.translateBy(x: p.x, y: p.y); c.scaleBy(x: k * 1.12, y: k * 1.12); c.rotate(by: turn); c.translateBy(x: 0, y: up * (gone - 11))
            if gone > 0 {
                c.clip(to: CGRect(x: -30, y: -40, width: 60, height: 54 - gone))
                let rest = CGMutablePath(); rest.addRect(CGRect(x: -30, y: -40, width: 60, height: 80))
                for at in [-7.2, -2.4, 2.4, 7.2] as [CGFloat] { rest.addEllipse(in: CGRect(x: at - 2.7, y: 11.7 - gone, width: 5.4, height: 5.4)) }      // the marks of the teeth
                c.addPath(rest); c.clip(using: .evenOdd)
            }
            upright(what, c, CGFloat(t)); c.restoreGState()
        }
        guard bite >= 0.05 else { return }
        let crumbs = what == .bone ? ["F8E9CB", "D3B183"] : what == .bamboo ? ["8CC152", "4F9A3A"] : ["BFE3F4", "F08A4B"]
        for i in 0..<6 {
            let n = CGFloat(i), q = CGFloat(frac(t * 1.7 + Float(i) * 0.21)), r: CGFloat = 1.3, cx: CGFloat = to.x + (n - 2.5) * (2 + 5 * q), cy: CGFloat = to.y - 1 - 20 * q * q
            c.setFillColor(NSColor(hex: crumbs[i % 2]).withAlphaComponent(k * min(1, bite) * (1 - q * q)).cgColor); c.fillEllipse(in: CGRect(x: cx - r, y: cy - r, width: 2 * r, height: 2 * r))
        }
    }
    /// A treat around (0, 0) that stands on its end, 30 units high.
    private static func upright(_ what: Plaything, _ c: CGContext, _ t: CGFloat) { c.saveGState(); c.rotate(by: (what == .bamboo ? 36 : 90) * .pi / 180); what.paint(c, what == .fish ? t * 0.4 : 0, nil, real: true); c.restoreGState() }
    /// The treat of a character, for the menu.
    static func treatPicture(_ s: Style, _ side: CGFloat) -> NSImage {
        if s.isHuman, let i = Still.thing(.none, s, px: 2 * side) { return NSImage(cgImage: i, size: NSSize(width: side, height: side)) }
        return NSImage(size: NSSize(width: side, height: side), flipped: false) { r in
            guard let c = NSGraphicsContext.current?.cgContext else { return false }
            c.saveGState(); c.scaleBy(x: r.width / 36, y: r.width / 36); c.translateBy(x: 18, y: 18); c.rotate(by: -38 * .pi / 180)
            if treat(s) == .fish { c.translateBy(x: 0, y: 3) }      // a fish is longer behind than in front
            upright(treat(s), c, 0); c.restoreGState(); return true
        }
    }

    static func draw(_ c: CGContext, _ a: Animator, _ f: RigFrame, _ who: Style) {
        if f.person { if a.toy == .bored && !a.fed { puff(c, f, CGFloat(sigh(a.toyTime)), CGFloat(a.toyShow)) }; return }        // what people hold is part of their picture
        if a.fed { serve(c, a, f, treat(who)); return }
        let s = a.toy.spot(a.toyTime), h = a.heading, k = CGFloat(a.toyShow)
        func on(_ v: V3) -> CGPoint { CGPoint(x: 120 + CGFloat(v.x * cos(h) - v.y * sin(h)), y: 58 + CGFloat((v.x * sin(h) + v.y * cos(h)) * 0.42 + v.z * 0.9075)) }
        // The nose and the mouth are somewhere else on every animal.
        let mouth = CGPoint(x: CGFloat(f.mouth.x), y: CGFloat(f.mouth.y)), nose = CGPoint(x: CGFloat(f.nose.x), y: CGFloat(f.nose.y) + (a.toy == .ball ? 11 : 0))
        let face = on(s.face), goal = a.toy == .ball || a.toy == .laser ? nose : mouth, hold = CGFloat(s.hold), shift: CGFloat = hold * (goal.x - face.x)
        var p = on(s.p), low = on(V3(s.p.x, s.p.y, 0))
        p.x += shift; p.y += hold * (goal.y - face.y); low.x += shift
        var turn: CGFloat = CGFloat(s.turn) * (cos(h) <= 0 ? -1 : 1)
        if a.toy == .juice { p = CGPoint(x: CGFloat(f.cup.x), y: CGFloat(f.cup.y)); turn = CGFloat(f.lean) }
        let far = max(0.4, 1 - CGFloat(s.p.z) / 90), wide = a.toy == .fish || a.toy == .bone
        if a.toy != .juice && a.toy != .bored && a.toy != .laser && a.toy != .bamboo { c.saveGState(); c.setFillColor(NSColor(white: 0, alpha: 0.15 * k * far).cgColor); let w: CGFloat = wide ? 26 : 19; c.fillEllipse(in: CGRect(x: low.x - w / 2 * far + 2, y: low.y - 4, width: w * far, height: 6.5 * far)); c.restoreGState() }
        if a.toy == .feather {                                  // the string goes up and fades
            let top = CGPoint(x: 120 + (p.x - 120) * 0.45, y: CGFloat(canvasH) - 4)
            for i in 0..<14 { let f = CGFloat(i) / 14, g = CGFloat(i + 1) / 14; c.setStrokeColor(NSColor(hex: "8A6A5A").withAlphaComponent((1 - f) * 0.9 * k).cgColor); c.setLineWidth(1.3)
                func at(_ q: CGFloat) -> CGPoint { CGPoint(x: p.x + (top.x - p.x) * q * q, y: p.y + (top.y - p.y) * q) }; c.move(to: at(f)); c.addLine(to: at(g)); c.strokePath() }
        }
        if a.toy == .bored { puff(c, f, CGFloat(sigh(a.toyTime)), k); return }
        c.saveGState(); c.translateBy(x: p.x, y: p.y); c.scaleBy(x: k * (s.back ? -1 : 1), y: k); c.rotate(by: turn)
        a.toy.paint(c, CGFloat(a.toyTime), f); c.restoreGState()
    }
    /// A little cloud that drifts away from the mouth.
    private static func puff(_ c: CGContext, _ f: RigFrame, _ q: CGFloat, _ show: CGFloat) {
        func soft(_ x: CGFloat) -> CGFloat { CGFloat(smooth(Float(x))) }
        let k: CGFloat = show * soft(q * 5) * (1 - soft((q - 0.45) * 2)), big: CGFloat = 0.6 + 0.7 * q
        guard k > 0.02 else { return }
        let side: CGFloat = f.mouth.x < f.head.x ? -1 : 1, x: CGFloat = CGFloat(f.mouth.x) + side * (4 + 15 * q), y: CGFloat = CGFloat(f.mouth.y) - 3 - 4 * q
        let parts: [(CGFloat, CGFloat, CGFloat)] = [(0, 0, 4.4), (4.6, 1.4, 3.4), (3.2, -2.4, 2.8), (-4.2, -0.8, 2.8)]
        let coats: [(CGFloat, String)] = [(0.9, "B9C6D1"), (0, "FAFAF7")]
        c.saveGState()
        for (edge, colour) in coats {
            for (px, py, pr) in parts { let r: CGFloat = pr * big + edge; c.addEllipse(in: CGRect(x: x + px * big - r, y: y + py * big - r, width: 2 * r, height: 2 * r)) }
            c.setFillColor(NSColor(hex: colour).withAlphaComponent(k).cgColor); c.fillPath()
        }
        c.restoreGState()
    }
    /// One toy around (0, 0), about 26 units wide. `f` is the animal that plays with it. `real`: something to eat, so the fish isn't a plush one.
    func paint(_ c: CGContext, _ t: CGFloat, _ f: RigFrame? = nil, real: Bool = false) {
        c.setLineCap(.round); c.setLineJoin(.round)
        func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }
        func path(_ f: (CGMutablePath) -> Void) -> CGPath { let p = CGMutablePath(); f(p); return p }
        func oval(_ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat) -> CGPath { CGPath(ellipseIn: CGRect(x: x - rx, y: y - ry, width: 2 * rx, height: 2 * ry), transform: nil) }
        func edge(_ l: [CGPath]) { c.setStrokeColor(NSColor(hex: "FAFAF7").cgColor); c.setLineWidth(3.6); for p in l { c.addPath(p); c.strokePath() } }
        func arc(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ from: CGFloat, _ sweep: CGFloat, pie: Bool = false) -> CGPath {      // in degrees
            path { if pie { $0.move(to: pt(x, y)) }; $0.addRelativeArc(center: pt(x, y), radius: r, startAngle: from * .pi / 180, delta: sweep * .pi / 180); $0.closeSubpath() }
        }
        func bend(_ a: CGPoint, _ b: CGPoint, _ d: CGPoint) -> CGPath { path { $0.move(to: a); $0.addQuadCurve(to: d, control: b) } }
        func fill(_ p: CGPath, _ k: String) { c.addPath(p); c.setFillColor(NSColor(hex: k).cgColor); c.fillPath(); c.addPath(p); c.setStrokeColor(NSColor(white: 0, alpha: 0.22).cgColor); c.setLineWidth(0.7); c.strokePath() }
        func line(_ p: CGPath, _ k: String, _ w: CGFloat, _ al: CGFloat = 1) { c.addPath(p); c.setStrokeColor(NSColor(hex: k).withAlphaComponent(al).cgColor); c.setLineWidth(w); c.strokePath() }
        switch self {
        case .mouse:
            let wag = sin(t * 14) * 3
            let tail = path { $0.move(to: pt(-10, -2)); $0.addCurve(to: pt(-23, 1 + wag), control1: pt(-15, -5), control2: pt(-18, 5 - wag)) }
            let body = path { $0.move(to: pt(13, -2)); $0.addCurve(to: pt(-11, -4), control1: pt(8, 11), control2: pt(-11, 12)); $0.addCurve(to: pt(13, -2), control1: pt(-9, -6), control2: pt(10, -6)); $0.closeSubpath() }
            let key = path { p in let w = 1.2 + abs(cos(t * 9)) * 3.4; p.move(to: pt(-3, 6)); p.addLine(to: pt(-3, 10)); p.addEllipse(in: CGRect(x: -3 - w, y: 10, width: w, height: 4.4)); p.addEllipse(in: CGRect(x: -3, y: 10, width: w, height: 4.4)) }
            edge([tail, body, oval(3.5, 6, 3.6, 3.8), key]); line(tail, "E58B98", 1.8); line(key, "D9A02B", 1.7); fill(body, "9AA6B5"); fill(oval(3.5, 6, 3.6, 3.8), "B9C3CF"); fill(oval(3.7, 5.8, 2, 2.2), "F0A9B4")
            c.setFillColor(NSColor(hex: "1D1D1F").cgColor); c.addPath(oval(8, 1.6, 1.2, 1.4)); c.fillPath(); fill(oval(13, -1.6, 1.4, 1.3), "E58B98")
        case .feather:
            func plume(_ g: CGFloat, _ l: CGFloat) -> CGPath { var m = CGAffineTransform(rotationAngle: g); return path { $0.move(to: pt(0, 0)); $0.addCurve(to: pt(0, -l), control1: pt(-6.5, -l * 0.35), control2: pt(-4, -l * 0.9)); $0.addCurve(to: pt(0, 0), control1: pt(4, -l * 0.9), control2: pt(6.5, -l * 0.35)); $0.closeSubpath() }.copy(using: &m)! }
            let spread = sin(t * 11) * 0.06, l = [plume(-0.62 - spread, 15), plume(0.62 + spread, 15), plume(0, 19)]
            edge(l + [oval(0, 0, 2.8, 2.8)]); for (p, k) in zip(l, ["37A6A0", "F0A33A", "E0567A"]) { fill(p, k) }
            for g in [-0.62 - spread, 0.62 + spread, 0] { line(path { $0.move(to: pt(0, 0)); $0.addLine(to: pt(sin(g) * 11, -cos(g) * 11)) }, "FFFFFF", 0.9, 0.7) }
            fill(oval(0, 0, 2.8, 2.8), "7A4B2E")
        case .laser:                                            // only light. The tile also shows where it comes from
            let x: CGFloat = f == nil ? 9 : 0, big: CGFloat = 1 + 0.08 * sin(t * 21)
            func bar(_ a: CGFloat, _ b: CGFloat) -> CGPath { path { $0.move(to: pt(a, -a)); $0.addLine(to: pt(b, -b)) } }
            func glow(_ k: String, _ r: CGFloat, _ al: CGFloat) { c.setFillColor(NSColor(hex: k).withAlphaComponent(al).cgColor); c.fillEllipse(in: CGRect(x: x - r, y: -x - r * 0.8, width: 2 * r, height: 1.6 * r)) }
            if f == nil {
                line(bar(-3, x), "FF3B30", 1.5, 0.6); line(bar(-14, -5), "FAFAF7", 10.4); line(bar(-7, -3.8), "FAFAF7", 7.6)
                line(bar(-7, -3.8), "C3CCD6", 4.4); line(bar(-14, -7), "3F4A5A", 7); fill(oval(-10.5, 10.5, 1.8, 1.8), "E5483C")
            }
            glow("FF3B30", 8 * big, 0.2); glow("FF3B30", 5.6 * big, 0.35); glow("FF2A20", 3.6, 1); glow("FFE4DE", 1.6, 1)
        case .fish:
            let w = sin(t * 13) * 2, fin = path { $0.move(to: pt(-8, 0)); $0.addLine(to: pt(-16.5, 6.5 + w)); $0.addQuadCurve(to: pt(-16.5, -6.5 + w), control: pt(-12.5, w)); $0.closeSubpath() }
            let body = path { $0.move(to: pt(14, 0)); $0.addCurve(to: pt(-10, 0), control1: pt(8, 10.5), control2: pt(-4, 9)); $0.addCurve(to: pt(14, 0), control1: pt(-4, -9), control2: pt(8, -10.5)); $0.closeSubpath() }
            edge([fin, body]); fill(fin, "F08A4B"); fill(body, "4FA9D8")
            if real {
                fill(oval(8.2, 1.6, 2.1, 2.1), "FFFFFF"); fill(oval(8.7, 1.6, 1.1, 1.1), "1D1D1F"); line(bend(pt(4.6, 5), pt(2.4, 0.4), pt(4.4, -4.4)), "2F7FAE", 1.2)
                for (x, y) in [(-0.6, 2.4), (-0.6, -2.2), (-4.4, 0.1)] as [(CGFloat, CGFloat)] { line(bend(pt(x + 1.2, y + 1.7), pt(x - 1.2, y), pt(x + 1.2, y - 1.7)), "FFFFFF", 1, 0.7) }
                break
            }
            for x in [-4.5, -0.5, 3.5] as [CGFloat] { line(path { $0.move(to: pt(x, 4.6)); $0.addQuadCurve(to: pt(x, -4.6), control: pt(x + 2.6, 0)) }, "FFFFFF", 1.2, 0.75) }
            line(path { $0.move(to: pt(7.6, 3)); $0.addLine(to: pt(10, 0.6)); $0.move(to: pt(10, 3)); $0.addLine(to: pt(7.6, 0.6)) }, "1D1D1F", 1.1)
        case .bone:
            let ends: [(CGFloat, CGFloat, CGFloat)] = [(10.4, 3.1, 189), (10.4, -3.1, 57), (-10.4, -3.1, 9), (-10.4, 3.1, -123)]
            let o = path { p in
                for (x, y, from) in ends { p.addRelativeArc(center: pt(x, y), radius: 3.9, startAngle: from * .pi / 180, delta: -246 * .pi / 180) }
                p.closeSubpath()
            }
            edge([o]); fill(o, "F8E9CB"); line(o, "A9845A", 0.9); line(bend(pt(-6, 0.9), pt(0, 1.8), pt(5, 1)), "FFFFFF", 1.4, 0.8)
            line(bend(pt(9.6, -3), pt(11.6, -4.2), pt(12.2, -2.2)), "D3B183", 1); line(bend(pt(-12, 3.4), pt(-10.4, 4.6), pt(-9.4, 3)), "D3B183", 1)
        case .bamboo:                                           // hangs down from the mouth, which is at (0, 0). It gets shorter from the top
            c.saveGState(); var left: CGFloat = 0.8, bite: CGFloat = 0
            if f == nil { c.rotate(by: -36 * .pi / 180); c.translateBy(x: 0, y: 14.5) } else { let m = Self.munch(Float(t)); left = CGFloat(m.left); bite = CGFloat(m.bite) }
            let foot: CGFloat = -9 - 26 * left
            let stalk = path { $0.addRect(CGRect(x: -2.7, y: foot, width: 5.4, height: -0.5 - foot)) }
            let places: [(CGFloat, CGFloat, CGFloat)] = [(foot + 5, 1.15, 13), (foot + 5, -0.75, 10), (foot + 14, -1.25, 12)]
            var leaves: [CGPath] = []
            for (y, lean, n) in places where y < -4 {
                var m = CGAffineTransform(translationX: 0, y: y).rotated(by: lean).translatedBy(x: 0, y: 2)
                let leaf = path { $0.move(to: pt(0, 0)); $0.addCurve(to: pt(0, n), control1: pt(-3.4, n * 0.3), control2: pt(-2.6, n * 0.75)); $0.addCurve(to: pt(0, 0), control1: pt(2.6, n * 0.75), control2: pt(3.4, n * 0.3)); $0.closeSubpath() }
                if let l = leaf.copy(using: &m) { leaves.append(l) }
            }
            edge(leaves + [stalk]); for l in leaves { fill(l, "4F9A3A") }; fill(stalk, "8CC152")
            line(path { $0.move(to: pt(-1.1, -1.6)); $0.addLine(to: pt(-1.1, foot + 1.2)) }, "C6E590", 1.2)
            for y in stride(from: foot + 5, to: -2, by: 9) { line(path { $0.move(to: pt(-2.9, y)); $0.addLine(to: pt(2.9, y)) }, "4E8230", 1.3) }
            if bite > 0.05 {
                for i in 0..<4 {                                // crumbs
                    let n = CGFloat(i), go: CGFloat = t * 1.5 + n * 0.27, q: CGFloat = go - floor(go), x: CGFloat = (n - 1.5) * (2.5 + 5 * q), y: CGFloat = 1 - 16 * q * q
                    c.setFillColor(NSColor(hex: i % 2 == 0 ? "8CC152" : "4F9A3A").withAlphaComponent(bite * (1 - q)).cgColor); c.addPath(oval(x, y, 1.1, 1.1)); c.fillPath()
                }
            }
            c.restoreGState()
        case .ball:
            let o = oval(0, 0, 10, 10)
            edge([o]); fill(o, "FBFAF6"); c.saveGState(); c.addPath(o); c.clip()
            for (n, k) in ["E5483C", "F6C544", "3E8EDE"].enumerated() { fill(arc(-2, 5, 22, 120 * CGFloat(n) + 14, 62, pie: true), k) }
            fill(oval(-2, 5, 2.3, 1.9), "FBFAF6"); line(bend(pt(4, 8), pt(8.4, 5), pt(8.6, 0)), "FFFFFF", 1.3, 0.55); c.restoreGState()
            line(o, "000000", 0.8, 0.25)
        case .juice:
            var level: CGFloat = 0.8, tip = pt(6.5, 21), foot = pt(-2.5, -7), whole = true
            if let f = f {
                level = CGFloat(Self.drink(Float(t)).level); tip = pt(CGFloat(f.tip.x), CGFloat(f.tip.y)); foot = pt(CGFloat(f.foot.x), CGFloat(f.foot.y))
                // The straw goes on as a part of the animal, so that its end can be in the mouth. Only a picture has no parts.
                whole = f.u.p3.z == Float(Animal.allCases.firstIndex(of: .picture)!)
                if !whole { tip = pt(foot.x + (tip.x - foot.x) * 23.5 / (tip.y + 7), 16.5) }
            }
            let glass = path { $0.move(to: pt(-8.4, 12)); $0.addLine(to: pt(-6.4, -10.5)); $0.addCurve(to: pt(6.4, -10.5), control1: pt(-6.2, -13), control2: pt(6.2, -13)); $0.addLine(to: pt(8.4, 12)); $0.closeSubpath() }
            let top: CGFloat = -9.5 + 17 * level, half: CGFloat = 5.3 + 1.9 * (top + 9.5) / 21
            let juice = path { $0.move(to: pt(-half, top)); $0.addLine(to: pt(-5.3, -9)); $0.addCurve(to: pt(5.3, -9), control1: pt(-5, -10.6), control2: pt(5, -10.6)); $0.addLine(to: pt(half, top)); $0.closeSubpath() }
            let straw = path { $0.move(to: foot); $0.addLine(to: tip) }, rim = oval(0, 12, 8.4, 1.9)
            edge([glass, rim]); if whole { line(straw, "FAFAF7", 6) }
            fill(glass, "D9EEF5"); fill(rim, "EEF8FB"); c.setLineCap(.butt); line(straw, "3A2A22", 4.4); line(straw, "FFFFFF", 2.4); c.setLineCap(.round)
            fill(juice, "FFA928"); fill(oval(0, top, half, 1.5), "FFC861"); line(bend(pt(-5.6, 8), pt(-5, -1), pt(-4.6, -7.5)), "FFFFFF", 1.5, 0.75); line(glass, "3A2A22", 1.1, 0.8)
        case .bored:                                            // only for the tile: the bow, and two eyes that have seen it all
            let bow = path { p in
                for x in [CGFloat(1), -1] {
                    p.move(to: pt(2 * x, 5)); p.addCurve(to: pt(13.5 * x, 12), control1: pt(7 * x, 10), control2: pt(10 * x, 14.5))
                    p.addCurve(to: pt(12 * x, -1), control1: pt(15.5 * x, 9), control2: pt(14.5 * x, 0)); p.addCurve(to: pt(2 * x, 3), control1: pt(9 * x, -1.5), control2: pt(5 * x, 2)); p.closeSubpath()
                }
            }
            let knot = oval(0, 4, 3.6, 3.8), lids = path { $0.move(to: pt(-10.5, -6)); $0.addLine(to: pt(-2, -6)); $0.move(to: pt(2, -6)); $0.addLine(to: pt(10.5, -6)) }
            let dots: [(CGFloat, CGFloat)] = [(7.5, 7), (12, 9.3), (11.4, 2.6), (-7.5, 7), (-12, 9.3), (-11.4, 2.6), (0, 4.2)]
            edge([bow, knot, lids]); fill(bow, "F28A22"); fill(knot, "F28A22"); for (x, y) in dots { fill(oval(x, y, 1.35, 1.35), "FFEDC4") }
            for x in [CGFloat(-6.2), 6.2] { let e = arc(x, -6, 3.7, 180, 180); edge([e]); fill(e, "FFFFFF"); fill(arc(x + 1.3, -6, 1.9, 180, 180), "1D1D1F") }
            line(lids, "3A2A22", 1.6)
        default:
            let k = Look.now.accentHex, o = oval(0, 0, 8.5, 8.5), end = path { $0.move(to: pt(6, -6)); $0.addCurve(to: pt(17, -5), control1: pt(10, -11), control2: pt(12, -1)) }
            edge([o, end]); line(end, k, 1.5); fill(o, k); c.saveGState(); c.addPath(o); c.clip()
            for (a, b, d, w) in [(pt(-2, -8), pt(-6, -1), pt(-1, 8), false), (pt(2, -8), pt(-1, -1), pt(4, 7), false), (pt(-8, 3), pt(1, 8), pt(8, 1), true), (pt(-8, -1), pt(1, 4), pt(8, -2), true), (pt(-7, -5), pt(1, 0), pt(7, -5), true)] {
                line(path { $0.move(to: a); $0.addQuadCurve(to: d, control: b) }, w ? "FFFFFF" : "000000", 1, w ? 0.6 : 0.25)
            }
            c.restoreGState()
        }
    }
    /// For the tiles in the settings. A surprise shows the first four toys that suit the character.
    static func picture(_ k: Plaything, _ side: CGFloat, _ who: Style) -> NSImage {
        let suits = of(who), own = !who.isHuman ? [] : k == .any ? [suits[3], suits[1], suits[2]] : suits.contains(k) ? [k] : [], drawn = own.compactMap { Still.thing($0, who, px: (k == .any ? 1 : 2) * side) }
        return NSImage(size: NSSize(width: side, height: side), flipped: false) { r in
            guard let c = NSGraphicsContext.current?.cgContext else { return false }
            let one = r.width / 38, up: [Plaything: CGFloat] = [.feather: 9, .mouse: -3, .juice: -4.5, .bored: -2]
            func put(_ t: Plaything, _ x: CGFloat, _ y: CGFloat, _ big: CGFloat) {
                c.saveGState(); c.translateBy(x: side * x, y: side * y); c.scaleBy(x: one * big, y: one * big)
                c.translateBy(x: t == .mouse ? 3 : 0, y: up[t] ?? 0); t.paint(c, 0.1); c.restoreGState()
            }
            if !drawn.isEmpty {
                for (i, p) in drawn.enumerated() { c.draw(p, in: drawn.count == 1 ? r : CGRect(x: side * (i == 0 ? 0.25 : i == 1 ? 0 : 0.5), y: side * (i == 0 ? 0.48 : 0), width: side / 2, height: side / 2)) }
            } else if k == .any {
                for (i, t) in suits.prefix(4).enumerated() { put(t, i % 2 == 0 ? 0.27 : 0.73, i < 2 ? 0.74 : 0.25, 0.52) }
            } else if k == .none { c.setStrokeColor(NSColor(white: 0, alpha: 0.35).cgColor); c.setLineWidth(2); let o = r.insetBy(dx: side * 0.26, dy: side * 0.26); c.strokeEllipse(in: o); c.move(to: CGPoint(x: side * 0.33, y: side * 0.33)); c.addLine(to: CGPoint(x: side * 0.67, y: side * 0.67)); c.strokePath() }
            else { put(k, 0.5, 0.5, k == .juice ? 0.93 : 1.05) }
            return true
        }
    }
}
