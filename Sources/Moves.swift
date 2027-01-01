import Foundation
import simd

/// What it does while nothing happens. A person does something funny, one after the other up to shy. The rest is for pets, which do it when they feel like it.
enum Fun: Int, CaseIterable {
    case none, laugh, silly, puff, heart, cool, thanks, wave, cry, shy, drool, pant, ears, blink
    var length: Float {
        switch self {
        case .wave: return 3
        case .cool, .cry: return 4.6
        case .drool: return 4.9
        case .pant: return 4.3
        case .ears: return 0.25
        case .blink: return 0.16
        default: return 3.8
        }
    }
    /// The idle actions of this character. An emoji or a picture has none.
    static func of(_ s: Style) -> [Fun] {
        s.isHuman ? [.laugh, .silly, .puff, .heart, .cool, .thanks, .wave, .cry, .shy] : s.isPug ? [.drool, .pant, .ears, .blink] : s.animal == .picture ? [] : [.ears, .blink]
    }
}

/// How a person moves. Animals have their poses in Pose.swift and Toys.swift.
enum Moves {
    static let stand: Pose = {
        var p = Pose.still
        p.hip = V3(-1, 0, 25); p.chest = V3(0.5, 0, 42); p.head = V3(1, 0, 75.5); p.fl = V3(3, 15, 30); p.fr = V3(3, -15, 30); p.hl = V3(0, 7.5, 3); p.hr = V3(0, -7.5, 3); p.lift = 1; p.eyeOpen = 1
        return p
    }()

    /// 1 between two moments, 0 outside, with soft ends.
    private static func during(_ x: Float, _ from: Float, _ to: Float, _ soft: Float = 0.25) -> Float { smooth((x - from) / soft) * (1 - smooth((x - to) / soft)) }
    private static func limit(_ x: Float, _ low: Float, _ high: Float) -> Float { max(low, min(high, x)) }

    /// The wheels are for flying. For everything else he puts them away.
    static func flies(_ a: Act, _ t: Float) -> Bool { a == .walk || a == .run || a == .drag || a == .roll || (a == .fall && t < 0.8) }

    static func pose(_ a: Animator, _ p: inout Pose, _ m: inout Mood) {
        let t: Float = a.t, now: Float = a.time, bob: Float = sin(now * 2.1), look: Float = wrapAngle(-.pi / 2 - a.heading)
        var turn: Float = 0.55, mirror = cos(a.heading) > 0 || a.act == .play && a.toy == .pee
        p.chest.z += 0.25 * bob; p.head.z += 0.5 * bob; p.fl += V3(0, 0.5 * bob, 0.4 * bob); p.fr += V3(0, -0.5 * bob, 0.4 * bob); m.wind = 0.1 + 0.06 * sin(now * 1.7)
        if a.fun == .none && [Act.idle, .walk, .sit].contains(a.act) { smile(&m) }
        switch a.act {
        case .idle: break
        case .walk: fly(&p, &m, now, 0); turn = 0.7
        case .run: fly(&p, &m, now, 1); turn = 0.7
        case .sit: sit(&p, &m, now)
        case .loading:                          // arms folded, tapping his foot, while a ring of sparks goes round above him
            fold(&p, &m); p.headRoll = 0.12 * sin(now * 1.3); p.headPitch = 0.1; m.lookX = sin(now * 1.3); m.lookY = 0.7; m.browL = 0.9; m.browR = 0.2; m.smile = 0.2; m.wide = 3.6; m.shift = 0.4
            p.hr.z += 1.6 * max(0, sin(now * 9))
        case .sleep:
            if t < 0.5 { sit(&p, &m, now) } else { lie(&p, &m, now) }
            m.lidL = t < 0.35 ? 0.3 : 0; m.lidR = m.lidL; m.arch = -1; m.smile = 0.5; m.wide = 3.2; m.open = 0.12 + 0.12 * sin(now * 1.6)
        case .wake: if t < 0.2 { lie(&p, &m, now) } else { yawn(&p, &m, t < 0.7 ? 1 : 0.3) }
        case .stretch: yawn(&p, &m, during(t, 0.05, 1.05, 0.2))
        case .leftPaw, .rightPaw, .bothPaws: punch(&p, &m, t, a.act != .rightPaw, a.act != .leftPaw); mirror = false
        case .drag:                             // his red ribbon is around the pointer, and he leans back and pulls
            let tug: Float = sin(now * 7)
            p.hip = V3(-6, 0, 20); p.chest = V3(-11 - tug, 0, 36); p.head = V3(-13 - tug, 0, 68.5); p.fl = V3(8 - tug * 1.5, 3, 34); p.fr = V3(5 - tug * 1.5, -4, 32); p.hl = V3(9, 7, 3); p.hr = V3(1, -8, 3); p.headPitch = 0.12; p.lift = 7
            m.gripL = 1; m.gripR = 1; m.silk = 1; m.wind = 0.75; m.fire = 1.4; m.open = 0.42; m.teeth = 2; m.smile = -0.4; m.wide = 6.2; m.frownL = 0.8; m.frownR = 0.8; m.browL = -0.7; m.browR = -0.7; m.lidL = 0.62; m.lidR = 0.62; m.low = 0.22
        case .fall: dizzy(&p, &m, t, now)
        case .purr:                             // giggles, with both hands at the cheeks
            laugh(&m, now, 0.55); p.head += V3(0, sin(now * 30) * 0.5, abs(sin(now * 11)) * 1.2); p.fl = V3(13, 15, 58); p.fr = V3(13, -15, 58)
            m.gripL = 0.25; m.gripR = 0.25; m.palmL = 0.2; m.palmR = 0.2; m.tipL = 0.8; m.tipR = 0.8; m.blush = 1.3; m.kneeL = -0.3; m.kneeR = -0.3; p.hl.y = 5; p.hr.y = -5; p.lift += 2 * abs(sin(now * 11))
        case .meow:                             // calls out and waves, with a laugh from ear to ear, because that is what we hear
            let k: Float = smooth(t / 0.12) * (1 - smooth((t - 0.8) / 0.25))
            grin(&m, now, k); p.head.z += 1.5 * k; p.headPitch = 0.05 * k; p.squash = 0.05 * k
            wave(&p, &m, t, k)
        case .roll:                             // a somersault, wheels and all
            p.hip = V3(-5, 0, 21); p.chest = V3(3, 0, 36); p.head = V3(9, 0, 60); p.hl = V3(7, 7, 6); p.hr = V3(7, -7, 6); p.fl = V3(16, 10, 19); p.fr = V3(16, -10, 19); p.headPitch = -0.35; p.rollY = a.rollAngle; p.lift = 22
            m.gripL = 0.8; m.gripR = 0.8; m.wind = 0.5; m.fire = 1.5; laugh(&m, now, 0.5)
        case .play: play(a.toy, t, now, aside(a.heading), &p, &m)
        case .treat: dine(&p, &m, t)
        }
        if a.fun != .none { show(a.fun, a.funTime, now, &p, &m) }
        if flies(a.act, t) { p.lift += 10 } else { m.wheel = 0; m.fire = 0 }        // the wheels stand below his feet. He is on the ground without them
        if mirror { Self.mirror(&p, &m) }       // what the poses above do with one hand is on the side that we see best
        if a.act == .play && a.toy == .bored {      // he lies straight across the picture, wherever he looks
            let q: Float = look * (1 - smooth((abs(look) - 2) / 0.7)), c: Float = cos(q), n: Float = sin(q)
            func around(_ v: inout V3) { v = V3(v.x * c - v.y * n, v.x * n + v.y * c, v.z) }
            turn = 2; around(&p.hip); around(&p.chest); around(&p.head); around(&p.fl); around(&p.fr); around(&p.hl); around(&p.hr)
        }
        if a.act == .play && a.toy == .pee {        // it is always the left hand that he spreads out, pointing to 8 o'clock on the screen
            let l = pee(t), o: Float = l.spread, out = V3(12, 25, 32 + sin(t * 2.6))
            turn *= 1 - l.away; p.fl = mix(p.fl, out, o); m.gripL += (0 - m.gripL) * o; m.palmL += (1.2 - m.palmL) * o; m.tipL += (0.35 - m.tipL) * o
        }
        p.headYaw += limit(look, -turn, turn) * (1 - smooth((abs(look) - 2) / 0.7))       // and he looks at us, except when he flies away
        if a.act == .idle || a.act == .walk || a.act == .run {
            let lean: Float = a.push * 0.16, bend: Float = limit(a.turnRate * 0.09, -1, 1)
            p.rollY += lean; p.headPitch += lean * 0.8; p.rollX -= bend * 0.16; p.headRoll += bend * 0.10
        }
        if a.blink, [.idle, .sit, .walk, .run, .loading, .play].contains(a.act) { p.eyeOpen = 0 }
    }

