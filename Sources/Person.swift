import Foundation
import simd

/// What the shader needs to know about a person. The same fields as in Renderer.swift. Windows calls it Look, but here that is the design of the settings.
struct Figure {
    var view = SIMD4<Float>(), headC = SIMD4<Float>(), headF = SIMD4<Float>(), headL = SIMD4<Float>(), headU = SIMD4<Float>()
    var bodyC = SIMD4<Float>(), bodyF = SIMD4<Float>(), bodyL = SIMD4<Float>(), bodyU = SIMD4<Float>()
    var skin = SIMD4<Float>(), hair = SIMD4<Float>(), iris = SIMD4<Float>(), vest = SIMD4<Float>(), cloth = SIMD4<Float>(), sash = SIMD4<Float>(), gold = SIMD4<Float>(), edge = SIMD4<Float>()
    var eyes = SIMD4<Float>(), lids = SIMD4<Float>(), gaze = SIMD4<Float>(), brows = SIMD4<Float>(), mouth = SIMD4<Float>(), lips = SIMD4<Float>(), extra = SIMD4<Float>()
    var ring = SIMD4<Float>(), ringA = SIMD4<Float>(), ringB = SIMD4<Float>(), wheel = SIMD4<Float>(), wheelA = SIMD4<Float>(), wheelB = SIMD4<Float>(), wind = SIMD4<Float>()
}

/// What only a person has: a face that shows a mood, hands, and two burning wheels to fly on. Plain floats only, so the springs can walk over the memory.
struct Mood {
    // Eyes: their size, how far the lids are open, the lower lid pushed up by a smile, the curve of a closed eye (1 = laughing, -1 = asleep), angry (+) or sad (-) lids, where they look, and the big round ones he has when he holds his breath or feels shy
    var eyeL: Float = 1, eyeR: Float = 1, iris: Float = 0.95, lidL: Float = 0.92, lidR: Float = 0.92, low: Float = 0.02, arch: Float = 1, slant: Float = 0, lookX: Float = 0, lookY: Float = 0, cross: Float = 0, stare: Float = 0
    var browL: Float = 0, browR: Float = 0, frownL: Float = 0, frownR: Float = 0      // brows: how high, and angry (+) or sad (-)
    // Mouth: half its width, its curve, how far it is open, aside, one corner up, 1 = a few teeth, 2 = all of them, 3 = small pointed ones and 4 = round ones; and full cheeks
    var wide: Float = 5.6, smile: Float = 1.3, open: Float = 0, shift: Float = 0, smirk: Float = 0.25, teeth: Float = 0, tongue: Float = 0, puff: Float = 0, blush: Float = 0.8, tears: Float = 0, dizzy: Float = 0
    // Hands: 0 = open, 1 = a fist, one finger that points, how far the palm is turned away from the body, and 1 = the fingers go straight up. Knees: 0 = in front, 1 = to the side
    var gripL: Float = 0.45, gripR: Float = 0.45, pointL: Float = 0, pointR: Float = 0, palmL: Float = 0, palmR: Float = 0, tipL: Float = 0, tipR: Float = 0, kneeL: Float = 0, kneeR: Float = 0
    var wheel: Float = 1, flat: Float = 0, scarf: Float = 0, stalk: Float = 0, belly: Float = 0      // the size of his wheels, whether they stand under his feet (0) or lie flat below him (1), his long red silk behind him, a blade of grass between his lips, and how round his stomach is after a whole pot of soup
    var wind: Float = 0.1, fire: Float = 1, heart: Float = 0, silk: Float = 0      // how far everything loose trails behind, how high the flames are, a heart between the hands, and his red ribbon around the pointer

    static var still: Mood { var m = Mood(); withUnsafeMutableBytes(of: &m) { for i in $0.indices { $0[i] = 0 } }; return m }

    /// Every part of a mood follows its goal on a spring of its own, like the joints of a pose.
    static func spring(_ a: inout Mood, _ v: inout Mood, _ goal: Mood, _ rate: Float, _ dt: Float) {
        let steps = max(1, Int((dt * 240).rounded(.up))), h: Float = dt / Float(steps)
        withUnsafeMutableBytes(of: &a) { ap in withUnsafeMutableBytes(of: &v) { vp in withUnsafeBytes(of: goal) { gp in
            let x = ap.bindMemory(to: Float.self), u = vp.bindMemory(to: Float.self), g = gp.bindMemory(to: Float.self)
            for i in 0..<x.count {
                let w: Float = i == x.count - 4 ? rate * 0.35 : rate, pull: Float = w * w * h, brake: Float = 1 + 1.6 * w * h      // the wind takes its time
                for _ in 0..<steps { u[i] = (u[i] + pull * (g[i] - x[i])) / brake; x[i] += u[i] * h }
            }
        } } }
    }
}

/// Something a person holds or plays with: what it is, for how long already, and its size while it appears.
struct Prop { var what = Plaything.none, t: Float = 0, show: Float = 0, fed = false }

enum Stuff: Float { case skin = 0, hair, vest, cloth, sash, gold, red, face, paint }

private let camS: Float = 0.42, camC: Float = 0.9075, pivot: Float = 30      // the camera is the same as for animals
private let ribbon: Float = 3                                               // the kind of a shape that is flat, like cloth

private extension SIMD3 where Scalar == Float {
    var unit: V3 { self * (1 / simd_length(self)) }
}
/// Square to `axis`, and flat on the screen.
private func across(_ axis: V3) -> V3 {
    let n: Float = sqrt(axis.x * axis.x + axis.y * axis.y)
    return n < 1e-3 ? V3(1, 0, 0) : V3(-axis.y / n, axis.x / n, 0)
}
/// What is left of `v` when everything along `d` is taken away.
private func beside(_ v: V3, _ d: V3) -> V3 { v - d * simd_dot(v, d) }
/// The middle joint of an arm or a leg: `n` long from both ends, and pointing towards `way`.
private func joint(_ a: V3, _ b: V3, _ n: Float, _ way: V3) -> V3 {
    var d: V3 = b - a
    let l: Float = max(simd_length(d), 0.01); d *= 1 / l
    let side: V3 = beside(way, d), h: Float = n * n - l * l / 4, out: Float = h > 0 ? sqrt(h) : 0
    return mix(a, b, 0.5) + side * (out / max(simd_length(side), 0.01))
}

/// Builds a person out of cones, balls and hoops, in the way buildRig builds an animal. x: forward, y: left, z: up from the wheels. The head is made in the picture itself: right, up, and towards the viewer.
final class Person {
    private var o = RigFrame(), shape: Float = 0, ink = V3()
    private var C = V3(), F = V3(), L = V3(), U = V3()
    private let p: Pose, m: Mood, s: Style, hs: Float, time: Float
    private let ch: Float, sh: Float, cx: Float, sx: Float, cy: Float, sy: Float

    private init(_ pose: Pose, _ mood: Mood, _ style: Style, _ heading: Float, _ now: Float) {
        p = pose; m = mood; s = style; hs = style.head; time = now
        ch = cos(heading); sh = sin(heading); cx = cos(pose.rollX); sx = sin(pose.rollX); cy = cos(pose.rollY); sy = sin(pose.rollY)
        o.person = true
    }
    private func rot(_ v: V3) -> V3 {
        let a = V3(v.x * cy + v.z * sy, v.y, -v.x * sy + v.z * cy)
        return V3(a.x, a.y * cx - a.z * sx, a.y * sx + a.z * cx)
    }
    private func turn(_ v: V3) -> V3 { V3(v.x * ch - v.y * sh, v.x * sh + v.y * ch, v.z) }
    /// A place on the body, as it is seen on the screen.
    private func see(_ at: V3) -> V3 {
        var q = at; q.z -= pivot; q = rot(q); q.z += pivot
        q.x *= 1 - p.squash * 0.5; q.y *= 1 - p.squash * 0.5; q.z = q.z * (1 + p.squash) + p.lift
        return ground(q)
    }
    /// A place that stays where it is when the body turns over, such as the ground.
    private func ground(_ at: V3) -> V3 {
        let q = turn(at)
        return V3(q.x + originU.x, q.y * camS + q.z * camC + originU.y, -q.y * camC + q.z * camS)
    }
    private func way(_ v: V3) -> V3 { let d = turn(rot(v)); return V3(d.x, d.y * camS + d.z * camC, -d.y * camC + d.z * camS) }
    /// Stickers show the face: the head is seen straight on, not from above.
    private func level(_ v: V3) -> V3 { let d = turn(rot(v)); return V3(d.x, d.z, -d.y) }
    private func H(_ f: Float, _ l: Float, _ u: Float) -> V3 { let at: V3 = F * f + L * l + U * u; return C + at * hs }