    private static func mirror(_ p: inout Pose, _ m: inout Mood) {
        func over(_ v: V3) -> V3 { V3(v.x, -v.y, v.z) }
        (p.fl, p.fr) = (over(p.fr), over(p.fl)); (p.hl, p.hr) = (over(p.hr), over(p.hl)); p.hip = over(p.hip); p.chest = over(p.chest); p.head = over(p.head)
        p.headYaw = -p.headYaw; p.headRoll = -p.headRoll; p.rollX = -p.rollX
        (m.eyeL, m.eyeR) = (m.eyeR, m.eyeL); (m.lidL, m.lidR) = (m.lidR, m.lidL); (m.browL, m.browR) = (m.browR, m.browL); (m.frownL, m.frownR) = (m.frownR, m.frownL)
        (m.gripL, m.gripR) = (m.gripR, m.gripL); (m.pointL, m.pointR) = (m.pointR, m.pointL); (m.palmL, m.palmR) = (m.palmR, m.palmL); (m.tipL, m.tipR) = (m.tipR, m.tipL); (m.kneeL, m.kneeR) = (m.kneeR, m.kneeL)
        m.lookX = -m.lookX; m.shift = -m.shift; m.smirk = -m.smirk
    }

    /// Skates through the air on his wheels: one leg pushes off to the back and the side while the other one glides, and the arms swing. `fast`: bent low like a racer, with the red silk behind him.
    private static func fly(_ p: inout Pose, _ m: inout Mood, _ now: Float, _ fast: Float) {
        let w: Float = sin(now * (fast < 0.5 ? 4.6 : 8.5)), l: Float = max(0, w), r: Float = max(0, -w)
        if fast < 0.5 {
            p.rollY = 0.12; p.headPitch = 0.10; p.lift = 9 + 1.5 * abs(w); p.hip = V3(-2, -3 * w, 23.5); p.chest = V3(0.5, -4 * w, 40.3); p.head = V3(2, -4.5 * w, 73.6); p.rollX = 0.05 * w
            p.hl = V3(4 - 13 * l, 6.5 + 6 * l, 3 + 4 * l); p.hr = V3(4 - 13 * r, -6.5 - 6 * r, 3 + 4 * r); p.fl = V3(3 + 11 * w, 18, 33 + 3 * l); p.fr = V3(3 - 11 * w, -18, 33 + 3 * r); m.scarf = 0.62
            m.palmL = -0.3; m.palmR = -0.3; m.gripL = 0.15; m.gripR = 0.15; m.wind = 0.6; m.fire = 1.3; return
        }
        p.rollY = 0.30; p.headPitch = 0.30; p.lift = 10 + 2 * abs(w); p.hip = V3(-6, -4 * w, 19.5); p.chest = V3(1, -5.5 * w, 35); p.head = V3(6, -6 * w, 67.5); p.rollX = 0.09 * w
        p.hl = V3(7 - 24 * l, 6.5 + 9 * l, 3 + 7 * l); p.hr = V3(7 - 24 * r, -6.5 - 9 * r, 3 + 7 * r); p.fl = V3(2 + 19 * w, 16 - 5 * l, 32 + 6 * l); p.fr = V3(2 - 19 * w, -16 + 5 * r, 32 + 6 * r); m.scarf = 1
        m.gripL = 0.8; m.gripR = 0.8; m.wind = 1.25; m.fire = 1.7; m.open = 0.34; m.teeth = 2; m.smile = 2; m.wide = 6.6; m.frownL = 0.55; m.frownR = 0.55; m.browL = -0.5; m.browR = -0.5; m.lidL = 0.62; m.lidR = 0.62; m.low = 0.16
    }
    /// Cross-legged on the ground, with the hands on the knees.
    private static func sit(_ p: inout Pose, _ m: inout Mood, _ now: Float) {
        let b: Float = sin(now * 2.1)
        p.hip = V3(-4, 0, 8.5); p.chest = V3(-2.5, 0, 25.5 + 0.3 * b); p.head = V3(-1.5, 0, 59 + 0.6 * b); p.hl = V3(10, -4, 4); p.hr = V3(7, 5, 3.4); p.fl = V3(8, 15, 15 + 0.3 * b); p.fr = V3(8, -15, 15 + 0.3 * b); p.lift = 1
        m.kneeL = 1; m.kneeR = 1; m.gripL = 0.4; m.gripR = 0.4; m.palmL = -1.2; m.palmR = -1.2; m.flat = 1
    }
    /// Lies on his back, hands behind the head, one leg over the other.
    private static func lie(_ p: inout Pose, _ m: inout Mood, _ now: Float) {
        let b: Float = sin(now * 1.6)
        p.hip = V3(1, 0, 7); p.chest = V3(-10, 0, 19.5 + 0.4 * b); p.head = V3(-23, 0, 45 + 0.8 * b); p.headPitch = 0.34; p.hl = V3(27, 2, 13); p.hr = V3(24, -7, 5); p.fl = V3(-19, 15, 38); p.fr = V3(-19, -15, 38); p.lift = 1
        m.kneeL = 0.15; m.kneeR = 0.15; m.gripL = 0.5; m.gripR = 0.5; m.wind = 0.02; m.flat = 1
    }
    /// Folded arms.
    private static func fold(_ p: inout Pose, _ m: inout Mood) { p.fl = V3(9.5, -4.5, 36.5); p.fr = V3(10.5, 5, 38.5); m.gripL = 0.6; m.gripR = 0.6; m.palmL = 0; m.palmR = 0 }
    private static func yawn(_ p: inout Pose, _ m: inout Mood, _ k: Float) {
        p.fl = mix(p.fl, V3(-2, 15, 63), k); p.fr = mix(p.fr, V3(-2, -13, 65), k); p.chest.z += 1.5 * k; p.head += V3(-1.5, 0, 1.5) * k; p.headPitch += 0.16 * k; p.squash = 0.05 * k
        m.gripL = 0.45 + 0.5 * k; m.gripR = m.gripL; m.lidL = 0.92 * (1 - k); m.lidR = m.lidL; m.arch = 0.3; m.open = 0.85 * k; m.wide = 5.6 - 2 * k; m.smile = 1.3 - 1.6 * k; m.teeth = 0; m.browL = 1.2 * k; m.browR = 1.2 * k; m.tears = 0
    }
    /// Jumps down at the pointer with a fist in front, or with both.
    private static func punch(_ p: inout Pose, _ m: inout Mood, _ t: Float, _ left: Bool, _ right: Bool) {
        let both = left && right
        m.gripL = 1; m.gripR = 1; m.frownL = 0.9; m.frownR = 0.9; m.browL = -0.6; m.browR = -0.6; m.lidL = 0.75; m.lidR = 0.75
        if t < 0.07 {
            let up = both ? V3(-3, 0, 62) : V3(-5, 0, 47)
            p.lift = both ? 21 : 14; p.squash = 0.07; p.chest += V3(-2, 0, 1); p.head += V3(-3, 0, 1); m.open = 0.3; m.teeth = 2
            if left { p.fl = up + V3(0, 13, 0) }
            if right { p.fr = up + V3(0, -13, 0) }
        } else if t < 0.3 {
            let aside: Float = both ? 4.5 : 1.5
            p.lift = 3; p.hip = V3(4, 0, 18.5); p.chest = V3(16, 0, 29); p.head = V3(27, 0, 58); p.headPitch = -0.08; p.squash = both ? -0.12 : -0.07; p.hl = V3(-4, 8, 3); p.hr = V3(-4, -8, 3); m.open = 0.7; m.teeth = 2; m.wide = 6.4; m.smile = 1; m.wind = 0.5
            p.fl = left ? V3(35, aside, 8) : V3(-2, 16, 34); p.fr = right ? V3(35, -aside, 8) : V3(-2, -16, 34)
        }
    }
    /// Too many turns. The wheels go out, he sits down and everything goes round.
    private static func dizzy(_ p: inout Pose, _ m: inout Mood, _ t: Float, _ now: Float) {
        m.dizzy = 1; m.lidL = 0.95; m.lidR = 0.95; m.eyeL = 1.12; m.eyeR = 0.95; m.wide = 5; m.smile = -0.8 + 0.8 * sin(now * 5); m.browL = 1; m.browR = 0.3; m.frownL = -0.6; m.frownR = -0.6; m.gripL = 0.3; m.gripR = 0.3
        if t < 0.8 { p.fl = V3(1, 24, 44); p.fr = V3(1, -24, 44); p.hl = V3(-3, 9, 3); p.lift = 13; m.open = 0.6; m.wide = 5.6; m.wind = 0.2; m.fire = 1.6; return }
        let q: Float = t < 2.2 ? 1 : 0, w: Float = now * 5, c: Float = cos(w), s: Float = sin(w)
        p.hip = V3(-3, 0, 8.5); p.chest = V3(-3 + c, s * 1.5, 25.5); p.head = V3(-1 + 3 * c, 4 * s, 58); p.headRoll = 0.22 * s; p.hl = V3(19, 10, 3); p.hr = V3(17, -11, 3.5); p.fl = V3(3, 17, 11); p.fr = V3(3, -17, 11); p.lift = 1
        m.kneeL = 0.4; m.kneeR = 0.4; m.tongue = q; m.open = 0.3; m.flat = 1
    }
    /// Laughs with his eyes shut: heavy lids, and a grin up to his ears with two rows of small pointed teeth.
    private static func laugh(_ m: inout Mood, _ now: Float, _ open: Float) {
        m.lidL = 0; m.lidR = 0; m.arch = 0.3; m.low = 0.3; m.open = 0.34 + 0.25 * open + 0.04 * sin(now * 22); m.smile = 2.7; m.wide = 10.6; m.teeth = 3; m.browL = 0.8; m.browR = 0.8; m.frownL = -0.3; m.frownR = -0.3; m.blush = 1.2; m.smirk = 0
    }
    /// His normal face: a wide, crooked smile that shows a few teeth, and brows that don't promise anything good.
    private static func smile(_ m: inout Mood) {
        m.wide = 8.6; m.smile = 1.6; m.smirk = 0.8; m.open = 0.13; m.teeth = 1; m.browL = 0.6; m.browR = 0.2; m.frownL = -0.6; m.frownR = -0.9; m.blush = 1
    }
    /// The mouth wide open from ear to ear, with small pointed teeth and round eyes.
    private static func grin(_ m: inout Mood, _ now: Float, _ k: Float) {
        m.open = (0.98 + 0.10 * sin(now * 22)) * k; m.smile = 1.3 + 0.9 * k; m.smirk = 0.25 * (1 - k); m.teeth = 3; m.blush = 0.8 + 0.5 * k; m.wide = 5.6 + 6 * k; m.browL = 0.9 * k; m.browR = 0.9 * k; m.frownL = -0.15 * k; m.frownR = -0.15 * k
        m.lidL = 0.92 + 0.08 * k; m.lidR = m.lidL; m.low = 0.02 * (1 - k); m.iris = 0.95 - 0.1 * k
    }
    /// The hand is beside the face, where the head doesn't hide it.
    private static func wave(_ p: inout Pose, _ m: inout Mood, _ t: Float, _ k: Float) {
        let hand: V3 = p.chest + V3(13, -22 - 2.4 * sin(t * 13), 15)
        p.fr = mix(p.fr, hand, k); m.gripR += (0 - m.gripR) * k; m.palmR += (1.55 - m.palmR) * k; m.tipR = 0.9 * k
    }

    /// Kung fu as in a Chinese opera: he snaps from one pose into the next and holds it, whirls around once, and freezes in the last one.
    private static func opera(_ time: Float, _ p: inout Pose, _ m: inout Mood) {
        let t: Float = fmod(time, stage)
        func strike(_ q: inout Pose, _ o: inout Mood, _ hip: V3, _ chest: V3, _ head: V3, _ fl: V3, _ fr: V3, _ hl: V3, _ hr: V3, _ kneeL: Float, _ kneeR: Float) { q.hip = hip; q.chest = chest; q.head = head; q.fl = fl; q.fr = fr; q.hl = hl; q.hr = hr; o.kneeL = kneeL; o.kneeR = kneeR }
        p.lift = 1; m.flat = 0; m.frownL = 1; m.frownR = 1; m.browL = -0.5; m.browR = -0.5; m.lidL = 0.9; m.lidR = 0.9; m.low = 0.06; m.smile = -0.4; m.smirk = 0; m.wide = 6; m.teeth = 2; m.blush = 0.8; m.palmL = 0; m.palmR = 0; m.wind = 0.15
        if t < 1.1 { strike(&p, &m, V3(-1, 0, 25), V3(-0.5, 0, 42.5), V3(-1, 0, 76), V3(9.5, -4.5, 37.5), V3(10.5, 5, 39.5), V3(0, 4, 3), V3(0, -4, 3), 0, 0); m.gripL = 0.6; m.gripR = 0.6; m.open = 0.1; m.teeth = 1; m.smile = -1.2; m.wide = 4.6 }      // arms crossed, feet together, and a look that says: watch
        else if t < 2.2 { strike(&p, &m, V3(-1, 2, 26), V3(0, 2, 43), V3(0, 3, 76), V3(3, 31, 52), V3(5, -30, 54), V3(0, 2, 3), V3(13, -9, 18), 0, 0.5); m.gripL = 0; m.gripR = 0; m.palmL = 1.3; m.palmR = 1.3; m.tipL = 0.9; m.tipR = 0.9; m.open = 0.3; p.headYaw = -0.5; m.lookX = -0.7 }      // on one leg like a crane, the palms far out, and a glance to the side
        else if t < 3 { strike(&p, &m, V3(-1, 0, 15), V3(1, 0, 32), V3(3, 0, 65), V3(17, -9, 34), V3(18, 9, 30), V3(3, 16, 3), V3(3, -16, 3), 1, 1); m.gripL = 1; m.gripR = 1; m.open = 0.12; m.teeth = 1; m.smile = -1; m.wide = 4.8 }      // down into the horse stance, with the forearms crossed
        else if t < 3.9 { strike(&p, &m, V3(-1, 0, 14), V3(-1, 0, 31), V3(1, 0, 64.5), V3(6, 27, 36), V3(6, -27, 30), V3(3, 17, 3), V3(3, -17, 3), 1, 1); m.gripL = 0; m.gripR = 0; m.palmL = 0.9; m.palmR = 0.9; m.tipL = 0.5; m.tipR = 0.5; m.open = 0.85; m.wide = 6.6; m.smile = 0.2; m.wind = 0.5 }      // and they fly apart, with a shout
        else if t < 4.95 { strike(&p, &m, V3(0, -1, 26), V3(2, -1, 43), V3(3, -1, 76), V3(5, 23, 44), V3(5, -23, 37), V3(-13, 13, 15), V3(1, -1, 3), 0, 0); m.gripL = 0.1; m.gripR = 0.1; m.palmL = 0.5; m.palmR = 0.5; m.open = 0.4; m.wind = 0.9; p.lift = 3 }      // whirls around on one leg, and the other one flies behind
        else if t < 6.3 { strike(&p, &m, V3(-1, -2, 26), V3(0, -2, 43), V3(-1, -3, 76), V3(10, 31, 47), V3(7, -32, 69), V3(13, 9, 18), V3(0, -2, 3), 0.5, 0); m.gripL = 0; m.gripR = 0.1; m.palmL = 1; m.palmR = 1.5; m.tipL = 1; m.tipR = 0.9; m.open = 0.42; p.headYaw = 0.3; m.lookX = 0.7 }      // one hand pushes the air away, the other one is above his head, and a knee is up
        else if t < 6.9 { strike(&p, &m, V3(-2, 0, 20), V3(-1, 0, 36.5), V3(0, 0, 69.5), V3(5, 14, 27), V3(5, -14, 27), V3(1, 7, 3), V3(1, -7, 3), 0.3, 0.3); m.gripL = 1; m.gripR = 1; m.lidL = 0; m.lidR = 0; m.arch = -1; m.open = 0.1; m.teeth = 1; m.smile = -0.8; m.wide = 4.2 }      // gathers all his strength, with the fists at his waist
        else { strike(&p, &m, V3(-1, -5, 14), V3(2, -3, 30.5), V3(4, -2, 63.5), V3(16, 25, 39), V3(-2, -35, 54), V3(5, 27, 3), V3(3, -13, 3), 0.15, 1); m.gripL = 0.9; m.pointL = 1; m.tipL = 0.9; m.palmL = 0.3; m.gripR = 1; m.open = 0.46; m.wide = 7; m.eyeL = 1.1; m.eyeR = 1.1; m.iris = 0.78; m.lidL = 1; m.lidR = 1; let d: Float = t - 6.9, shake: Float = sin(d * 17) * (1 - smooth((d - 0.35) / 0.5)), jab: Float = smooth((d - 0.8) / 0.1) * (1 - smooth((d - 0.95) / 0.2)); p.headYaw = 0.22 * shake; p.headRoll = -0.06 * smooth(d / 0.9); p.fl.x += 2 * jab }      // and the last pose: low down, one leg far out, one finger up, the other fist high. He shakes his head into it, and glares
    }
    /// How long the show takes, and how far he has whirled around in between: once, from 0 to a full circle.
    static let stage: Float = 9.4
    static func whirl(_ t: Float) -> Float { 2 * .pi * smooth((fmod(t, stage) - 3.9) / 1.05) }