    // ---- shapes, already in the picture. Shapes that follow each other melt together, until next() begins a new one.
    private func next() { shape += 1 }
    private func cone(_ a: V3, _ ra: Float, _ b: V3, _ rb: Float, _ what: Stuff, soft: Float = 0, kind: Float = 0, cut: Float = 0) {
        o.prims.append(Prim(a: SIMD4(a, ra), b: SIMD4(b, rb), sh: SIMD4(0, ink.x, ink.y, ink.z), up: SIMD4(0, 0, 0, soft), info: SIMD4(what.rawValue, kind, cut, shape)))
    }
    private func ball(_ c: V3, _ x: V3, _ y: V3, _ z: Float, _ what: Stuff, soft: Float = 0, kind: Float = 0, cut: Float = 0) {
        let size: Float = cbrt(simd_length(x) * simd_length(y) * z)
        o.prims.append(Prim(a: SIMD4(c, z), b: SIMD4(x, -1), sh: SIMD4(size, ink.x, ink.y, ink.z), up: SIMD4(y, soft), info: SIMD4(what.rawValue, kind, cut, shape)))
    }
    private func ball(_ c: V3, _ r: Float, _ what: Stuff, soft: Float = 0, kind: Float = 0) { ball(c, V3(r, 0, 0), V3(0, r, 0), r, what, soft: soft, kind: kind) }
    private func hoop(_ c: V3, _ around: V3, _ r: Float, _ tube: Float, _ what: Stuff, soft: Float = 0, kind: Float = 0) {
        let axis: V3 = around.unit, a: V3 = across(axis), b: V3 = simd_cross(axis, a)
        o.prims.append(Prim(a: SIMD4(c, tube), b: SIMD4(a * r, -2), sh: SIMD4(0, ink.x, ink.y, ink.z), up: SIMD4(b * r, soft), info: SIMD4(what.rawValue, kind, 0, shape)))
    }
    /// The colour of everything that is made of paint from now on.
    private func dip(_ hex: String) { let c = NSColorCache.rgba(hex); ink = V3(c.x, c.y, c.z) }

    /// `spinner`: how far around the brightest spark is while the computer is busy, or below 0.
    static func build(_ pose: Pose, _ mood: Mood, style: Style, heading: Float, spinner: Float = -1, time: Float = 0, shadow: Float = 1, prop: Prop = Prop()) -> RigFrame {
        Person(pose, mood, style, heading, time).run(spinner, shadow, prop)
    }

    /// Where a place on his body is in the picture, for the tests.
    static func spot(_ pose: Pose, _ s: Style, _ heading: Float, _ at: V3) -> V3 { Person(pose, Mood(), s, heading, 0).see(at) }
    /// One of his things on its own, in the middle of a square of 38. Everything that isn't a toy is his treat.
    static func alone(_ what: Plaything, _ s: Style) -> RigFrame {
        let w = Person(Moves.stand, Mood(), s, -.pi / 2, 0), mid = V3(19, 19, 0)
        switch what {
        case .shuttlecock:
            let up: V3 = V3(0.45, 1, 0.25).unit, foot: V3 = mid - up * 9.5 - V3(1.5, 0, 0)
            w.shuttlecock(foot, up, 1.6)
        case .juice:
            let up: V3 = V3(0, 1, 0.34).unit, low: V3 = mid - up * 12.5 - V3(1, 0, 0), top: V3 = mid + up * 5 - V3(1, 0, 0), tip: V3 = mid + up * 15 + V3(5.5, 0, 0)
            w.glass(low, top, 0.9, tip, 1.35)
        case .spear:
            let up: V3 = V3(0.72, 1, 0.1).unit
            w.spear(mid - up * 2, up, 0.5, 0)
        case .pee: w.pot(mid + V3(0, -13.5, 0), V3(0.6, 0.8, 0), 0.92, 0)
        case .pig: w.pig(mid + V3(0, -9.2, 0), 0.5, 0.4, 0, 0)
        case .soup: w.pan(mid - V3(0, 1, 0), V3(0, 0.80, 0.60), V3(1, 0, 0), 0.63, 1)
        case .club:
            let up: V3 = V3(0.70, 0.71, 0.05).unit
            w.club(mid - up * 13.8, up, 0.49)
        default:
            let up: V3 = V3(0.62, 1, 0.2).unit
            w.skewer(mid - up * 11.5, up, 3, 1.2)
        }
        var k = Figure()
        k.headC = SIMD4(mid, 1); k.headF = SIMD4(0, 0, 1, 0); k.headL = SIMD4(1, 0, 0, 0); k.headU = SIMD4(0, 1, 0, 0)
        k.bodyC = k.headC; k.bodyF = k.headF; k.bodyL = k.headL; k.bodyU = k.headU
        k.gold = NSColorCache.rgba("E3A32B"); k.edge = SIMD4(1, 1, 1, 1.5); k.extra.z = -1
        w.o.look = k; return w.o
    }

    private func run(_ spinner: Float, _ shadow: Float, _ prop: Prop) -> RigFrame {
        let cyaw: Float = cos(p.headYaw), syaw: Float = sin(p.headYaw), cp: Float = cos(p.headPitch), sp: Float = sin(p.headPitch), cr: Float = cos(p.headRoll), sr: Float = sin(p.headRoll)
        let f = V3(cyaw * cp, syaw * cp, sp), l0 = V3(-syaw, cyaw, 0), u0: V3 = simd_cross(f, l0)
        F = level(f); L = level(l0 * cr + u0 * sr); U = level(u0 * cr - l0 * sr); C = see(p.head)
        body(); head(); wear(); hold(prop); wheels(); sparks(spinner)

        var k = o.look
        let blink: Float = p.eyeOpen
        k.view.w = time; k.headC = SIMD4(C, hs); k.headF = SIMD4(F, clamp01(m.stare)); k.headL = SIMD4(L, 0); k.headU = SIMD4(U, 0)
        k.skin = NSColorCache.rgba(s.fur); k.hair = NSColorCache.rgba(s.fur2); k.iris = NSColorCache.rgba(s.eye)
        k.vest = NSColorCache.rgba(s.vest); k.cloth = NSColorCache.rgba(s.trousers); k.sash = NSColorCache.rgba(s.sash)
        k.gold = NSColorCache.rgba("E3A32B"); k.edge = NSColorCache.rgba(s.outline); k.edge.w = 3.4 * s.outlineWidth
        k.eyes = SIMD4(m.eyeL * s.eyeSize, m.eyeR * s.eyeSize, m.iris * s.pupilSize / 0.68, clamp01(m.dizzy))
        k.lids = SIMD4(clamp01(m.lidL * blink), clamp01(m.lidR * blink), m.low, m.arch)
        k.gaze = SIMD4(m.lookX, m.lookY, m.cross, m.slant); k.brows = SIMD4(m.browL, m.browR, m.frownL, m.frownR)
        k.mouth = SIMD4(max(m.wide, 0.8), m.smile, max(m.open, 0), m.shift); k.lips = SIMD4(m.teeth, clamp01(m.tongue), m.puff, m.smirk)
        k.extra = SIMD4(max(m.blush, 0), clamp01(m.tears), spinner, 0.17 * shadow)
        let axis: V3 = way(V3(0, 0, 1))
        let ux: Float = -ch * m.wind + axis.x * 0.5, uy: Float = 1 - sh * camS * m.wind, n: Float = max(sqrt(ux * ux + uy * uy), 0.01)
        k.wind = SIMD4(ux / n, uy / n, originU.x, originU.y)
        o.look = k

        o.head = V2(C.x, C.y); o.earTop = V2(C.x, max(H(0, 19, 30).y, H(0, -19, 30).y))
        o.nose = flat(H(19, 0, -11.5)); o.mouth = flat(H(17.5, 0, -17))
        let hand: V3 = p.fl.x > p.fr.x + 5 ? p.fl : p.fr.x > p.fl.x + 5 ? p.fr : mix(p.fl, p.fr, 0.5)
        o.paw = flat(see(hand))                 // the hand that is in front
        o.bones.append([flat(see(p.hip)), flat(see(p.chest)), flat(C)])
        for (a, b) in [(p.chest, p.fl), (p.chest, p.fr), (p.hip, p.hl), (p.hip, p.hr)] { o.bones.append([flat(see(a)), flat(see(b))]) }
        return o
    }
    private func flat(_ v: V3) -> V2 { V2(v.x, v.y) }