    /// Six of the funniest and cutest faces of his stickers, and two more, which look good standing and sitting.
    private static func show(_ f: Fun, _ t: Float, _ now: Float, _ p: inout Pose, _ m: inout Mood) {
        let n: Float = f.length, k: Float = smooth(t / 0.3) * (1 - smooth((t - n + 0.35) / 0.35)), c: V3 = p.chest, h: V3 = p.head
        func hands(_ q: inout Pose, _ l: V3, _ r: V3) { q.fl = mix(q.fl, l, k); q.fr = mix(q.fr, r, k) }
        func to(_ x: Float, _ goal: Float) -> Float { x + (goal - x) * k }
        switch f {
        case .none, .drool, .pant, .ears, .blink: break
        case .laugh:                            // points at you and can't stop laughing
            let shake: Float = abs(sin(now * 11))
            grin(&m, now, k)
            hands(&p, c + V3(8.5, 3, -9), c + V3(17, -9, -1)); m.gripR = to(m.gripR, 1); m.pointR = k; m.gripL = to(m.gripL, 0.3); m.palmR = to(m.palmR, -0.6)
            p.head += V3(-1.5, 0, shake * 1.4) * k; p.chest.z += shake * 0.7 * k; p.headPitch += 0.14 * k; p.headRoll += (0.12 + 0.05 * sin(now * 3)) * k
        case .silly:                            // one eye big, one eye small, all teeth, and fingers wiggling at the ears
            let w: Float = sin(now * 9)
            hands(&p, h + V3(1, 25, -13), h + V3(1, -25, -13)); m.gripL = to(m.gripL, 0.15 + 0.35 * max(0, w)); m.gripR = to(m.gripR, 0.15 + 0.35 * max(0, -w)); m.palmL = 1.5 * k; m.palmR = 1.5 * k; m.tipL = 0.8 * k; m.tipR = 0.8 * k
            m.eyeL = to(1, 1.24); m.eyeR = to(1, 0.82); m.iris = to(m.iris, 0.72); m.lidL = to(m.lidL, 1); m.lidR = m.lidL; m.cross = -0.75 * k; m.lookY = 0.3 * w * k; m.low = to(m.low, 0); m.open = 0.42 * k; m.teeth = 2
            m.wide = to(m.wide, 8); m.smile = to(m.smile, 2.4); m.smirk = 0; m.tongue = during(t, 1.7, 3); m.browL = 1.5 * k; m.browR = 0.2 * k; p.headRoll += 0.24 * sin(now * 3.2) * k
        case .puff:                             // a wide-eyed stare, a small pinched mouth and cheeks full of air, until he can't any more
            let full: Float = during(t, 0.25, 2.7, 0.3), late: Float = smooth((t - 1.2) / 1.4) * full, out: Float = during(t, 2.8, 3.4, 0.15)
            m.puff = full; m.lidL = to(m.lidL, 1); m.lidR = m.lidL; m.low = to(m.low, 0); m.eyeL = 1; m.eyeR = 1; m.iris = to(m.iris, 0.74); m.cross = 0.78 * k; m.lookX = -0.1 * k; m.lookY = -0.55 * k; m.wide = to(m.wide, 3); m.smile = to(m.smile, -0.35)
            m.smirk = to(m.smirk, 0.2); m.shift = 0.1 * full; m.blush = 0.6 + 0.2 * late; m.browL = 1.5 * k; m.browR = 1.5 * k; m.frownL = -0.7 * k; m.frownR = -0.7 * k; m.open = 0.55 * out
            hands(&p, c + V3(9, 9.5, -13), c + V3(9, -9.5, -13)); m.gripL = to(m.gripL, 1); m.gripR = m.gripL; p.head += V3(0, sin(now * 45) * 0.4, 0.8) * late; p.head.z -= 2 * out
        case .heart:                            // a heart, just for you
            let beat: Float = 1 + 0.08 * sin(now * 9), push: Float = 3 * smooth((t - 0.5) / 0.3)
            hands(&p, c + V3(11 + push, 9.5, -1), c + V3(11 + push, -9.5, -1)); m.gripL = to(m.gripL, 0.22); m.gripR = m.gripL; m.palmL = 0.2 * k; m.palmR = 0.2 * k; m.heart = during(t, 0.25, 3.3, 0.2) * beat
            m.lidL = to(m.lidL, 0.85); m.lidR = t > 1.5 && t < 2.6 ? 0 : m.lidL; m.arch = 1; m.low = to(m.low, 0.2); m.smile = to(m.smile, 2.1); m.open = 0.28 * k; m.teeth = 1; m.blush = to(m.blush, 1.5); m.browL = 0.7 * k; m.browR = 0.7 * k
            p.headRoll += 0.2 * k; p.head += V3(1, 1.5, 0) * k
        case .cool:                             // sunglasses drop onto his nose, and he looks at you over the top. Number one
            p.shades = during(t, 0.35, 4.1, 0.35); hands(&p, c + V3(6, 13, -15), c + V3(15, -17, 9)); m.gripL = to(m.gripL, 0.7); m.gripR = to(m.gripR, 1); m.pointR = k; m.tipR = k; m.palmR = 1.2 * k
            m.smile = to(m.smile, 1.5); m.smirk = to(m.smirk, 0.6); m.wide = to(m.wide, 7); m.open = 0.42 * k; m.teeth = 3; m.lidL = to(m.lidL, 0.95); m.lidR = m.lidL; m.low = to(m.low, 0); m.iris = to(m.iris, 0.85)
            m.browL = -0.2 * k + 0.9 * during(t, 1.4, 3.4); m.browR = -0.6 * k; m.frownL = 1.1 * k; m.frownR = 1.1 * k
            p.headRoll += 0.10 * k; p.headPitch += (0.10 + 0.05 * sin(now * 5)) * k; p.head.z += 0.6 * sin(now * 5) * k
        case .thanks:                           // palms together and a bow, the way people say hello and thank you in Cambodia
            let bow: Float = during(t, 0.8, 2.6, 0.35), high: Float = 5 - 1.5 * bow
            hands(&p, c + V3(12.5, 2.3, high), c + V3(12.5, -2.3, high)); m.gripL = to(m.gripL, 0); m.gripR = m.gripL; m.palmL = 0; m.palmR = 0; m.tipL = 0.92 * k; m.tipR = 0.92 * k
            p.chest += V3(4, 0, -1.2) * bow; p.head += V3(9, 0, -3.5) * bow; p.fl.x += 4 * bow; p.fr.x += 4 * bow; p.headPitch -= 0.26 * bow
            m.lidL = to(m.lidL, 0.85) * (1 - bow); m.lidR = m.lidL; m.arch = 1; m.low = to(m.low, 0.2); m.smile = to(m.smile, 2); m.wide = to(m.wide, 6.2); m.browL = 0.6 * k; m.browR = 0.6 * k; m.blush = to(m.blush, 1.1)
        case .wave:                             // hello, you there!
            wave(&p, &m, t, k); m.lidL = to(m.lidL, 0.88); m.lidR = m.lidL; m.smile = to(m.smile, 1); m.smirk = to(m.smirk, 0.2); m.open = 0.38 * k; m.teeth = 4; m.wide = to(m.wide, 7.6); m.browL = 1.1 * k; m.browR = 1.1 * k; m.blush = to(m.blush, 1)
            p.headRoll += (0.14 + 0.05 * sin(t * 13)) * k; p.head.z += abs(sin(t * 6.5)) * k
        case .cry:                              // cries a river, and then peeks if anybody noticed
            let peek: Float = during(t, 2.9, 4.1, 0.2), sad: Float = k * (1 - peek)
            m.tears = sad; m.lidL = to(m.lidL, 0.95); m.lidR = to(m.lidR, 0.95 - 0.5 * peek); m.lookX = 0.6 * peek; m.lookY = 0.15 * sad; m.iris = to(m.iris, 0.85)
            m.low = to(m.low, 0.02); m.open = (0.95 + 0.10 * sin(now * 20)) * sad; m.teeth = 3; m.wide = 5.6 + 2.2 * sad; m.smile = 1.3 - 3.7 * sad; m.smirk = 0.25 + peek
            m.browL = 0.9 * sad + 1.3 * peek; m.browR = 0.9 * sad; m.frownL = -1.3 * sad; m.frownR = -1.3 * sad; m.blush = to(m.blush, 1.2)
            hands(&p, c + V3(11, 9, -6), c + V3(11, -9, -6)); m.gripL = to(m.gripL, 0.95); m.gripR = m.gripL
            let nod: Float = -1.5 + 0.8 * abs(sin(now * 8))
            p.head += V3(1.5, sin(now * 22) * 0.5 * sad, nod) * k; p.headRoll += 0.12 * sin(now * 4) * sad + 0.16 * peek
        case .shy:                              // oops! He scratches his head, with warm cheeks and a grin that says sorry
            let rub: Float = during(t, 0.5, 1.5, 0.15) + during(t, 1.9, 3.1, 0.15), w: Float = sin(t * 19) * rub, aside: Float = during(t, 1.5, 2.5)
            let arc: V3 = V3(5, -12, 0) * sin(.pi * k), there = V3(13, -17.5 + 1.6 * w, 10 + 0.9 * w)
            hands(&p, c + V3(3, 14, -14), h + there + arc); m.gripL = to(m.gripL, 0.6); m.gripR = to(m.gripR, 0.20 + 0.16 * w); m.palmR = -0.9 * k; m.stare = k
            m.iris = to(m.iris, 0.8); m.lidL = to(m.lidL, 1); m.lidR = m.lidL; m.low = to(m.low, 0); m.cross = 0.6 * k * (1 - aside); m.lookX = -0.75 * aside; m.lookY = -0.1 * k; m.open = (0.62 + 0.03 * sin(now * 20)) * k
            m.teeth = 4; m.wide = to(m.wide, 8.8); m.smile = to(m.smile, 1); m.smirk = to(m.smirk, 0); m.browL = 1.1 * k; m.browR = m.browL; m.frownL = -0.6 * k; m.frownR = m.frownL; m.blush = to(m.blush, 1.7)
            p.headRoll += (0.19 + 0.02 * w) * k; p.headPitch -= 0.03 * k; p.chest += V3(0, -1, 2.5) * k; p.head.z -= 1.5 * k
        }
    }

    // ---- his own games
    private static let beat: Float = 0.92, round: Float = 9.2, lead: Float = 0.03       // from one kick to the next, how long a game is, and how much earlier the leg starts, because it needs a moment
    private static func toe(_ i: Int) -> V3 { V3(17, i % 2 == 0 ? -3.5 : 3.5, 25) }
    /// Where the shuttlecock is, how it stands, which foot is next, and how far the kick has come: four kicks from foot to foot, a very high one, and then it lands on his head.
    static func kick(_ t: Float) -> (at: V3, up: V3, foot: Int, q: Float) {
        let u: Float = fmod(t, round), n = Int(u / beat), s: Float = u - 5 * beat, top = V3(2, 0, 104)
        var q: Float = frac(u / beat), up = V3(0, 0, 1), foot = n % 2, at: V3 = mix(toe(n), toe(n + 1), q), ahead: Float = 1      // ahead: it flies around his big head, not through it
        at.z += (n % 4 == 3 ? 62 : 50) * 4 * q * (1 - q)
        if s >= 0 && s < 1.5 {                                  // the high one
            q = s / 1.5; foot = 1; at = mix(toe(5), top, q); at.z += 74 * 4 * q * (1 - q); ahead = 1 - smooth((q - 0.3) / 0.4)
        } else if s >= 1.5 && s < 3.4 {                         // on his head
            q = 1; ahead = 0; at = top + V3(0, 0, 0.6 * sin(t * 9)); up = simd_normalize(V3(0.12 * sin(t * 5), 0.2 * sin(t * 4), 1))
        } else if s >= 3.4 {
            let v: Float = (s - 3.4) / (round - 5 * beat - 3.4)
            q = v; foot = 0; at = mix(top, toe(0), smooth(v)); at.z = top.z + (25 - top.z) * v + 30 * 4 * v * (1 - v); ahead = smooth((v - 0.08) / 0.32)
        }
        at.x += 23 * ahead * smooth((at.z - 32) / 22)
        let tilt: Float = (n % 2 == 0 ? 0.35 : -0.35) * sin(q * 2 * .pi)
        if s < 1.5 { up = simd_normalize(V3(0.1, tilt, 1)) }
        return (at, up, foot, q)
    }
    /// The spear: where its middle is, which way it points, and how much its tip burns.
    static func spear(_ t: Float) -> (at: V3, way: V3, hot: Float) {
        let u: Float = fmod(t, 9.6), a: Float = u * 8.5 + 0.7, gone: Float = smooth((u - 9.3) / 0.3), k: Float = smooth((u - 2.9) / 0.35) * (1 - gone), q: Float = frac(clamp01((u - 3.3) / 2.7) * 3)
        let stab: Float = u < 3.3 || u > 6 ? 0 : smooth(q / 0.16) * (1 - smooth((q - 0.45) / 0.45)), hero: Float = smooth((u - 6) / 0.4) * (1 - gone), twirl = V3(0.15, cos(a), sin(a))
        var at: V3 = mix(V3(17, -4, 38), V3(10, -4 - 15 * stab, 35), k), way: V3 = simd_normalize(mix(twirl, V3(0.25, -0.95, 0.14), k))
        at = mix(at, V3(9, 8, 35), hero); way = mix(way, V3(0.1, 0.80, 0.60), hero)
        return (at, simd_length(way) < 0.05 ? V3(0, 0, 1) : simd_normalize(way), max(stab, 0.55 * hero))
    }
    /// A pee break, as in the film: he turns round and trots off with his back to us, stands in front of a big pot that isn't his, spreads out his left hand, and the water runs into it. It shows children what not to do in another home, and nothing else. He is always dressed.
    static let potAt: Float = .pi - 0.62, potFar: Float = 34       // the way from him to the pot, on the left of the screen. It stays there when he turns around
    struct Break { var trot: Float = 0, near: Float = 0, pot: Float = 0, away: Float = 0, spread: Float = 0, flow: Float = 0 }
    static func pee(_ t: Float) -> Break {
        let u: Float = fmod(t, 7.2), gone: Float = 1 - smooth((u - 6) / 0.35)
        var l = Break()
        l.trot = during(u, 0.3, 1, 0.2); l.near = smooth((u - 0.4) / 0.7); l.pot = smooth(u / 0.4) * gone; l.away = smooth((u - 0.1) / 0.55) * (1 - smooth((u - 5.8) / 0.6))
        l.spread = during(u, 1.6, 5.4, 0.35); l.flow = smooth((u - 2.3) / 0.25) * (1 - smooth((u - 4.9) / 0.3))
        return l
    }
    /// The ride: how high the pig jumps, how its ears beat, how it leans, and how glad it is about being patted.
    static func ride(_ t: Float) -> (hop: Float, flap: Float, tilt: Float, glad: Float) {
        let u: Float = fmod(t, 10.4), wild: Float = during(u, 3.6, 6.8, 0.5), glad: Float = during(u, 7.4, 9.9, 0.4), calm = glad > 0.3
        let hop: Float = (3 + 5 * wild) * (1 - 0.8 * glad) * (1 + sin(t * (calm ? 3 : 7))), flap: Float = sin(t * (calm ? 5 : 13)) * (1 - 0.4 * glad), tilt: Float = (0.05 + 0.15 * wild) * (1 - glad) * sin(t * 3.4)
        return (hop, flap, tilt, glad)
    }
    private static func peeing(_ t: Float, _ p: inout Pose, _ m: inout Mood) {
        let l = pee(t), step: Float = sin(t * 11) * l.trot, still: Float = l.away * (1 - l.trot), w: Float = sin(t * 1.9) * still
        smile(&m); m.lidL = 0.6; m.lidR = 0.6; m.browL = 0.5; m.browR = 0.5
        // Off he trots with his back to us, rocking from side to side, and then he stands in front of the pot with both hands at his sash
        p.hl += V3(5 * step, 2 * still, 5 * max(0, step)); p.hr += V3(-5 * step, -2 * still, 5 * max(0, -step)); p.hip.y += 1.5 * step; p.chest.y += 2.2 * step; p.head.y += 3.5 * step; p.headRoll += 0.12 * step
        p.fl = mix(p.fl, V3(10.5, 3.4, 28), l.away); p.fr = mix(p.fr, V3(10.5, -3.4, 28), l.away); m.gripL = 0.75; m.gripR = 0.75
        p.hip.x += 2 * still; p.chest += V3(-1.5 * still, 0.5 * w, 0); p.head += V3(-2 * still, w, 0); p.headPitch += 0.06 * still; p.headRoll += 0.05 * w
        let back = V3(-12 * (1 - l.near) * l.away, -12 * (1 - l.away) * l.pot, 0)       // he walks up to it, and never hides it
        p.hip += back; p.chest += back; p.head += back; p.fl += back; p.fr += back; p.hl += back; p.hr += back
    }
    // ---- a whole pot of soup, as in the second film
    static let meal: Float = 10, kettle: Float = 17.5       // how long it takes, and half the width of the pot
    /// How far he is: the pot is there, both hands are on it, it is up at his mouth, how far it is tipped, one gulp, how full his stomach is, how far the empty pot has flown, and then he wipes his mouth, pats his stomach, and burps.
    struct Supper { var pot: Float = 0, grab: Float = 0, lift: Float = 0, tip: Float = 0, gulp: Float = 0, full: Float = 0, toss: Float = 0, wipe: Float = 0, pat: Float = 0, burp: Float = 0 }
    static func soup(_ t: Float) -> Supper {
        let u: Float = fmod(t, meal)
        var l = Supper()
        for n in 0..<4 { let q: Float = (u - 2.15 - 0.62 * Float(n)) / 0.55; l.gulp += sin(clamp01(q) * .pi); l.full += smooth(q - 0.3) / 4 }
        l.pot = smooth(u / 0.35); l.grab = smooth((u - 1.05) / 0.3) * (1 - smooth((u - 4.85) / 0.15)); l.lift = smooth((u - 1.45) / 0.5); l.tip = 0.5 * smooth((u - 1.5) / 0.5) + 1.2 * clamp01((u - 2.1) / 2.3)
        l.full *= 1 - smooth((u - 8.75) / 0.8); l.toss = clamp01((u - 4.8) / 0.8); l.wipe = during(u, 5.45, 6.2, 0.2); l.pat = during(u, 6.4, 8.4); l.burp = during(u, 8.55, 9.1, 0.12)
        return l
    }
    /// How far his face is turned to the side to look at us, before he is mirrored.
    static func aside(_ heading: Float) -> Float { let look: Float = abs(wrapAngle(-.pi / 2 - heading)); return min(look, 0.55) * (1 - smooth((look - 2) / 0.7)) }
    private static func yaw(_ v: V3, _ a: Float) -> V3 { V3(v.x * cos(a) - v.y * sin(a), v.x * sin(a) + v.y * cos(a), v.z) }
    /// Where the pot is, and where its opening points: on the ground, at his mouth, and then far over his shoulder.
    static func pan(_ s: Supper, _ head: V3, _ aside: Float) -> (at: V3, up: V3) {
        let c: Float = cos(s.tip), n: Float = sin(s.tip), open = V3(-n, 0, c), near = V3(-c, 0, -n), reach: V3 = V3(22, 0, -9) - open * (0.72 * kettle)
        var at: V3 = mix(V3(31, 0, 14.5), head + yaw(reach - near * (0.8 * kettle), 0.6 * aside), s.lift), up: V3 = yaw(open, 0.6 * aside * s.lift)
        if s.toss > 0 { let q: Float = s.toss, a: Float = s.tip + 5 * q, high: Float = 34 * 4 * q * (1 - q) - 25 * q; at += V3(-75 * q, -22 * q, high); up = V3(-sin(a), 0, cos(a)) }
        return (at, up)
    }
    /// Where his hands are on the pot, seen from its middle: at its sides, a little below the handles.
    static func hold(_ up: V3) -> V3 { up * (0.32 * kettle) - V3(0, 0, 0.22 * kettle) }
    /// Smells the soup, lifts the whole pot, drinks it empty and throws it over his shoulder. Then there is not much room left in his vest.
    private static func feast(_ t: Float, _ now: Float, _ aside: Float, _ p: inout Pose, _ m: inout Mood) {
        let s = soup(t), u: Float = fmod(t, meal), smell: Float = during(u, 0.35, 1.15), drink: Float = s.lift * (1 - smooth((u - 4.8) / 0.3)), low: Float = (1 - s.lift) * (1 - smooth((u - 4.7) / 0.2)), fat: Float = s.full, shake: Float = sin(t * 13) * s.pat
        smile(&m)
        m.belly = fat * (1 + 0.05 * shake + 0.05 * s.gulp); m.lidL = 0.95; m.lidR = 0.95; m.browL = 0.6; m.browR = 0.6; m.frownL = -0.4; m.frownR = -0.4
        let dip: Float = 13 * low - 4 * drink - 2 * fat, sink: Float = -8 * low - 2.5 * drink - 1.2 * s.gulp, apart: Float = 1.5 + 2 * fat
        p.hip.x += 1.5 * fat; p.hip.z -= 4 * low; p.chest += V3(10 * low + 1.5 * drink - 2 * fat, 0, 1.5 * drink - 6.5 * low); p.head += V3(dip, 1.5 * sin(t * 5) * smell, sink); p.headPitch = -0.1 * low + 0.34 * drink + 0.03 * fat
        p.hl.y += apart; p.hr.y -= apart; p.squash = -0.03 * s.gulp
        var held = s; held.toss = 0
        let pot = pan(held, p.head, aside), at: V3 = pot.at + hold(pot.up), l0: V3 = p.fl + V3(10, 3, 12) * low, r0: V3 = p.fr + V3(10, -3, 12) * low
        p.fl = mix(l0, at + V3(0, 1.06 * kettle, 0), s.grab); p.fr = mix(r0, at - V3(0, 1.06 * kettle, 0), s.grab); m.gripL = 0.45 + 0.35 * s.grab; m.gripR = m.gripL
        m.open = 0.3 * low * (1 - smell); m.teeth = 2; m.smile = 2; m.smirk = 0.2; m.puff = 0.5 * s.gulp
        if smell > 0.5 || drink > 0.5 { m.lidL = 0; m.lidR = 0; m.arch = 1 }
        if s.toss > 0 && s.toss < 1 {
            let fling: Float = during(u, 4.8, 5.2, 0.15)
            p.fr = mix(p.fr, p.head + V3(3, -24, -3), fling); p.fl = mix(p.fl, p.chest + V3(6, 20, 2), fling); m.gripL = 0.1; m.gripR = 0.1; m.open = 0.35 * fling
        }
        if fat > 0.05 && s.grab < 0.5 {         // both hands on that big round thing
            let tum: V3 = p.hip + V3(17, 0, 10), on: Float = fat * smooth((u - 5.2) / 0.3), l: Float = max(0, shake), r: Float = max(0, -shake)
            p.fl = mix(p.fl, tum + V3(2 * l, 17 + 3 * l, 0), on); p.fr = mix(p.fr, tum + V3(2 * r, -17 - 3 * r, 0), on); m.gripL = 0.15; m.gripR = 0.15
        }
        let wiping = V3(25, -11 + 15 * smooth((u - 5.65) / 0.45), -7)
        p.fr = mix(p.fr, p.head + yaw(wiping, aside), s.wipe); m.gripR += (0.8 - m.gripR) * s.wipe; p.headRoll += 0.08 * s.wipe
        if s.pat > 0.5 { laugh(&m, now, 0.4); p.head.z += abs(sin(t * 13)) * 0.8; p.headRoll += 0.06 * sin(t * 3) }
        guard s.burp > 0 else { return }
        p.fr = mix(p.fr, p.head + yaw(V3(25, -9, -8), aside), s.burp); m.gripR = 0.3; m.lidL = 1; m.lidR = 1; m.eyeL = 1.08; m.eyeR = 1.08; m.iris = 0.8; m.low = 0; m.browL = 1.4; m.browR = 1.4
        m.wide = 3.2; m.open = 0.75 * s.burp; m.teeth = 0; m.smile = 0; m.smirk = 0; m.blush = 1.5; p.head.z += 2 * s.burp
    }