    /// The computer is busy: a ring of sparks goes round above his head.
    private func sparks(_ spinner: Float) {
        guard spinner >= 0 else { return }
        let at: V3 = C + V3(0, 41 * hs, 0)
        for i in 0..<8 {
            let q: Float = Float(i) / 8, left: Float = 1 - frac(spinner - q), k: Float = left * left, a: Float = q * 2 * .pi
            dip(k > 0.5 ? "FFD23E" : k > 0.15 ? "FF9A1F" : "E8532B"); next(); ball(at + V3(sin(a), cos(a), 0) * 7, 1.1 + 1.3 * k, .paint, kind: 1)
        }
    }

    /// The Wind Fire Wheels: one stands under each foot, and stays low when he lifts it. When he sits down, they go flat and shrink away. They always turn a little towards us, so that they look like wheels from every side, and they are always behind him: `back` is far enough away for that. Gold of kind 1 tells the shader what a wheel is.
    private func wheels() {
        let lie: Float = clamp01(m.flat), size: Float = clamp01(m.wheel), r: Float = (7.6 + 2.6 * lie) * size
        guard size >= 0.05 else { return }
        let feet: V3 = mix(p.hl, p.hr, 0.5), along = V3(feet.x - p.chest.x, feet.y - p.chest.y, 0), down: Float = smooth((simd_length(along) - 14) / 8), mid = V3((feet.x + p.chest.x) / 2, (feet.y + p.chest.y) / 2, -0.8)
        for y in [Float(1), -1] {
            let foot: V3 = y > 0 ? p.hl : p.hr, up = V3(foot.x, foot.y, min(foot.z, 5) - 6 - r), beside: V3 = mix(V3(0, 10.4 * y, 0), along * (-0.42 * y), down), at: V3 = see(mix(up, mid + beside, lie))
            let side: V3 = way(V3(0, y, 0)), z: Float = sqrt(side.z * side.z + 0.3), stand: V3 = V3(side.x, -0.46 * z, z).unit, axis: V3 = mix(stand, way(V3(0, 0, 1)), lie).unit
            let a: V3 = across(axis) * r, b: V3 = simd_cross(axis, a), turn: Float = frac(time * 0.55 + (y > 0 ? 0 : 0.4))
            let back: V3 = at - V3(0, 0, 60)
            next(); hoop(back, axis, r, 0.95 * size, .gold, kind: 1)
            for i in 0..<4 { let q: Float = (turn * -y + Float(i) / 4) * 2 * .pi; ball(back + a * cos(q) + b * sin(q), 1.75 * size, .gold, soft: 1.6, kind: 1) }
            let ring = SIMD4<Float>(at.x, at.y, lie, max(m.fire, 0) * size), ra = SIMD4<Float>(a, turn), rb = SIMD4<Float>(b, 0)
            if y > 0 { o.look.ring = ring; o.look.ringA = ra; o.look.ringB = rb } else { o.look.wheel = ring; o.look.wheelA = ra; o.look.wheelB = rb }
        }
    }

    private func body() {
        let axis: V3 = (p.chest - p.hip).unit, front: V3 = beside(V3(1, 0, 0.001), axis).unit, left: V3 = simd_cross(axis, front), w: Float = s.chub
        func at(_ from: V3, _ f: Float, _ l: Float, _ u: Float) -> V3 { let d: V3 = front * f + left * l; return from + d + axis * u }
        let fv: V3 = way(front), lv: V3 = way(left), uv: V3 = way(axis)
        let fat: Float = max(0, min(1.2, m.belly))
        o.look.bodyC = SIMD4(see(at(p.hip, 0, 0, 6)), 1 + fat); o.look.bodyF = SIMD4(fv, 0); o.look.bodyL = SIMD4(lv, 0); o.look.bodyU = SIMD4(uv, 0)

        let flatOut: Float = clamp01((0.6 - abs(axis.z)) * 3), side: Float = left.z > 0 ? 1 : -1       // lying on his side, and which side is up
        // Legs: baggy trousers, gathered above bare feet
        next(); ball(see(at(p.hip, 2.5 * fat, 0, 0)), fv * (9.2 * w + 6 * fat), lv * (10.4 * w + 5 * fat), 7.6 + fat, .cloth)
        var shins: [V3] = []
        for y in [Float(1), -1] {
            let foot: V3 = y > 0 ? p.hl : p.hr, root: V3 = at(p.hip, 0, 5 * y, -1), open: Float = y > 0 ? m.kneeL : m.kneeR
            let bent: V3 = mix(V3(1, 0.5 * y, 0.1), V3(0.15, y, 0.25), open), aside: V3 = V3(0.4, 0, y == side ? 0.8 : 0) * flatOut, knee: V3 = joint(root, foot, 12, bent + aside) + V3(0, 0, 1.5), shin: V3 = (foot - knee).unit
            cone(see(root), 7 * w, see(knee), 6.7 * w, .cloth, soft: 6); cone(see(knee), 6.7 * w, see(foot - shin * 5.5), 3.6, .cloth, soft: 6, kind: 1)
            shins.append(shin)
        }
        for y in [Float(1), -1] {
            let foot: V3 = y > 0 ? p.hl : p.hr, shin: V3 = shins[y > 0 ? 0 : 1], air: Float = max(clamp01((foot.z - 5) / 6), flatOut)
            let down: V3 = mix(V3(0, 0, -1), shin, air).unit, toes: V3 = beside(V3(1, 0.14 * y, 0.35 * air), down).unit, wide: V3 = simd_cross(down, toes)
            next(); hoop(see(foot - down * 3.4), way(down), 2.5, 1.2, .red)
            next(); cone(see(foot - down * 3), 2.4, see(foot + down * 0.8), 2.5, .skin)
            ball(see(foot + toes * 3 + down), way(toes) * 5.4, way(wide) * -3, 2.3, .skin, soft: 3, kind: 2)
        }

        // Tummy, vest and sash
        next(); ball(see(at(p.chest, -0.4, 0, 0)), fv * 7.2, lv * 9, 8.6, .skin); ball(see(at(p.hip, 0.8 + 6.5 * fat, 0, 6.5 + 0.5 * fat)), fv * (7.8 * w + 9.5 * fat), lv * (8.8 * w + 7.5 * fat), 8.5 + 6 * fat, .skin, soft: 8)
        next(); ball(see(at(p.hip, -0.3, 0, 13.5)), fv * (9.4 * w + 7.5 * fat), lv * (10.6 * w + 9 * fat), 15.5 + fat, .vest, cut: 1)
        next(); hoop(see(at(p.hip, 4 * fat, 0, 5.2 - 5 * fat)), (uv + fv * (0.22 * fat)).unit, 9.3 * w + 8.5 * fat, 1.7, .sash)
        let knot: V3 = at(p.hip, 10.4 * w + 12.5 * fat, 0, 4.6 - 9.5 * fat)
        next(); for y in [Float(1), -1] { let end: V3 = knot + left * (4.6 * y) + axis * 0.8; cone(see(knot), 1.5, see(end), 2.1, .sash, soft: 1.5) }
        ball(see(knot), fv * 2, lv * 2.1, 1.9, .sash, soft: 1.5)
        for y in [Float(1), -1] { let from: V3 = knot + left * (0.8 * y) - axis * 0.5; strand(see(from), way(left * (0.5 * y) - axis), 12.5, 1.8, .sash, loose: 0.6) }

        // Arms
        var armL = V3(), armR = V3(), wayL = V3(), wayR = V3()
        for y in [Float(1), -1] {
            let hand: V3 = y > 0 ? p.fl : p.fr, from: V3 = at(p.chest, -0.3, 8.2 * y, 3), high: Float = hand.z - from.z, over: Float = max(smooth((high - 14) / 12), min(fat, 1)) * (1 - flatOut)
            let pull: V3 = left * (3 * y) + front * 2, root: V3 = from + pull * (over * smooth((high - 10) / 16)), far: Float = simd_length(hand - root), big: Float = 1 + 0.2 * clamp01((far - 22) / 16) * (1 - flatOut), wrist: Float = 0.25 + 0.75 * big      // a hand that is far up pulls the shoulder out of the vest. An arm that reaches far is only a little thicker, so that it still fits the other one
            let outward: V3 = mix(V3(-0.5, 0.8 * y, -0.6), V3(0.5, y, 0.1), over), bent: V3 = joint(root, hand, max(9.6, 0.55 * over * far), outward), low = V3(hand.x + 2.5 * axis.x - 6 * front.x, hand.y + 2.5 * axis.y - 6 * front.y, 3), elbow: V3 = mix(bent, low, y == side ? 0 : flatOut), dir: V3 = (hand - elbow).unit
            next(); cone(see(root), 3.4 * big, see(elbow), 2.8 * big, .skin); cone(see(elbow), 2.8 * big, see(hand), 2.1 * wrist, .skin, soft: 3 * big)
            if y > 0 { armL = mix(elbow, hand, 0.3); wayL = dir } else { armR = mix(elbow, hand, 0.3); wayR = dir }
            let up: Float = clamp01(y > 0 ? m.tipL : m.tipR), along: V3 = mix(dir, V3(0.12, 0, 1), up).unit
            if y > 0 { self.hand(hand, along, y, m.gripL, m.pointL, m.palmL, wrist) } else { self.hand(hand, along, y, m.gripR, m.pointR, m.palmR, wrist) }
            next(); hoop(see(hand - dir * wrist), way(dir), 2.5 * wrist, 0.85 * wrist, .gold)
        }

        // Neck, with his ring around it: a thin one, or the Qiankun Ring, which is thicker, wider and full of light
        next(); cone(see(at(p.chest, -0.4, 0, 6)), 4.2, C + U * (-17 * hs), 4.2, .skin)
        if s.accessory == .ring {
            let mid: V3 = see(at(p.chest, 1.9, 0, 6.8)), up: V3 = (uv * 0.87 + fv * 0.50).unit, a: V3 = across(up), b: V3 = simd_cross(up, a), glow: Float = 0.5 + 0.5 * sin(time * 3), r: Float = 8.6
            next(); hoop(mid, up, r, 1.55, .gold); dip(glow > 0.5 ? "FFE27A" : "FFD455"); next(); hoop(mid + up * 1.1, up, r + 0.45, 0.5 + 0.15 * glow, .paint, kind: 7)
            dip("D8342C")
            for i in 0..<6 { let q: Float = Float(i) * .pi / 3 + 0.5, out: V3 = a * cos(q) + b * sin(q); next(); ball(mid + out * (r + 1.0) + up * 0.3, 0.85, .paint, kind: 1) }
        } else {
            let around: V3 = uv * 0.93 + fv * 0.36
            next(); hoop(see(at(p.chest, 0.9, 0, 8.2)), around, 6.7, 1.15, .gold)
        }
        if s.accessory == .silk { huntian(armL, wayL, armR, wayR); return }
        guard m.scarf > 0.05 else { return }        // a red scarf: around his neck, and both ends fly far behind him
        let k: Float = clamp01(m.scarf), back = V3(-ch, -sh * camS, 0.3 * sh), loop: V3 = uv * 0.96 + fv * 0.26
        next(); hoop(see(at(p.chest, 0.2, 0, 7.2)), loop, 8.2, 2.1 * k, .red)
        var wave = V3(-back.y, back.x, 0); if simd_length(wave) < 0.5 { wave = wave.unit * 0.5 }
        for y in [Float(1), -1] {
            var from: V3 = see(at(p.chest, -6, 4.5 * y, 7)), wide: Float = 1.8 * k
            next()
            for i in 1...6 {
                let n = Float(i), swing: Float = 3.4 * k * sin(time * 9 - n * 1.15 + y), rise: Float = 1.3 - 0.5 * n + 0.8 * y
                let to: V3 = from + back * (8.6 * k) + wave * swing + V3(0, rise, -1), end: Float = (i == 6 ? 1.1 : 2.7 - 0.1 * n) * k
                cone(from, wide, to, end, .red, soft: 1.6, kind: ribbon); from = to; wide = end
            }
        }
    }