    // ---- the big wooden club: on his shoulder, twice on the ground, and then he leans on it
    static let tip: Float = 70         // from the place where he holds it to its end
    private static func phase(_ u: Float, _ from: Float, _ to: Float) -> Float { smooth((u - from) / (to - from)) }
    /// How far he is with it: up beside his head, on the ground, and upright beside him. He heaves it up three times: for two blows, and to put it back on his shoulder.
    private static func swing(_ u: Float) -> (raise: Float, down: Float, stand: Float) {
        let up: Float = phase(u, 4.15, 4.7) - phase(u, 4.9, 5.03) - phase(u, 3.5, 3.63), rise: Float = phase(u, 5.6, 6.2), last: Float = phase(u, 8.6, 9.1), high: Float = phase(u, 2.5, 3.1) + up + last
        return (clamp01(high - phase(u, 9.1, 9.6)), clamp01(-up - rise), rise - last)
    }
    /// Where his hand is, which way its thick end points, how far his hand slides towards it, and the time since it hit the ground, or below 0.
    static func club(_ t: Float) -> (at: V3, way: V3, slide: Float, hit: Float) {
        let u: Float = fmod(t, 9.8), s = swing(u), last: Float = phase(u, 8.6, 9.1), back: Float = phase(u, 9.1, 9.6), rest: Float = 1 - phase(u, 2.5, 3.1) + back      // rest: how far it lies on his shoulder. It goes there around the back of his head, and never in front of his face
        let first: Float = 132 + 28 * sin(.pi * rest) - 14 * (1 - rest + back), blows: Float = 136 * (phase(u, 4.15, 4.7) - phase(u, 3.5, 3.63) - phase(u, 4.9, 5.03)), a: Float = (first + blows - 72 * phase(u, 5.6, 6.2) + 208 * last + 14 * back) * .pi / 180
        let y: Float = 0.82 * rest - 0.38 * s.raise - 0.75 * sin(.pi * last), c: Float = sqrt(1 - y * y), way = V3(cos(a) * c, y, sin(a) * c)
        var at: V3 = V3(11, -17, 45 + 0.6 * sin(t * 4)) * rest
        at += V3(12, -20, 56) * s.raise; at.y -= 11 * sin(.pi * s.raise); at += V3(17, 0, 30) * s.down; at += V3(14, -28, 57) * s.stand; at.z += 11 * sin(.pi * s.stand)
        return (at, way, 13 * s.stand, u > 3.6 && u < 4.5 ? u - 3.6 : u > 5 && u < 5.9 ? u - 5 : -1)
    }
    private static func smash(_ t: Float, _ now: Float, _ p: inout Pose, _ m: inout Mood) {
        let (at, way, _, hit) = club(t), u: Float = fmod(t, 9.8), s = swing(u), raise: Float = s.raise, down: Float = s.down, stand: Float = s.stand, both: Float = clamp01(raise + down), heavy: Float = sin(t * 9) * raise, wink: Float = during(u, 7.1, 8, 0.15)
        m.frownL = 0.95; m.frownR = 0.95; m.browL = -0.55; m.browR = -0.55; m.lidL = 0.68; m.lidR = 0.68; m.low = 0.2; m.open = 0.32; m.teeth = 3; m.wide = 8.6; m.smile = 2; m.smirk = 0.5; m.blush = 0.9; m.gripR = 1; m.gripL = 0.9; m.palmR = 0.3
        p.fr = at; p.fl = mix(p.chest + V3(3, 14, -14), at - way * 5.5, both); p.headRoll = -0.08 * (1 - both) * (1 - stand)
        p.hl += V3(-1, 4, 0); p.hr += V3(2, -4, 0); p.hip += V3(-raise - down, 1.5 * heavy, -1.5 - 6 * down - 3.5 * raise); p.chest += V3(7 * down - 2 * raise, 2 * heavy - 3 * raise, -1 - 8.5 * down - 3.5 * raise)
        p.head += V3(13 * down - 4 * raise, 3.5 * heavy, -1 - 11 * down - 4.5 * raise); p.headPitch = 0.16 * raise - 0.1 * down; p.rollX = 0.04 * heavy
        if raise > 0.5 {                        // it is a little too heavy for him
            m.lidL = 1; m.lidR = 1; m.low = 0; m.iris = 0.78; m.lookY = 0.6; m.browL = 0.6; m.browR = 0.6; m.frownL = -0.2; m.frownR = -0.2; m.wide = 5.6; m.open = 0.3; m.smile = -0.3; m.teeth = 2
        }
        if down > 0.5 {
            m.open = hit >= 0 ? 0.95 : 0.4; m.wide = 7.4; m.smile = 0.8; m.wind = 0.4
            if hit >= 0 { let q: Float = clamp01(hit / 0.5); p.lift += 9 * sin(q * .pi) * (1 - q); p.squash = -0.09 * (1 - q) }
        }
        guard stand > 0.01 else { return }
        p.hip.y -= 2 * stand; p.chest.y -= 5 * stand; p.head.y -= 7 * stand; p.headRoll -= 0.13 * stand; p.hl = mix(p.hl, V3(4, -13, 3), stand); p.fl = mix(p.fl, V3(5, 13.5, 29), stand); m.palmR -= m.palmR * stand
        if wink > 0.5 { m.lidL = 0; m.arch = 1; m.smirk = 1.1 }
    }

    private static func play(_ toy: Plaything, _ t: Float, _ now: Float, _ aside: Float, _ p: inout Pose, _ m: inout Mood) {
        switch toy {
        case .juice:
            let (sip, _, down) = Plaything.drink(t), sway: Float = sin(t * 2.2)
            sit(&p, &m, now); p.shades = 1; p.head += V3(1.5 - 2 * down, sway, 1.4 * down - 0.6 * sip); p.headPitch = -0.04 + 0.2 * down; p.headRoll = sway * (0.05 + 0.1 * down)
            let glass: V3 = p.chest + V3(14.5, 0, -1 - 5 * down)
            p.fl = glass + V3(-1.5, 5.6, 0); p.fr = glass + V3(-1.5, -5.6, 0); m.gripL = 0.5; m.gripR = 0.5; m.palmL = 0; m.palmR = 0
            m.wide = 2.2 + 4.4 * down; m.smile = 0.2 + 2 * down; m.smirk = 0; m.puff = 0.35 * sip; m.open = 0.45 * during(fmod(t, 8), 5, 6.3); m.teeth = 1; m.browL = 0.5 + 0.8 * down; m.browR = m.browL; m.blush = 1
        case .bored:                            // lies flat on his side, his head on one hand, the elbow far out on the ground, and a blade of grass between his lips. Nothing here, nothing there, and a long sigh
            let u: Float = fmod(t, 9), see: Float = during(u, 0.4, 3) - during(u, 3.4, 5.3), breath: Float = during(u, 5.5, 6.1), slump: Float = during(u, 6.2, 8.4), tap: Float = during(u, 3.2, 5) * abs(sin(t * 8)), b: Float = sin(now * 1.7)
            let trunk: Float = 11.5 + 0.8 * breath + 0.2 * b, high: Float = 34 + 1.2 * breath - 1.5 * slump + 0.3 * b
            p.hip = V3(0, 14, 10.5); p.chest = V3(0, -2.5, trunk); p.head = V3(5, -27, high); p.headRoll = 0.46 + 0.07 * slump; p.headPitch = -0.02 + 0.08 * breath - 0.06 * slump; p.fr = V3(13, -42, 18.5); m.gripR = 0.35; m.tipR = 1; m.palmR = 0.2
            p.hl = V3(5, 35, 8 + 2.5 * tap); p.hr = V3(7, 38, 3.5); p.fl = V3(5, 16, 23); m.gripL = 0.35; m.palmL = -0.3; m.stalk = 1
            m.lidL = 0.36 - 0.10 * slump + 0.2 * breath; m.lidR = m.lidL - 0.05; m.arch = 0; m.lookX = 0.15 + see * 0.75; m.lookY = -0.05 - 0.35 * slump; m.low = 0.02; m.smile = -0.9 - 0.8 * slump; m.wide = 3.9; m.smirk = -0.4; m.shift = 0.5; m.open = 0; m.teeth = 0
            m.browL = -0.2; m.browR = -0.7; m.frownL = -0.5 - 0.5 * slump; m.frownR = 0.1 - 0.7 * slump; m.blush = 0.5; m.wind = 0.02
        case .spear:                            // twirls it, thrusts three times until the tip burns, and then stands there like a hero, until he has to wink
            let (at, way, hot) = spear(t), u: Float = fmod(t, 9.6), twirl: Float = 1 - smooth((u - 2.9) / 0.3), hero: Float = smooth((u - 6) / 0.4), hit: Float = hot * (1 - hero), wink: Float = during(u, 8, 9.1, 0.15)
            let front: Float = 4 + twirl - 17 * hero, rear: Float = 11 - 6 * twirl - 24 * hero
            m.gripL = 1; m.gripR = 1; m.scarf = 1 - twirl * 0.6; p.fr = at + way * front; p.fl = at - way * rear; m.palmL = 0.3; m.palmR = 0.3
            p.hl = mix(V3(-3, 15, 3), p.hl, twirl); p.hr = mix(V3(5, -15, 3), p.hr, twirl); p.hip = mix(V3(-2, -3 * hit, 19), p.hip, twirl); p.chest = mix(V3(1, -7 * hit, 35.5), p.chest, twirl); p.head = mix(V3(3, -8 * hit, 68.5), p.head, twirl); p.rollX = 0.08 * hit
            m.frownL = 0.8 * (1 - wink); m.frownR = m.frownL; m.browL = -0.6 + 1.4 * wink; m.browR = m.browL; m.lidL = 0.6; m.lidR = 0.6; m.low = 0.15; m.smile = 0.6 + 1.4 * twirl - 1.1 * hero * (1 - wink) + wink; m.open = 0.7 * hit + 0.15 * twirl; m.teeth = 2; m.wide = 5.6; m.wind = 0.15 + 0.3 * hit
            if wink > 0.5 { m.lidL = 0; m.arch = 1; m.smirk = 1.2 }
            p.headRoll = 0.12 * wink
        case .opera: opera(t, &p, &m)
        case .pee: peeing(t, &p, &m)
        case .soup: feast(t, now, aside, &p, &m)
        case .club: smash(t, now, &p, &m)
        case .pig:                              // rides on the flying pig, one arm in the air. It is a very bumpy ride, so the pig gets a pat at the end
            let (hop, _, tilt, glad) = ride(t), up: Float = 1 - glad, pat: Float = 47.5 + 2.2 * sin(t * 9), high: Float = 77 + 3 * sin(t * 8)
            p.lift = 9 + hop; p.rollX = tilt; p.hip = V3(-6, 0, 42); p.chest = V3(-4 + 4 * glad, 0, 58.8); p.head = V3(-2 + 9 * glad, 30 * tilt, 91.5 - 2 * glad); p.headRoll = -tilt * 0.6; p.hl = V3(10, 22, 17); p.hr = V3(10, -22, 17); m.kneeL = 0.6; m.kneeR = 0.6; m.flat = 1
            p.fr = mix(V3(14, -7, pat), V3(-6, -22, high), up); p.fl = mix(V3(4, 17, 45), V3(9, 7, 46), up); m.gripL = 0.8; m.gripR = 0.1; m.tipR = up; m.palmR = 1.2 * up; m.scarf = up
            if glad > 0.5 { m.lidL = 0.8; m.lidR = 0.8; m.smile = 2; m.lookY = -0.7; p.headPitch = -0.12; m.blush = 1.3; m.browL = 0.5; m.browR = 0.5; m.open = 0.42; m.wide = 10; m.teeth = 3 } else {
                laugh(&m, now, 0.6)
                if hop > 7 { m.lidL = 1; m.lidR = 1; m.eyeL = 1.1; m.eyeR = 1.1; m.low = 0 }
            }
            m.wind = 0.35 * up + 0.1
        default: shuttlecock(t + lead, now, &p, &m)
        }
    }
    private static func shuttlecock(_ t: Float, _ now: Float, _ p: inout Pose, _ m: inout Mood) {
        let (at, _, foot, q) = kick(t), s: Float = fmod(t, round) - 5 * beat, high = s > 0.25 && s < 1.5, landed = s >= 1.5 && s < 3.4
        var hit: Float = landed || high ? 0 : smooth(max(1 - q / 0.22, (q - 0.72) / 0.28)), next = q > 0.5 ? (s >= 3.4 ? 0 : 1 - foot) : foot
        if s >= 0 && s < 0.25 { next = 1; hit = smooth(1 - s / 0.25) }
        let y: Float = next == 0 ? -1 : 1
        p.hip += V3(-1.5, -2.5 * y * hit, -0.5); p.chest += V3(-3 * hit, -3 * y * hit, 0); p.head += V3(-2 * hit, -3.5 * y * hit, 0); p.lift = 1 + 2.5 * hit; p.fl = V3(2, 23, 40 + 5 * hit); p.fr = V3(2, -23, 40 + 5 * hit); m.gripL = 0.1; m.gripR = 0.1
        let leg = V3(14, 3.5 * y, 20)
        if y > 0 { p.hl = mix(p.hl, leg, hit); m.kneeL = hit } else { p.hr = mix(p.hr, leg, hit); m.kneeR = hit }
        p.headPitch = limit((at.z - 70) * 0.006, -0.12, 0.34); m.lookY = limit((at.z - 62) / 40, -1, 1); m.lookX = -0.1 * at.y; m.lidL = 0.85; m.lidR = 0.85; m.smile = 1.9; m.open = 0.3 + 0.2 * hit; m.teeth = 1; m.browL = 0.7; m.browR = 0.7; m.wind = 0.1 + 0.1 * hit
        if high { p.fr = p.head + V3(15, -12, -3); m.gripR = 0; m.palmR = 1.3; p.headPitch = 0.34; m.lookY = 1; m.open = 0.35 }       // where did it go?
        if landed {
            let k: Float = smooth((s - 1.5) / 0.15), early = s < 2.5
            p.squash = -0.06 * (1 - smooth((s - 1.5) / 0.3)); p.headPitch = 0.05; m.lookX = 0; m.lookY = 1; m.cross = 0.8 * k; m.lidL = 1; m.lidR = 1; m.wide = 3.4; m.open = early ? 0.3 : 0.12; m.smile = early ? 0 : 2; m.browL = 1.5; m.browR = 1.5; p.headRoll = 0.06 * sin(t * 4)
            if !early { m.cross = 0; laugh(&m, now, 0.4) }
        }
    }