    /// The Huntian Ling, as he wears it in the film: a long flat ribbon that floats behind his head, comes back in a wide arch on both sides, lies over his arms, and floats away again. Waves run along it, and it turns over again and again. `armL`, `armR`: where it lies on them, and `wayL`, `wayR`: where they point.
    private func huntian(_ armL: V3, _ wayL: V3, _ armR: V3, _ wayR: V3) {
        let fly: Float = clamp01(m.scarf), nape: V3 = p.head + V3(-21, 0, 5), half: Float = 0.58, n2 = 54
        // One half of it, without the waves: from behind his head, at 0, to the loose end, at 1
        func path(_ k: Float, _ y: Float) -> V3 {
            let arm: V3 = y > 0 ? armL : armR, v: Float = k < half ? k / half : (k - half) / (1 - half), n: Float = 1 - v, a: Float = n * n * n, b: Float = 3 * n * n * v, c: Float = 3 * n * v * v, d: Float = v * v * v
            if k < half {
                let c1: V3 = nape + V3(-2, 48 * y, 2), c2: V3 = arm + V3(-14 - 10 * fly, 50 * y, 16), curve: V3 = nape * a + c1 * b + c2 * c + arm * d
                return curve + V3(-22, 0, -13) * (4 * v * n * fly) + V3(0, 0, 112 * v * v * n * n)
            }
            let c1: V3 = arm + V3(3, 6 * y, -25), c2: V3 = arm + V3(-8, 30 * y, -30), c3: V3 = arm + V3(-12, 54 * y, -6), curve: V3 = arm * a + c1 * b + c2 * c + c3 * d
            return curve + V3(-30 * fly * v, 0, 5 * fly * v * v)
        }
        func line(_ k: Float, _ y: Float) -> V3 {
            let arch = k < half, v: Float = arch ? k / half : (k - half) / (1 - half), high: Float = arch ? 5 * smooth((v - 0.18) * 2.2) * smooth((1 - v) * 2.4) : 6 * smooth(v * 2.2), turn: Float = v * (arch ? 11.5 : 10.5) - time * 1.5 + 1.3 * y
            let on: V3 = path(k + 0.01, y) - path(k - 0.01, y), up: V3 = V3(0, -on.z, on.y).unit
            var at: V3 = path(k, y) + up * (high * sin(turn)) + V3(0.7 * high * cos(turn), 0, 0); at.z = max(at.z, 2 - p.lift); return see(at)
        }
        for y in [Float(1), -1] {
            func face(_ k: Float) -> Float { let turn: Float = k * 17 + 0.9 * y * min(k * 5, 1), sway: Float = 0.6 * sin(time * 1.2 + k * 3); return cos(turn + sway) }
            func wide(_ f: Float, _ k: Float) -> Float { (0.47 + 1.15 * (f * f + 0.04).squareRoot()) * (1 - 0.6 * smooth((k - 0.88) / 0.12)) }
            var from: V3 = line(0, y), f0: Float = face(0), w0: Float = wide(f0, 0)
            next()
            for i in 1...n2 {
                let k: Float = Float(i) / Float(n2), f1: Float = face(k), w1: Float = wide(f1, k), to: V3 = line(k, y)
                o.prims.append(Prim(a: SIMD4(from, w0), b: SIMD4(to, w1), sh: .zero, up: SIMD4(0.66 + 0.5 * f0, 0.66 + 0.5 * f1, 0, 0.8), info: SIMD4(Stuff.red.rawValue, 12, 0, shape)))
                from = to; f0 = f1; w0 = w1
            }
            next(); hoop(see(y > 0 ? armL : armR), way(y > 0 ? wayL : wayR), 2.6, 0.75, .red)
        }
    }