    // ---- his treat: three candied haws on a stick
    /// Where the stick is: it falls from the sky, he catches it, and then it stays in his right hand.
    static func haws(_ t: Float, _ p: Pose) -> (at: V3, up: V3) {
        let hand: V3 = p.fr + V3(2, 1, 1.5)
        guard t < 0.95 else { return (hand, simd_normalize(V3(0.12, 0.30, 1))) }
        let fall: Float = clamp01(t / 0.95), spin: Float = (1 - fall) * 9
        return (hand + V3(0, 0, 130 * (1 - fall * fall)), V3(0, sin(spin), cos(spin)))
    }
    private static func dine(_ p: inout Pose, _ m: inout Mood, _ t: Float) {
        let (bite, left) = Plaything.eat(t), chew: Float = sin(t * 17), full: Float = during(t, 4.3, 5.4), up: Float = 1 - smooth((t - 0.85) / 0.2)
        if t < 1.35 {
            p.fr = p.chest + V3(17, -9, 6 - 4 * smooth((t - 0.95) / 0.2)); p.fl = p.chest + V3(15, 9, -3); p.headPitch = 0.3 * up; m.lookY = up; m.lidL = 0.95; m.lidR = 0.95; m.open = 0.55; m.smile = 2; m.teeth = 1; m.browL = 1.3; m.browR = 1.3; m.gripR = t < 0.93 ? 0 : 0.95; m.gripL = 0; p.squash = -0.06 * during(t, 0.95, 1.1, 0.1)
            return
        }
        let nod: Float = -1.2 * bite + 0.5 * chew * (bite + full), shut = full > 0.5 || t > 2.4 && bite < 0.3 && left > 0.02
        p.fr = p.chest + V3(14, -6, 2.5); p.fl = p.chest + V3(9, 8, -11); m.gripR = 0.95; m.gripL = 0.4; p.headRoll = 0.05 * sin(t * 1.9) + 0.1 * full; p.head += V3(1.5 * bite, -1.2 * bite, nod)
        m.open = 0.62 * bite * bite + 0.05 * full; m.teeth = 2; m.wide = 5.2; m.smile = 1.2 + 1.2 * full; m.puff = 0.45 * clamp01((t - 2.3) * 3) * (1 - full) * (0.7 + 0.3 * chew); m.blush = 1 + 0.6 * full
        m.browL = 0.6; m.browR = 0.6; m.lidL = shut ? 0 : 0.85; m.lidR = m.lidL; m.arch = 1; m.low = 0.15
        if full > 0 { p.fr = mix(p.fr, V3(9, -15, 58), full); p.fl = mix(p.fl, V3(9, 15, 58), full); m.gripL = 0.9; p.lift += 4 * full * abs(sin(t * 7)); if full > 0.5 { laugh(&m, t, 0.45) } else { m.open = 0.45 * full } }
    }
}