    /// A palm, four fingers and a thumb. Without a turn the palm looks at the body and the thumb is in front, as with arms that hang down.
    private func hand(_ wrist: V3, _ dir: V3, _ y: Float, _ fist: Float, _ point: Float, _ turned: Float, _ z: Float) {
        let n0: V3 = beside(V3(0.05, -y, -0.25), dir).unit, t0: V3 = simd_cross(n0, dir) * y, ct: Float = cos(turned), st: Float = sin(turned)
        let n: V3 = n0 * ct + t0 * st, t: V3 = t0 * ct - n0 * st, palm: V3 = wrist + dir * (2.6 * z), grip: Float = clamp01(fist)
        ball(see(palm), way(dir) * (3 * z), way(t) * (2.7 * z), 2 * z, .skin, soft: 2.5 * z)
        for i in 0..<4 {
            let side: Float = 1.5 - Float(i), curl: Float = i == 0 ? 1 - clamp01(point) : 1, bend: Float = 0.12 + 2.1 * grip * curl, apart: Float = side * 0.16 * (1 - grip)
            let off: V3 = dir * (2.2 - abs(side) * 0.25) + t * (side * 1.2), root: V3 = palm + off * z, bent: V3 = dir * cos(bend) + n * sin(bend) + t * apart, long: Float = (3.7 - abs(side - 0.5) * 0.45) * z
            cone(see(root), 0.98 * z, see(root + bent.unit * long), 0.8 * z, .skin, soft: 0.9 * z)
        }
        let thumb: V3 = palm + (t * 1.9 - dir * 0.8) * z, out: V3 = t * 0.85 + dir * 0.6, over: V3 = dir * 0.75 + n * 0.75 - t * 0.1, to: V3 = mix(out, over, grip).unit
        cone(see(thumb), 1.1 * z, see(thumb + to * (3.1 * z)), 0.88 * z, .skin, soft: 1.2 * z)
    }

    /// Something loose, such as a ribbon: it begins in one direction and ends hanging down, trailing behind him, or swinging when he stops.
    private func strand(_ start: V3, _ dir: V3, _ length: Float, _ wide: Float, _ what: Stuff, loose: Float = 1) {
        let j: V3 = turn(p.jowlL) * (0.06 * loose), blown: Float = m.wind * loose, drop: Float = -1 + 0.6 * blown - sh * camS * blown + j.z * 0.5
        let end: V3 = V3(-ch * blown + j.x, drop, 0).unit, n = 4
        let aside: V3 = V3(end.y, -end.x, 0) * (dir.x * end.y < dir.y * end.x ? -0.5 : 0.5)
        var from = start, way = dir, r: Float = wide * 0.6
        next()
        for i in 0..<n {
            let last = i == n - 1, goal: V3 = (last ? end + aside : end).unit
            way = mix(way, goal, 0.35 + 0.1 * Float(i)).unit
            let to: V3 = from + way * (length / Float(n)), big: Float = last ? wide * 0.7 : wide * (0.8 + 0.12 * Float(i))
            cone(from, r, to, big, what, soft: 1.5, kind: ribbon); from = to; r = big
        }
    }

    private func head() {
        let puff: Float = max(0, m.puff)
        next(); ball(H(0, 0, -1), F * (18 * hs), L * (19 * hs), 20.5 * hs, .face)
        for y in [Float(1), -1] { ball(H(6, (8.5 + 0.5 * puff) * y, -12.2 - 3.3 * puff), F * ((9.8 + 1.5 * puff) * hs), L * ((9.9 - 0.5 * puff) * hs), (9 + 0.2 * puff) * hs, .face, soft: 12) }
        ball(H(6.8, 0, -17.6 - 1.4 * puff), F * (7.4 * hs), L * (8.5 * hs), 6 * hs, .face, soft: 12); ball(H(17.9, 0, -11.7), F * (2.5 * hs), L * (2.7 * hs), 2.1 * hs, .face, soft: 4.5)
        for y in [Float(1), -1] {
            let n: V3 = (F * 0.94 + L * (0.34 * y)).unit, side: V3 = (L * (0.94 * y) - F * 0.34).unit, e: Float = s.ears * hs
            next(); ball(H(-0.5, 20.5 * y, -7), n * (2.2 * hs), side * (5.2 * e), 6.4 * e, .skin, kind: 1)
        }

        // Hair: a cap that is open in front of the face, and what falls down behind the ears
        let j: V3 = p.jowlR * 0.35, back: Float = 6 * m.wind
        next(); ball(H(-1, 0, 3), F * (19.4 * hs), L * (20.3 * hs), 21 * hs, .hair, cut: 1)
        ball(H(-7.5, 0, -8), F * (11.5 * hs), L * (17.6 * hs), 13 * hs, .hair, soft: 14)
        for i in -3...3 {
            let k = Float(i), c: Float = cos(k * 0.5), short: Float = i % 2 == 0 ? 0 : 2.4, high: Float = -28.5 + short + back * 0.6 + max(0, j.z) * 0.5
            cone(H(-7 - 3.5 * c, k * 4.5, -13), (5.6 - 0.35 * abs(k)) * hs, H(-7 - 2 * c - back + j.x, k * 5.8 + j.y, high), 0.7 * hs, .hair, soft: 8)
        }
        for y in [Float(1), -1] {
            next(); cone(H(-1, 11 * y, 15), 4 * hs, H(-1.7, 14.5 * y, 18.6), 3.6 * hs, .hair); ball(H(-2, 19 * y, 23), F * (7.2 * hs), L * (7.2 * hs), 7 * hs, .hair, soft: 1.5)
            next(); cone(H(-1.4, 14.2 * y, 17.6), 5 * hs, H(-1.6, 15.6 * y, 19.2), 5 * hs, .red)
            for n in [Float(0), 1] {
                let dir: V3 = L * (y * (1 + 0.5 * n)) - U * (0.1 + 0.5 * n) - F * 0.4
                strand(H(-3 - n, 16.5 * y, 16.5), dir.unit, (16 + 4 * n) * hs, 2 * hs, .red)
            }
        }
    }

    /// Hats, glasses and what else one can put on in the settings.
    private func wear() {
        let w = s.accessory, dye = s.accessoryColor, on: Float = max(clamp01(p.shades), w == .sunglasses ? 1 : 0)
        if on > 0.05 || w == .glasses {
            let dark = on > 0.05, z: Float = dark ? min(1, on * 1.6) : 1, up: Float = dark ? (1 - on) * 30 : 0, low: Float = dark ? -9 : -5.6
            dip(dark ? "17171C" : dye)
            for y in [Float(1), -1] {
                let n: V3 = (F + L * (0.22 * y)).unit, side: V3 = (L - F * (0.22 * y)).unit, at: V3 = H(19.4, 8.8 * y, (dark ? -11.2 : -7) + up)
                func on(_ x: Float, _ h: Float, _ d: Float = 0) -> V3 { let q: V3 = side * (x * y) + U * h + n * d; return at + q * (hs * z) }       // a place on this glass: away from the nose, up, and in front
                func bar(_ x0: Float, _ h0: Float, _ r0: Float, _ x1: Float, _ h1: Float, _ r1: Float) { cone(on(x0, h0), r0 * hs * z, on(x1, h1), r1 * hs * z, .paint, soft: 1.5, kind: 1) }
                next()
                if dark {                       // sunglasses with a thick, straight frame, low on his nose
                    bar(-5.4, 2.5, 1.6, 7, 3, 1.8); bar(-5.1, 0.4, 1.8, 6.2, 0.7, 2); bar(-4.4, -1.4, 1.8, 5.4, -1.2, 2); bar(-3.2, -2.7, 1.6, 4, -2.7, 1.7)
                    dip("40262B"); next(); ball(on(0.5, -0.1, 1.5), side * (5.9 * hs * z), U * (3.4 * hs * z), 0.7 * hs * z, .paint, kind: 1); dip("17171C")
                } else { hoop(at, n, 6.9 * hs, 0.75 * hs, .paint, kind: 1) }
                next(); cone(dark ? on(7.4, 3) : H(18.4, 15.6 * y, -5.6 + up), 0.75 * hs * z, H(1, 20.6 * y, -4.6 + up), 0.7 * hs * z, .paint, kind: 1)
            }
            next(); cone(H(20.6, 2.2, low + up), 0.75 * hs * z, H(20.6, -2.2, low + up), 0.75 * hs * z, .paint, kind: 1)
        }
        switch w {
        case .birthday:
            dip(dye); next(); cone(H(1, 0, 20), 7.6 * hs, H(0, 0, 41), 0.8 * hs, .paint, kind: 5)
            dip("FAFAF7"); next(); ball(H(0, 0, 42.5), 2.7 * hs, .paint, kind: 6)
        case .santa:
            let j: V3 = p.jowlL * 0.3, bend: V3 = H(-3, 2, 33)
            dip(dye); next(); cone(H(0, 0, 21), 10.5 * hs, bend, 6.4 * hs, .paint); cone(bend, 6.4 * hs, H(-7 + j.x, 12 + j.y, 36), 2.4 * hs, .paint, soft: 5)
            dip("FAFAF7"); next(); hoop(H(0, 0, 20.4), U, 11.4 * hs, 2.9 * hs, .paint, kind: 6)
            next(); ball(H(-8.5 + 1.4 * j.x, 15.5 + 1.4 * j.y, 33 + j.z), 3.7 * hs, .paint, kind: 6)
        default: break
        }
    }

    /// What is in his hands or in the air. It has the same clock as the pose.
    private func hold(_ q: Prop) {
        let between: V3 = mix(p.fl, p.fr, 0.5)
        if m.heart > 0.05 {
            let z: Float = m.heart * (1 + 0.06 * sin(time * 9)) * 1.45, at: V3 = see(between + V3(4, 0, 3))
            func S(_ x: Float, _ y: Float) -> V3 { at + V3(x * z, y * z, 0) }
            dip("F0304A"); next()
            for y in [Float(1), -1] { ball(S(2.7 * y, 2), 3.5 * z, .paint, soft: 1.5, kind: 1); cone(S(2.4 * y, 1.2), 3.2 * z, S(0, -5.4), 0.7 * z, .paint, soft: 1.5, kind: 1) }
        }
        if m.silk > 0.05 {                      // his red ribbon, tied to the pointer
            let from: V3 = see(between), to: V3 = mix(from, ground(V3(33, 0, 1)), m.silk)
            var was = from
            next()
            for i in 1...4 {
                let k: Float = Float(i) / 4, dx: Float = sin(time * 13 + k * 5) * 1.6, dy: Float = -9 * k * (1 - k) + cos(time * 11 + k * 6) * 1.2
                let end: V3 = mix(from, to, k) + V3(dx, dy, 0) * (1 - k * k)
                cone(was, 1.3, end, 1.3, .red, soft: 1.5, kind: ribbon); was = end
            }
            next(); hoop(to, V3(0.2, 1, 0.5), 3, 1.1, .red)
        }
        let turned: Float = ch > 0 ? -1 : 1
        func over(_ v: V3) -> V3 { V3(v.x, v.y * turned, v.z) }       // seen from the other side, he does everything with the other hand
        if m.stalk > 0.05 {                     // a blade of grass between his lips
            let k: Float = m.stalk, chew: Float = sin(time * 3) * 1.2, lip: V3 = H(18.2, 3 * turned, -17.4), mid: V3 = H(23.5, 9 * turned, -17 + 0.5 * chew), end: V3 = H(24, 18 * turned, -14.5 + 2 * chew), dir: V3 = (end - mid).unit
            dip("6FA83A"); next(); cone(lip, 0.45, mix(lip, mid, k), 0.5, .paint); cone(mix(lip, mid, k), 0.5, mix(lip, end, k), 0.35, .paint, soft: 1)
            next(); ball(mix(lip, end, 0.9 * k) + U * 0.8, dir * (3 * k), across(dir) * (0.95 * k), 0.6, .paint, kind: ribbon)
        }
        guard q.show >= 0.03 else { return }
        if q.fed { haws(q); return }
        switch q.what {
        case .shuttlecock: let k = Moves.kick(q.t); shuttlecock(see(over(k.at)), way(over(k.up)).unit, 1.35 * q.show)
        case .juice: drink(q)
        case .spear: let k = Moves.spear(q.t); spear(see(over(k.at)), way(over(k.way)).unit, q.show, k.hot * q.show)
        case .pee:
            let l = Moves.pee(q.t), ahead = V3(cos(Moves.potAt), sin(Moves.potAt), 0), far: Float = Moves.potFar, size: Float = l.pot * q.show
            let low = V3(far * ahead.x + originU.x, far * ahead.y * camS + originU.y, -far * ahead.y * camC)
            if size > 0.03 { pot(low, ahead, 1.45 * size, l.flow * q.show) }
        case .soup:                             // it stands in front of him, then it is where his hands are, and at last it flies over his shoulder
            let l = Moves.soup(q.t), size: Float = q.show * l.pot * (1 - smooth((l.toss - 0.55) / 0.45))
            guard size >= 0.03 else { break }
            let k = Moves.pan(l, over(p.head), Moves.aside(atan2(sh, ch)))
            var at: V3 = over(k.at); if l.toss <= 0 { at = mix(at, between - over(Moves.hold(k.up)), smooth((l.grab - 0.8) / 0.2)) }
            pan(see(at), way(over(k.up)).unit, way(V3(0, 1, 0)), size, 1 - clamp01((l.tip - 0.3) / 1.2))
        case .club:
            let k = Moves.club(q.t), hand: V3 = ch > 0 ? p.fl : p.fr
            club(see(hand - over(k.way) * k.slide), way(over(k.way)).unit, q.show)
            if k.hit >= 0 { let far: Float = Moves.tip - 9; dust(V3(hand.x + k.way.x * far, hand.y + k.way.y * far * turned, 0), k.hit, q.show) }
        case .pig: let k = Moves.ride(q.t); pig(see(V3(0, 0, 2 + 15 * (1 - q.show))), 1.15 * q.show, k.flap, k.glad, time)
        default: break
        }
    }
    /// The Fire-tipped Spear: a silver shaft, gold at both ends, a blade like a flame, and real flames when he thrusts. `at` is its middle.
    private func spear(_ at: V3, _ way: V3, _ z: Float, _ hot: Float) {
        let side: V3 = across(way), top: V3 = at + way * (30 * z), low: V3 = at - way * (31 * z)
        dip("DDE3EC"); next(); cone(low, 1.15 * z, top, 1.15 * z, .paint, kind: 1)
        next(); cone(top - way * (5 * z), 1.7 * z, top + way * (1.5 * z), 2.3 * z, .gold); next(); cone(low, 1.9 * z, low + way * (6 * z), 1.6 * z, .gold); cone(low, 1.7 * z, low - way * (4.5 * z), 0.3 * z, .gold)
        let neck: V3 = top - way * z, hang: V3 = top - way * (5.5 * z) + V3(0, -3.5 * z, 0)
        next(); for y in [Float(1), -1] { cone(neck, 2.2 * z, hang + side * (1.8 * z * y), 1.6 * z, .red, soft: 1) }
        next(); ball(top + way * (7 * z), way * (5.4 * z), side * (3.4 * z), 1.2 * z, .gold); cone(top + way * (9 * z), 2.5 * z, top + way * (17.5 * z), 0.25 * z, .gold, soft: 2)
        for y in [Float(1), -1] { let from: V3 = top + way * (3 * z) + side * (1.5 * z * y), to: V3 = top + way * (8 * z) + side * (5.4 * z * y); cone(from, 1.3 * z, to, 0.25 * z, .gold, soft: 1) }
        guard hot >= 0.05 else { return }
        for (dye, big) in [("F2560F", Float(1)), ("FFC22E", 0.6)] {
            let from: V3 = top + way * (6 * z) + V3(0, 0, big < 1 ? 3 : 0)
            dip(dye); next(); ball(from, 5.4 * big * hot, .paint, kind: 7)
            for i in -1...1 {
                let n = Float(i), beat: Float = 0.75 + 0.35 * sin(time * 23 + n * 2.2), long: Float = (21 - 6 * abs(n)) * hot * beat * (0.45 + 0.55 * big), out: Float = 6.5 * n * hot * big
                cone(from + way * (3 * hot), 4.6 * big * hot, from + way * long + side * out + V3(0, 2.5 * hot, 0), 0.4, .paint, soft: 2.5, kind: 7)
            }
        }
    }
    /// A pot of jade with a golden rim, low in front and high at the back. `low`: the place on the ground below it. `ahead`: where its back is, on the ground. `flow`: how much runs into it.
    private func pot(_ low: V3, _ ahead: V3, _ z: Float, _ flow: Float) {
        func to(_ x: Float, _ y: Float, _ u: Float) -> V3 {
            let dx: Float = ahead.x * x - ahead.y * y, dy: Float = ahead.y * x + ahead.x * y
            return V3(dx, dy * camS + u * camC, -dy * camC + u * camS) * z
        }
        func at(_ x: Float, _ y: Float, _ u: Float) -> V3 { low + to(x, y, u) }
        let tilt: V3 = to(-0.55, 0, 0.835).unit, r: Float = 12, long: V3 = to(0.835 * r, 0, 0.55 * r), top: Float = 21.5 + 0.55 * r + 1.5
        dip("16804A"); next(); for (x, y) in [(Float(-6), Float(7)), (-6, -7), (8, 0)] { cone(at(x, y, 6), 3 * z, at(x * 1.15, y * 1.15, 1.5), 2.1 * z, .paint, kind: 1) }
        dip("22A062"); next(); ball(at(0, 0, 10.5), to(12.5, 0, 0), to(0, 13, 0), 7 * z, .paint, kind: 1); ball(at(2, 0, 15.5), long * (11.5 / 12), to(0, 12, 0), 5 * z, .paint, soft: 5, kind: 1)
        let mid: V3 = at(-0.5, 0, 21.5)
        dip("0B5A33"); next(); ball(mid, long, to(0, r, 0), 1.2 * z, .paint); next(); hoop(mid + tilt * (0.8 * z), tilt, r * z, 1.5 * z, .gold); next(); ball(at(0.835 * r + 0.5, 0, top), 2.7 * z, .gold)
        guard flow >= 0.05 else { return }
        let from: V3 = at(-17.5, 0, 18.5), end: V3 = at(1 + 2 * flow, 0, 22)
        var was = from
        dip("D6F1F5"); next()                   // a thin bow of water, and the drops where it lands
        for i in 1...6 {
            let k: Float = Float(i) / 6, bow = V3(0.3 * sin(time * 23 + k * 7), 5.5 * 4 * k * (1 - k), 0) * z, then: V3 = mix(from, end, k) + bow
            cone(was, 0.8 * flow, then, 0.8 * flow, .paint, soft: 0.6, kind: 1); was = then
        }
        for i in 0..<3 {
            let q: Float = frac(time * 2.6 + Float(i) / 3), side: Float = Float(i - 1) * 4.5, fly = V3(side * q, 5 * 4 * q * (1 - q) * 0.6, 1) * z
            next(); ball(end + fly, 0.9 * flow * (1 - q) + 0.15, .paint, kind: 1)
        }
    }
    /// The flying pig: fat, pink and always a little startled. Its ears are its wings. `low`: the place on the ground below it. `flap`: from -1 to 1. `glad`: it closes its eyes while somebody pats it.
    private func pig(_ low: V3, _ z: Float, _ flap: Float, _ glad: Float, _ now: Float) {
        func to(_ x: Float, _ y: Float, _ u: Float) -> V3 { way(V3(x, y, u)) * z }
        func at(_ x: Float, _ y: Float, _ u: Float) -> V3 { low + to(x, y, u) }
        let shut = glad > 0.5 || frac(now * 0.23 + 0.5) < 0.03, both: [Float] = [1, -1]
        dip("F0A3AC"); next(); ball(at(-2, 0, 15), to(19, 0, 0), to(0, 18, 0), 15.5 * z, .paint, kind: ribbon); ball(at(8, 0, 25), to(11, 0, 0), to(0, 13, 0), 12 * z, .paint, soft: 9, kind: ribbon); ball(at(12, 0, 12), to(9, 0, 0), to(0, 12.5, 0), 9.5 * z, .paint, soft: 7, kind: ribbon)
        for x in [Float(8), -9] { for y in both { next(); cone(at(x, 8.5 * y, 5), 4 * z, at(x + 2 + 2 * sin(now * 7 + x + y), 10 * y, -3), 1.9 * z, .paint, kind: ribbon) } }
        next(); var was: V3 = at(-20, 0, 17)
        for i in 1...3 { let n = Float(i), end: V3 = at(-20 - 2.2 * n, 2.6 * sin(n * 2.1), 17 + 2.4 * n + 1.4 * cos(n * 2.1)); cone(was, 1.4 * z, end, 1.1 * z, .paint, soft: 1, kind: ribbon); was = end }
        for y in both {                         // long ears, which beat like wings
            next(); var a: V3 = at(4, 9.5 * y, 32), r: Float = 3.4
            for (i, n) in [Float(4.6), 4.8, 3.8, 1.6].enumerated() {
                let q: Float = 0.55 + 0.75 * flap - 0.42 * Float(i) * (1 - 0.3 * flap), b: V3 = a + to(-1.6, y * cos(q) * 8.2, sin(q) * 8.2)
                dip(i == 0 ? "F0A3AC" : "E98C98"); cone(a, r * z, b, n * z, .paint, soft: 2, kind: ribbon); a = b; r = n
            }
        }
        dip("E4707F"); next(); ball(at(20.5, 0, 21.5), to(0, 8.2, 0), to(0.9, 0, 7), 4 * z, .paint)
        dip("6E2531"); for y in both { next(); ball(at(24.2, 2.9 * y, 21.7), to(0, 1.55, 0), to(0.2, 0, 3.3), 0.9 * z, .paint) }
        for y in both {
            if shut {
                let e: V3 = at(18.6, 6.4 * y, 31)
                dip("6E2531"); next(); for x in both { cone(e + to(0.4, 0, 0.9), 0.65 * z, e + to(-0.6, 2.9 * x, -0.8), 0.55 * z, .paint, soft: 0.5) }
            } else {
                dip("FFFFFF"); next(); ball(at(16.6, 5.4 * y, 31.5), 3.9 * z, .paint, kind: 1); dip("2A1512"); next(); ball(at(20.1, 5.1 * y, 31.8), 1.5 * z, .paint, kind: 1)
            }
        }
        let gape: Float = 2.7 * (1 - 0.75 * glad) + 0.3
        dip("5A1822"); next(); ball(at(20.2, 0, 10.6), to(0, 4.3, 0), to(0, 0, gape), 1.5 * z, .paint)
        dip("2B2326"); for y in [Float(1), 0, -1] { next(); cone(at(9, y, 36), 0.7 * z, at(8 - abs(y), 3.4 * y, 42 - abs(y)), 0.25 * z, .paint) }
    }
    /// A big old pot of bronze. `up`: where its opening points, `side`: where one of its two handles is, `soup`: how much is left in it.
    private func pan(_ mid: V3, _ up: V3, _ handle: V3, _ z: Float, _ soup: Float) {
        let side: V3 = beside(handle, up).unit, fore: V3 = simd_cross(side, up), r: Float = Moves.kettle * z
        func at(_ x: Float, _ y: Float, _ u: Float) -> V3 { let d: V3 = fore * x + side * y; return mid + (d + up * u) * r }
        dip("6B5A3C"); next(); for q in [Float.pi / 3, .pi, -.pi / 3] { cone(at(0.5 * cos(q), 0.5 * sin(q), -0.55), 0.18 * r, at(0.60 * cos(q), 0.60 * sin(q), -0.80), 0.13 * r, .paint) }
        dip("94805A"); next(); ball(at(0, 0, -0.10), fore * r, side * r, 0.74 * r, .paint); ball(at(0, 0, 0.36), fore * (0.86 * r), side * (0.86 * r), 0.27 * r, .paint, soft: 0.3 * r)
        let tilt: V3 = (up * 0.5 + fore * 0.86).unit
        dip("6B5A3C"); for y in [Float(1), -1] { next(); hoop(at(0, 1.02 * y, 0.26), tilt, 0.24 * r, 0.07 * r, .paint) }
        next(); hoop(at(0, 0, 0.12), up, 0.99 * r, 0.06 * r, .paint); dip("3A2D20"); next(); ball(at(0, 0, 0.70), fore * (0.80 * r), side * (0.80 * r), 0.05 * r, .paint); dip("B09A6E"); next(); hoop(at(0, 0, 0.72), up, 0.82 * r, 0.105 * r, .paint)
        guard soup > 0.05 && up.z > -0.2 else { return }
        dip("E8932F"); next(); ball(at(0, 0, 0.745), fore * (0.73 * r * soup), side * (0.73 * r * soup), 0.05 * r, .paint, kind: 1)
        let bits: [(Float, Float, String)] = [(0.25, 0.30, "F4E8C8"), (-0.28, -0.22, "6FAE3E"), (0.05, -0.45, "E2502B"), (-0.15, 0.42, "6FAE3E")]
        for (x, y, dye) in bits { dip(dye); next(); ball(at(x * soup, y * soup, 0.79 + 0.02 * sin(time * 3 + x * 9)), 0.095 * r * soup, .paint) }
    }
    /// A club from the land of the marmots: twisted roots that grow into a fat head, tied up with rope and full of thorns, and cloth around the handle. `at`: the middle of the handle.
    private func club(_ at: V3, _ way: V3, _ z: Float) {
        let a: V3 = across(way), b: V3 = simd_cross(way, a)
        func on(_ s: Float) -> V3 { at + way * (s * z) }
        func thick(_ s: Float) -> Float { s < 26 ? 2.7 + 1.5 * clamp01((s - 12) / 14) : s < 46 ? 4.2 + 7.8 * smooth((s - 26) / 20) : 12 }
        dip("7A5A38"); next(); ball(on(-9), 3 * z, .paint, kind: 10); dip("A9A294"); next(); cone(on(-8), 2.5 * z, on(11), 2.7 * z, .paint, kind: 11)
        dip("8B683F"); next(); cone(on(10), 2.4 * z, on(27), 4.4 * z, .paint, kind: 10); cone(on(27), 4.4 * z, on(43), 11.1 * z, .paint, soft: 3 * z, kind: 10); cone(on(43), 11.1 * z, on(Moves.tip - 11.5), 11.5 * z, .paint, soft: 2 * z, kind: 10)
        let ropes: [(Float, Float, Float)] = [(29, 0.1, 0.1), (37, 0.3, 0.2), (43, -0.38, 0.1), (50, 0.34, -0.25), (58, -0.2, 0.25)]
        dip("CDAA70"); for (s, x, y) in ropes { let around: V3 = way + a * x + b * y; next(); hoop(on(s), around.unit, (thick(s) + 0.5) * z, 1.15 * z, .paint, kind: 11) }
        dip("F0E6D0")
        for i in 0..<13 {
            let s: Float = 36 + fmod(Float(i) * 8.3, 27), q: Float = Float(i) * 2.4 + 0.3, n: V3 = a * cos(q) + b * sin(q)
            if n.z < -0.25 { continue }
            let end = s > 58, root: V3 = on(s) + n * ((thick(s) * (end ? 0.72 : 1) - 0.6) * z), out: V3 = n * 0.9 + way * (end ? 0.8 : 0.25)
            next(); cone(root, 1.75 * z, root + out * (5.2 * z), 0.2 * z, .paint)
        }
    }
    /// What flies up when something heavy lands on the ground.
    private func dust(_ on: V3, _ since: Float, _ z: Float) {
        let q: Float = clamp01(since / 0.75)
        guard q < 1 else { return }
        dip("DDBE86")
        for i in 0..<7 {
            let a: Float = Float(i) * 2 * .pi / 7 + 0.4, far: Float = 5 + 19 * (1 - (1 - q) * (1 - q)), high: Float = 3 + (8 + Float(i % 3) * 3) * q, size: Float = (6.4 - 1.6 * Float(i % 2)) * (1 - q * q) * z + 0.2
            next(); ball(ground(on + V3(cos(a) * far, sin(a) * far, high)), size, .paint, kind: 6)
        }
    }
    /// Four bright feathers on a heavy golden foot.
    private func shuttlecock(_ at: V3, _ up: V3, _ z: Float) {
        let a: V3 = across(up), b: V3 = simd_cross(up, a)
        dip("D8342C"); next(); ball(at, a * (3.3 * z), b * (3.3 * z), 1.2 * z, .gold); next(); cone(at + up * (0.6 * z), 1.7 * z, at + up * (3.2 * z), 1.2 * z, .paint, kind: 1)
        for (n, dye) in ["E83E8C", "2FA36B", "F6B21B", "2F8FD8"].enumerated() {
            let q: Float = Float(n) * .pi / 2 + 0.6, out: V3 = a * cos(q) + b * sin(q), way: V3 = (up + out * 0.42).unit, mid: V3 = at + up * (2.6 * z) + way * (6.4 * z)
            let side: V3 = beside(V3(-way.y, way.x, 0.2), way).unit
            dip(dye); next(); ball(mid, way * (6.8 * z), side * (2.5 * z), 0.8 * z, .paint, kind: 4)
        }
    }
    /// A tall glass between his hands. The straw is in his mouth, or leans on the rim when he has put the glass down.
    private func drink(_ q: Prop) {
        let now = Plaything.drink(q.t), z: Float = q.show, mid: V3 = mix(p.fl, p.fr, 0.5) + V3(2.6, 0, 0.5), up: V3 = V3(-0.10 + 0.06 * now.down, 0, 1).unit
        let low: V3 = see(mid - up * (6 * z)), top: V3 = see(mid + up * (6.5 * z)), way: V3 = (top - low).unit, rest: V3 = top + way * (11 * z) + across(way) * 2
        glass(low, top, now.level, mix(H(18.6, 0, -17), rest, max(now.down, 1 - z)), z)
    }
    /// A glass, how full it is, a slice of orange on the rim, and a straw that ends at `tip`.
    private func glass(_ low: V3, _ top: V3, _ level: Float, _ tip: V3, _ z: Float) {
        let way: V3 = (top - low).unit, a: V3 = across(way), b: V3 = simd_cross(way, a), foot: V3 = low + way * (4 * z), slice: V3 = top + a * (4.6 * z) + way * (1.2 * z)
        dip("FF9A1F"); next(); cone(low, 3.7 * z, top, 4.9 * z, .paint, kind: 2, cut: 2); o.prims[o.prims.count - 1].up.x = level
        dip("FFC45A"); next(); ball(top - way * (0.4 * z), a * (4.6 * z), b * (4.6 * z), 0.5 * z, .paint, kind: 7)
        dip("FFFFFF"); next(); hoop(top, way, 4.8 * z, 0.5 * z, .paint, kind: 1)
        dip("FFB02E"); next(); ball(slice, a * (3.2 * z), way * (3.2 * z), 0.8 * z, .paint, kind: 8)
        dip("FFFFFF"); next(); cone(foot, 0.75 * z, tip, 0.75 * z, .paint, kind: 9)
        o.cup = flat(top); o.tip = flat(tip); o.foot = flat(foot)
    }
    /// Candied haws on a stick. There is one less after every bite.
    private func haws(_ q: Prop) {
        let now = Plaything.eat(q.t), stick = Moves.haws(q.t, p), z: Float = q.show, up: V3 = way(stick.up), n = Int((now.left * 3 - 0.02).rounded(.up))
        var low: V3 = see(stick.at)
        if n > 0 && now.bite > 0 {
            let top: V3 = low + up * ((4.5 + 5.6 * Float(n)) * z), lips: V3 = H(20.5, 0, -17.5)
            low += (lips - top) * (0.85 * now.bite)
        }
        // Nearer to us than his face, which changes nothing but what hides what: it must never fall into his cheek. Seen from behind, he hides it himself.
        let near: Float = min(low.z, low.z + up.z * 20 * z), front: Float = C.z + 30 * hs
        low.z += max(0, front - near) * smooth((F.z + 0.3) / 0.3)
        if q.t < 5.5 { skewer(low, up, n, z) }
    }
    private func skewer(_ low: V3, _ way: V3, _ n: Int, _ z: Float) {
        dip("D9A766"); next(); cone(low - way * (5 * z), 0.7 * z, low + way * ((n > 0 ? 20 : 12) * z), 0.6 * z, .paint)
        dip("D81E2C"); for i in 0..<max(0, n) { next(); ball(low + way * ((6 + 5.6 * Float(i)) * z), 3.5 * z, .paint, kind: 1) }
    }
}
