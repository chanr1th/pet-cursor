import Foundation
import simd

/// Canvas: 240 x 220 units, ground point of the cat at (120, 58), y up.
let canvasW: Float = 240, canvasH: Float = 220
let originU = V2(120, 58)
private let camS: Float = 0.42, camC: Float = 0.9075     // camera looks down about 25 degrees

struct Prim {               // one rounded bone, already projected to the screen
    var a: SIMD4<Float>     // x, y, depth, radius
    var b: SIMD4<Float>
    var sh: SIMD4<Float>    // shadow end points on the ground
    var up: SIMD4<Float>    // "back of the cat" direction in view space, w = blend softness
    var info: SIMD4<Float>  // part, t0, t1, which ear (1 or -1), or a pug's layer
}
struct Uniforms {
    var view = SIMD4<Float>()       // px per unit, height px, prim count, time
    var headC = SIMD4<Float>(), headF = SIMD4<Float>(), headL = SIMD4<Float>(), headU = SIMD4<Float>()
    var fur = SIMD4<Float>(), fur2 = SIMD4<Float>(), eye = SIMD4<Float>(), pupil = SIMD4<Float>(), outline = SIMD4<Float>()
    var line = SIMD4<Float>(), inner = SIMD4<Float>(), acc = SIMD4<Float>()
    var p1 = SIMD4<Float>()         // pattern, outline width, eye mode, eye open
    var p2 = SIMD4<Float>()         // mouth, spinner (-1 = none), nose, eye size
    var p3 = SIMD4<Float>()         // shadow alpha, pupil size, animal, 2 = drawn as a pug, 3 = as a bulldog, 4 = as a pug with folds
}
enum Part: Float { case body = 0, neck, head, foreleg, forelow, hindleg, hindlow, paw, ear, tail, acc, white, muzzle, tongue, eye, line, nose, drool, glass, hat, trim, ribbon, straw, jowl, chin, slobber }

struct RigFrame {
    var prims: [Prim] = []
    var u = Uniforms()
    var look = Figure(), person = false     // a person is drawn by its own shader, which needs to know other things
    var head = V2(), earTop = V2(), paw = V2(), nose = V2(), mouth = V2()
    var cup = V2(), tip = V2(), foot = V2(), lean: Float = 0       // a glass of juice: its middle on the screen, both ends of its straw as seen from there, and how it leans
    var bones: [[V2]] = []
}

func projectGround(_ x: Float, _ y: Float) -> V2 { V2(x, y * camS) }

/// How far a glass of juice is down, 0 to 1. While it is up, the straw is in the mouth.
private func lowered(_ pose: Pose) -> Float { pose.straw > 0 ? clamp01((24 - (pose.fl.z + pose.fr.z) / 2) / 5) : 1 }

/// A pug breathes with its whole body: calmly at rest, and fast while the tongue goes in and out. Slurping up drool takes the mouth and the head along.
/// Returns how far the tongue is out.
private func breathe(_ pose: inout Pose, _ eyes: EyeMode, _ time: Float) -> Float {
    var pant: Float = min(1, pose.mouth * 1.5)
    if eyes == .happy { pant = max(pant, 0.9) } else if eyes == .open { pant = max(pant, pose.pant) }
    pant *= lowered(pose)               // not with a straw in the mouth
    let quick: Float = sin(time * 15), air: Float = pose.air * 0.5 * (1 - pant) - quick * pant        // breathing in makes the body bigger, breathing out the tongue longer
    pose.chestR *= 1 + 0.07 * air; pose.hipR *= 1 + 0.055 * air; pose.squash += 0.018 * air; pose.head.z += 0.6 * air + 2.5 * pose.slurp
    let shakeL: Float = sin(time * 15 - 0.8) * 1.3 * pant + 3 * pose.slurp, shakeR: Float = sin(time * 15 - 1.6) * 1.3 * pant + 3 * pose.slurp
    pose.jowlL.z += shakeL; pose.jowlR.z += shakeR
    pose.headPitch += 0.12 * pose.slurp; pose.mouth = max(pose.mouth, pose.slurp); pose.eyeOpen *= 1 - 0.6 * pose.slurp
    return pant * (0.7 + 0.3 * quick)
}

func buildRig(_ pose: Pose, style s: Style, heading: Float, eyes: EyeMode, spinner: Float, time: Float, shadow: Float = 1, wind: Float = 0) -> RigFrame {
    var out = RigFrame()
    let pug = s.isPug, bull = pug && s.bull == true
    var pose = pose                 // a pug breathes, so it changes a copy of its own
    let tongue: Float = pug ? breathe(&pose, eyes, time) : 0
    let grin: Float = bull && eyes != .closed ? 0.6 * (1 - pose.lid) * lowered(pose) : 0
    let gape: Float = max(pose.mouth, grin)         // how far the mouth is open. A bulldog always grins a little, unless it sleeps, is bored, or has a straw in its mouth
    let dark = pose.shades > 0.5 || s.accessory == .sunglasses, tied = pose.ribbon > 0.3
    let ch = cos(heading), sh = sin(heading)
    let cx = cos(pose.rollX), sx = sin(pose.rollX), cy = cos(pose.rollY), sy = sin(pose.rollY)
    let pivot: Float = 23
    let rolling = abs(pose.rollX) > 0.01 || abs(pose.rollY) > 0.01
    var dripL = V3(), dripR = V3()  // the ends of a bulldog's jowls, where its drool hangs
    var layer: Float = 0            // a pug's shapes are painted from the lowest to the highest
    let folded = s.isFolded
    var legs: Float = 0, flap: Float = 6
    /// Which part of a pug with folds a bone belongs to. The shader lays whole parts over each other, so it gets this number together with the layer.
    func order(_ part: Part) -> Float {
        guard folded else { return layer }
        let place: Float = (layer + 20) / 64
        switch part {
        case .body, .neck: return place
        case .foreleg, .forelow, .hindleg, .hindlow, .paw: return legs + place
        case .head: return 5 + place
        case .ear: return flap + place
        case .tail: return 8 + place
        case .muzzle: return 9 + place
        default: return layer
        }
    }

    func rot(_ v: V3) -> V3 {
        guard rolling else { return v }
        let a = V3(v.x * cy + v.z * sy, v.y, -v.x * sy + v.z * cy)
        return V3(a.x, a.y * cx - a.z * sx, a.y * sx + a.z * cx)
    }
    func world(_ p: V3) -> V3 {
        var q = p; q.z -= pivot; q = rot(q); q.z += pivot
        q.x *= 1 - pose.squash * 0.5; q.y *= 1 - pose.squash * 0.5; q.z = q.z * (1 + pose.squash) + pose.lift
        return V3(q.x * ch - q.y * sh, q.x * sh + q.y * ch, q.z)
    }
    func viewDir(_ d: V3) -> V3 {
        let q = rot(d), w = V3(q.x * ch - q.y * sh, q.x * sh + q.y * ch, q.z)
        return V3(w.x, w.y * camS + w.z * camC, -w.y * camC + w.z * camS)
    }
    func proj(_ w: V3) -> V3 { V3(w.x + originU.x, w.y * camS + w.z * camC + originU.y, -w.y * camC + w.z * camS) }
    func ground(_ w: V3) -> V2 { V2(w.x + w.z * 0.24 + originU.x, (w.y - w.z * 0.02) * camS + originU.y - 1) }
    func flat(_ p: V3) -> V2 { let q = proj(world(p)); return V2(q.x, q.y) }

    func add(_ a: V3, _ ra: Float, _ b: V3, _ rb: Float, _ part: Part, k: Float, up: V3 = V3(0, 0, 1), t0: Float = 0, t1: Float = 1, side: Float = 0, near: Float = 0) {
        let wa = world(a), wb = world(b), nearer = V3(0, 0, near), pa = proj(wa) + nearer, pb = proj(wb) + nearer        // `near` wins from what is just in front of it
        let ga = ground(wa), gb = ground(wb), u = viewDir(up)
        out.prims.append(Prim(a: SIMD4(pa, ra), b: SIMD4(pb, rb), sh: SIMD4(ga.x, ga.y, gb.x, gb.y), up: SIMD4(u, k), info: SIMD4(part.rawValue, t0, t1, pug ? order(part) : side)))
    }

    // A panda is as round as it can be. It needs room for its tummy, so it stands a little higher and wider, on thick legs.
    let panda = s.isPanda, thick: Float = panda ? 1.24 : 1
    if panda {
        pose.hip.z += 4; pose.chest.z += 4; pose.head.z += 3
        let upright: Float = simd_normalize(pose.chest - pose.hip).z, sits: Float = clamp01(upright * 2 - 0.9)
        let low: Float = sits * clamp01((14 - pose.fl.z) / 6), arms: Float = 4 + 5 * low, feet: Float = 6 + 4 * low        // sitting, its arms rest beside its tummy
        pose.fl += V3(4, arms, 0); pose.fr += V3(4, -arms, 0); pose.hl += V3(2, feet, 0); pose.hr += V3(2, -feet, 0)
    }

    // Torso and head frame
    let axis = simd_normalize(pose.chest - pose.hip)
    let dorsal = simd_normalize(V3(-axis.z, 0, axis.x) + V3(0, 0, 0.001))
    let hr = pose.hipR * s.chub, cr = pose.chestR * s.chub
    let cyaw = cos(pose.headYaw), syaw = sin(pose.headYaw), cp = cos(pose.headPitch), sp = sin(pose.headPitch), cr2 = cos(pose.headRoll), sr = sin(pose.headRoll)
    var F = V3(cyaw * cp, syaw * cp, sp); let L0 = V3(-syaw, cyaw, 0), U0 = simd_cross(F, L0)
    var L = L0 * cr2 + U0 * sr, U = U0 * cr2 - L0 * sr
    let hs = s.head * 1.1, R = 19 * hs
    if pug {
        // Stickers show the face: the head is seen straight on, not from above, and looks a little our way when the pug walks past.
        let b = V3(ch, -sh * cx, sh * sx), a = V3(b.x * cy - b.z * sy, b.y, b.x * sy + b.z * cy)              // the screen's x axis, seen from the pug
        func turn(_ v: V3) -> V3 { let along = a * simd_dot(a, v); return along + (v - along) * camC - simd_cross(a, v) * camS }
        let nod: Float = 0.17, f = turn(F), u = turn(U)
        L = turn(L); F = f * cos(nod) - u * sin(nod); U = u * cos(nod) + f * sin(nod)
        let side = viewDir(L).z, most: Float = bull ? 1.6 : 1.3, glance: Float = max(0, abs(side) - 0.5) * (side > 0 ? most : -most), g = F      // a bulldog's face is flat, so it turns more of it to us
        F = g * cos(glance) + L * sin(glance); L = L * cos(glance) - g * sin(glance)
    }
    if bull { pose.head.z += 2.8 * hs }         // the head of a bulldog is low and round, so it holds it higher
    func H(_ f: Float, _ l: Float, _ u: Float) -> V3 { pose.head + (F * f + L * l + U * u) * hs }
    let neckEnd = simd_mix(pose.chest, pose.head, V3(repeating: 0.6))
    var tailBones = [flat(pose.hip)]

    /// Every other animal: bones in one coat of fur.
    func bones() {
        add(pose.hip, hr, pose.chest, cr, .body, k: 0, up: dorsal)
        add(pose.chest, cr * 0.92, neckEnd, 13 * hs, .neck, k: 9, up: dorsal)
        add(H(-1.5, 0, 2), 18 * hs, H(3, 0, -3), 16 * hs, .head, k: 8, up: U)
        if panda {                                              // a round tummy and full cheeks
            let belly = simd_mix(pose.hip, pose.chest, V3(repeating: 0.1)), wide = V3(0, 9, 0)
            add(belly + wide, hr * 0.95, belly - wide, hr * 0.95, .body, k: 7, up: dorsal, t0: 0, t1: 0)
            for side in [Float(1), -1] { add(H(0, side * 9.5, -6), 12 * hs, H(4, side * 8, -7), 11 * hs, .head, k: 6, up: U) }
        }
        if s.animal == .fox || s.animal == .dog { add(H(8, 0, -6), 10 * hs, H(s.animal == .fox ? 23 : 19, 0, -7), (s.animal == .fox ? 3.2 : 7) * hs, .muzzle, k: 5, up: U) }
        if panda { add(H(8, 0, -7.4), 8 * hs, H(17.9, 0, -7.2), 5.9 * hs, .muzzle, k: 3, up: U) }         // longer than a bear's
        else if s.animal == .bear { add(H(8, 0, -6), 9 * hs, H(15, 0, -6), 7 * hs, .muzzle, k: 3, up: U) }

        // Ears
        let e = s.ears, back = pose.earBack
        for side in [Float(1), -1] {
            switch s.animal {
            case .bunny:
                let flop = 0.12 + back * 0.7
                let mid = H(-3 - 18 * flop, side * 9, 12 + 22 * e), tip = H(-4 - 46 * flop, side * (11 + 6 * flop), 10 + 46 * e * (1 - flop * 0.5))
                add(H(-1, side * 7, 11), 6, mid, 7.2, .ear, k: 5, up: F, t0: 0, t1: 0.5, side: side)
                add(mid, 7.2, tip, 3.6, .ear, k: 3, up: F, t0: 0.5, t1: 1, side: side)
            case .bear where panda:
                add(H(-2, side * 14, 11.5), 7.6 * e, H(-3 - 4 * back, side * 15.5, 14.5), 7.6 * e, .ear, k: 2, up: F, side: side)
            case .bear:
                add(H(-2, side * 12, 12), 7 * e, H(-3 - 4 * back, side * 14, 17), 7 * e, .ear, k: 2, up: F, side: side)
            case .dog:
                add(H(-2, side * 13, 12), 6, H(-3 - 6 * back, side * 20, 6), 7.5 * e, .ear, k: 3, up: F, t1: 0.5, side: side)
                add(H(-3 - 6 * back, side * 20, 6), 7.5 * e, H(-2 - 12 * back, side * 21, 6 - 15 * e), 6 * e, .ear, k: 2, up: F, t0: 0.5, side: side)
            default:
                // Two bones, wide in the middle, for a leaf shape instead of a spike.
                let tall = (24 - 6 * back) * e * (1 - pose.tuck * 0.55)
                let mid = H(-2.5 - 4 * back, side * (11 + 2 * back), 9 + tall * 0.5), tip = H(-4 - 11 * back, side * (13 + 6 * back), 9 + tall)
                add(H(-2, side * 9, 7), 10.5, mid, 6.9, .ear, k: 6, up: F, t0: 0, t1: 0.5, side: side)
                add(mid, 6.9, tip, 1.5 + pose.tuck * 3, .ear, k: 5, up: F, t0: 0.5, t1: 1, side: side)
            }
        }

        // Legs: shoulder -> knee -> paw
        func leg(_ root: V3, _ paw: V3, front: Bool) {
            let bend: Float = front ? (panda ? 3 : -2) : 4
            let knee = simd_mix(root, paw, V3(repeating: 0.52)) + V3(bend, 0, 0)
            let foot = paw + V3(3.2, 0, 0)
            add(root, (front ? 8 : 9.4) * thick, knee, 6.7 * thick, front ? .foreleg : .hindleg, k: 6, t1: 0.5)
            add(knee, 6.7 * thick, paw, 6 * thick, front ? .forelow : .hindlow, k: 4, t0: 0.5)
            add(paw, 6.2 * thick, foot, 6 * thick, .paw, k: 2)
            out.bones.append([flat(root), flat(knee), flat(paw), flat(foot)])
        }
        let arm: V3 = panda ? V3(4, 11, -4) : V3(0, 6, -3)
        leg(pose.chest + arm, pose.fl, front: true); leg(pose.chest + V3(arm.x, -arm.y, arm.z), pose.fr, front: true)
        leg(pose.hip + V3(-1, 7, -3), pose.hl, front: false); leg(pose.hip + V3(-1, -7, -3), pose.hr, front: false)

        // Tail
        var tp = pose.hip + pose.tailBase, el = pose.tailUp, sd = pose.tailSide
        tailBones.append(flat(tp))
        let short = s.animal == .bunny || s.animal == .bear
        if short {
            let n = pose.hip + V3(-hr * 0.95, 0, 4)
            let puff: Float = (panda ? 7.4 : 7) * s.tail
            add(n, puff, n + V3(-1, 0, 1), puff, s.animal == .bunny ? .white : .tail, k: 1)
        } else {
            let n = 18, seg = 60 * s.tail * (1 - pose.tuck * 0.55) / Float(n)
            for i in 0..<n {
                let dir = V3(-cos(el) * cos(sd), cos(el) * sin(sd), sin(el))
                var q = tp + dir * seg
                if !rolling { q.z = max(q.z, 4.5) }
                let t0 = Float(i) / Float(n), t1 = Float(i + 1) / Float(n)
                func rad(_ t: Float) -> Float {
                    let thin = 5.2 - 2.2 * t
                    return thin + (s.fluff - 1) * 4.2 * sin(.pi * min(1, 0.12 + t * 0.86)) + (t == 0 ? 0.8 : 0)
                }
                add(tp, rad(t0), q, rad(t1), .tail, k: i == 0 ? 7 : 1.5, up: V3(-1, 0, 0), t0: t0, t1: t1)
                tp = q; tailBones.append(flat(q))
                // Curls more towards the tip, with a slow wave running down it.
                let u = Float(i) / Float(n - 1), share = 7 / Float(n) * (0.55 + 0.9 * u)
                el += pose.tailCurl * 1.16 * share; sd += (pose.tailSideCurl + pose.tailWave * sin(time * 3.2 - u * 3.4)) * share
            }
        }
    }

    func depth(_ p: V3) -> Float { proj(world(p)).z }
    func over(_ at: V3, _ middle: V3, _ k: Float) { layer = depth(at) > depth(middle) ? k : -k }
    func stroke(_ a: V3, _ b: V3, _ r: Float) { if !folded { add(a, r, b, r, .line, k: 0) } }

    /// The pug: flat shapes in layers, the way a sticker is drawn.
    func drawPug() {
        let front = viewDir(V3(1, 0, 0)).z, left = viewDir(V3(0, 1, 0)).z, high = viewDir(V3(0, 0, 1)).z      // the sides the viewer sees
        let up = clamp01((axis.z - 0.35) * 2.2)                                                               // sitting
        let lean: Float = (pose.chest.x - pose.hip.x) * 0.1 * (1 - up)
        let stance: Float = bull ? 2.5 : 0, rear: Float = bull ? hr * 0.94 : hr
        let hip = pose.hip + V3(lean, 0, 0), chest = pose.chest, broad: Float = cr * (bull ? 1.14 : 1.06)
        layer = 0
        add(hip, rear, chest, broad, .body, k: 0, up: dorsal)
        add(chest, broad, simd_mix(chest, pose.head, V3(repeating: 0.5)), 14 * hs, .neck, k: 8, up: dorsal)

        func limb(_ root: V3, _ paw: V3, fore: Bool, side: Float) {
            // Near legs go over the body, far ones behind it.
            legs += 1
            let far: Float = max(0, -side * left), slim: Float = 1 - 0.45 * far
            let way = paw - simd_mix(hip, chest, V3(repeating: 0.5)), foot = paw + V3(4, 0, 0)
            var knee = simd_mix(root, paw, V3(repeating: 0.5))
            let ahead: Float = way.x * front * (0.4 + 1.4 * up), beside: Float = way.y * left * 1.6, above: Float = way.z * high * 0.25
            layer = ahead + beside + above > 0 ? 2 : -4
            if fore == (front > 0) { layer += 0.5 }
            if side * left > 0 { layer += 0.2 }
            if fore {
                add(root, 6.8, knee, 5.4, .foreleg, k: 3, t1: 0.5)
            } else {
                // Sitting down, the thigh is a round haunch over a long flat foot.
                knee.x += 2
                let bent = simd_mix(knee, root + V3(4, side, -2), V3(repeating: up)), thick: Float = (7.4 + 2.6 * up) * slim
                add(root, 11 * slim, bent, thick, .hindleg, k: 3, up: V3(up, 0, 0.3 * up), t0: 0.5 * up, t1: 0.5)
                knee = simd_mix(knee, paw - V3(12, 0, 0), V3(repeating: up))
                if up > 0.5 { layer += 0.02 }
            }
            let from: Float = fore || up < 0.5 ? 0.5 : 0
            add(knee, 5.4, paw, 5.2, fore ? .forelow : .hindlow, k: 4, t0: from)
            add(paw, 5.6, foot, 5.5, .paw, k: 2, t0: 1)
            out.bones.append([flat(root), flat(knee), flat(paw), flat(foot)])
            layer += 0.05
            let beyond: Float = far > 0 ? 0 : 0.6
            if front + abs(left) * beyond > 0.2 {
                for turn in [Float(-0.34), 0.34] {                                                            // toes
                    let y: Float = atan2(left, front) * 0.45 + turn
                    func toe(_ z: Float, _ r: Float) -> V3 { foot + V3(cos(y) * r, sin(y) * r, z) }
                    stroke(toe(-2.8, 4.6), toe(1.2, 5.3), 0.5)
                }
            }
        }
        for side in [Float(1), -1] {
            let away: Float = max(0, -side * left) * (1 - up), ahead: Float = 7 * away                        // the far legs show beside the near ones
            let fp = side > 0 ? pose.fl : pose.fr, hp = side > 0 ? pose.hl : pose.hr
            let shoulder = V3(1 + 5 * up, side * (10.5 + up + stance), -5), reach = V3(1 + up + ahead, side * (5.2 + 1.4 * up + stance), 0)
            limb(chest + shoulder, fp + reach, fore: true, side: side)
            let back: Float = (hip.x - pose.hip.x) * 0.8 - 3 - 4 * up + ahead, wide: Float = side * (4 + 4 * up + 5.5 * away)
            let thigh = V3(-1 - up + ahead * 0.7, side * (10 + 6 * up), -3 - 2.5 * up)
            limb(hip + thigh, hp + V3(back, wide, 0), fore: false, side: side)
        }

        // Head: a wide skull on full cheeks. A bulldog's is low, with a bump over each eye. Its lower half comes with the jowls
        let face = viewDir(F).z, ear = viewDir(L).z, head: Float = depth(pose.head) > depth(chest) ? 10 : -10
        layer = head
        if bull {
            add(H(-2, 0, 2.6), 13.4 * hs, H(1, 0, -1.5), 16 * hs, .head, k: 0, up: U)
            for y in [Float(1), -1] { add(H(-1, y * 8, 6.8), 11.4 * hs, H(0, y * 8, -2), 14 * hs, .head, k: 4, up: U) }
        } else {
            add(H(-2, 0, 2.5), 18.6 * hs, H(1, 0, -4.5), 17 * hs, .head, k: 0, up: U)
            for y in [Float(1), -1] { add(H(-1, y * 6, 2), 16 * hs, H(0, y * 9.4, -5), 15.2 * hs, .head, k: 8, up: U) }
        }

        // Ears: flaps that fold over at the corners of the head
        for y in [Float(1), -1] {
            let turned: Float = y * ear, e: Float = s.ears * min(1, 1 + 0.65 * turned), back = pose.earBack   // the far one looks smaller
            let toward: Float = min(max(face * 2, -1), 1), x: Float = folded ? 4 : -1 - 8 * turned * toward, edge: Float = folded ? 0.2 : -0.1
            flap = y > 0 ? 6 : 7
            layer = head + y * 0.1
            let over: Float = bull && face > 0 ? 3.35 : 1                                                     // a bulldog's hang in front of its cheeks
            layer += turned + 0.6 * face > edge ? over : -1
            let wide: Float = bull ? 16.8 : 16.5, top: Float = bull ? 13 : 14.5
            let bf: Float = x - 1 - 6 * back, bl: Float = y * (wide + 11.5 * e), bu: Float = top - 5 * e + 4 * back
            let cf: Float = x + 1 - 7 * back, cl: Float = y * (wide + 8.5 * e), cu: Float = top - 11.5 * e + 5 * back
            let a = H(x, y * wide, top), b = H(bf, bl, bu), c = H(cf, cl, cu), r: Float = 6.2 * e * hs
            let m = (a + b + c) * Float(1.0 / 3)
            add(a, 3 * hs, b, 3.8 * hs, .ear, k: 0, up: F); add(a, 3 * hs, c, 3.6 * hs, .ear, k: 3, up: F)
            add(b, 3.8 * hs, c, 3.6 * hs, .ear, k: 3, up: F); add(m, r, m, r, .ear, k: 3, up: F)
        }

        // Face: eyes like marbles, and a flat snout between them
        for y in [Float(1), -1] where !dark && !folded {                                                      // dark glasses hide them. The shader draws those of a pug with folds, and its nose
            let n: V3 = F * 0.92 + L * (y * 0.39), at: V3 = bull ? H(11.5, y * 11.2, 5.2) : H(10, y * 12.4, 1), seen = viewDir(n).z
            var above: Float = bull ? 3.45 : 2                                             // a bulldog's sit on top of its cheeks
            if depth(at) > depth(H(14, 0, -4)) + 3 { above = 4 }
            if face < 0 { above = 0.5 }                                                                       // from behind, the ears are in front of them
            layer = head + above + y * 0.1
            let wide: Float = s.accessory == .glasses ? 1.12 : 1, r: Float = 4.8 * s.eyeSize * wide * hs * smooth((seen + 0.04) * 8)
            if r > 0.5 { add(at, r, at, r, .eye, k: 0, up: n) }
        }
        let there: Float = face > -0.2 ? 1 : -1, lips: Float = -10.8 - 4 * pose.mouth
        layer = head + there * 3
        if bull { jowls(there, head) } else if folded {                                                       // a wide mask, with cheeks that hang over the chin, and the nose high up
            let chin: Float = -12.6 - 4 * pose.mouth
            add(H(14, 1.8, -2.4), 4.9 * hs, H(14, -1.8, -2.4), 4.9 * hs, .muzzle, k: 0, up: U)
            for y in [Float(1), -1] { add(H(13.5, y * 4, -6.5), 5.8 * hs, H(12.5, y * 6.6, -10.5), 6 * hs, .muzzle, k: 3, up: U) }
            add(H(12.5, 2, chin), 4.9 * hs, H(12.5, -2, chin), 4.9 * hs, .muzzle, k: 3, up: U)
        } else {
            add(H(12.5, 5.4, -8.5), 6.2 * hs, H(12.5, -5.4, -8.5), 6.2 * hs, .muzzle, k: 0, up: U)
            add(H(12.5, 0.4, -1.8), 5.6 * hs, H(12.5, -0.4, -1.8), 5.6 * hs, .muzzle, k: 4, up: U)
            add(H(11.5, 0.8, lips), 7 * hs, H(11.5, -0.8, lips), 7 * hs, .muzzle, k: 4, up: U)
        }
        let over: Float = dark || s.accessory == .glasses ? 4.5 : 3.6
        layer = head + (there > 0 ? over : -3.6)                                                              // glasses sit behind the nose
        let rise: Float = bull ? 4.5 : 0, tip: Float = bull ? 13 : 17       // a bulldog's nose lies flat between its eyes, so that it stays there when the head turns
        if !folded {
            add(H(tip, 1.7, rise - 1.5), 2.4 * hs, H(tip, -1.7, rise - 1.5), 2.4 * hs, .nose, k: 0, up: U)
            add(H(tip, 0, rise - 1.8), 2.8 * hs, H(tip, 0, rise - 3), 2.3 * hs, .nose, k: 2, up: U)
        }
        layer = head + (bull && there > 0 ? 2.95 : there * 3.5)
        let tongueRoot: Float = bull ? -11.7 : folded ? -9 : -11, tongueEnd: Float = (bull ? -10.2 : -11) - 6 * tongue, tongueOut: Float = bull ? 13.5 : folded ? 21 : 18
        if tongue > 0.05 { add(H(tongueOut, 0, tongueRoot), 2.7 * hs, H(tongueOut + 0.5, 0, tongueEnd), 2.9 * hs, .tongue, k: 0, up: U) }
        // Drool: a sticky thread from the corner of the mouth, thin in the middle, with a heavy drop at its end. At its longest it hangs three quarters of the way down. A bulldog's hangs from its jowls
        if bull {
            if there > 0 && !rolling { slobber(head, ear, time) }
        } else if pose.drool > 0.02 {
            let d: Float = min(pose.drool, 1), thread: Float = 1.5 - 0.7 * d, drop: Float = 2.1 + 0.9 * d
            let corner: Float = 4.3 * min(max(ear * 4, -1), 1) * (1 - 0.6 * pose.slurp), lip = folded ? H(20.5, corner * 1.1, -12) : H(17, corner, -12)
            let dx: Float = cos(time * 2.1) * d, dy: Float = sin(time * 2.7) * 1.5 * d, dz: Float = sin(time * 7) * 0.8 * d
            let fall: Float = (5.5 - lip.z) * 0.75, end = lip + V3(dx, dy, fall * d + dz)
            let share: Float = min(0.5, 7 / max(1, simd_length(lip - end))), above = simd_mix(end, lip, V3(repeating: share))
            layer = there > 0 ? head + 3.55 : -13.55                                                          // seen from behind, everything hides it
            add(lip, thread + 0.6, above, thread, .drool, k: 0); add(above, thread, end, drop, .drool, k: 2)
        }

        // Tail: a curl on the rump
        let big: Float = 7.8 * s.tail * (1 + (s.fluff - 1) * 0.15) * (1 - pose.tuck * 0.35)
        let wag: Float = pose.tailSide * 5 + pose.tailWave * sin(time * 6) * 2, aside: Float = 7 * min(max(left * 2, -1), 1)
        let curl = hip + V3(-rear * 0.9 - 5, aside + wag, 2 - 7 * up), rump = front < -0.25
        let root = rump ? curl : hip - V3(rear * 0.6, 0, 0), thin: Float = rump ? big : 4
        layer = rump ? 6 : -6
        add(root, thin, curl, big, .tail, k: 0, up: V3(-1, 0, 0)); tailBones.append(flat(curl))
        layer += 0.05
        if abs(left) > 0.3 {
            var last = curl
            for i in 0...8 {
                let t = Float(i) / 8, a: Float = t * 4.6 - 0.6, r: Float = big * (0.16 + 0.5 * t)
                let q = curl + V3(-cos(a) * r, 0, sin(a) * r)
                if i > 0 { stroke(last, q, 0.55) }
                last = q
            }
        }
    }

    /// The saliva of a bulldog gathers under the edge of each jowl and hangs down from there, as clear as glass: wide where it sticks to the lip, thin in the middle, and with a long slim drop at its end. There is always some of it. When nothing happens, one thread on each side sinks towards the ground and a third one follows, and now and then a drop lets go.
    func slobber(_ head: Float, _ ear: Float, _ time: Float) {
        let d: Float = min(pose.drool, 1)
        for y in [Float(1), -1] {
            let size: Float = smooth((y * ear + 0.75) * 4) * hs
            if size < 0.3 { continue }                                                                        // not on the far side
            let tip: V3 = y > 0 ? dripL : dripR, across: V3 = V3(ch, -sh, 0) * (-y * hs)                      // towards the mouth
            func edge(_ x: Float) -> V3 {
                let down: Float = (55 - x * x).squareRoot() - 0.4
                return tip + across * x - V3(0, 0, down * hs)
            }
            /// A thread or a short drop, and where it ends. It never goes into the ground.
            @discardableResult
            func hang(_ part: Part, _ x: Float, _ length: Float, _ big: Float, _ n: Float) -> V3 {
                let top = edge(x), share: Float = length / 16, fall: Float = max(0, min(length * hs, top.z - 2))
                let dx: Float = cos(time * 2.1 + n) * share, dy: Float = sin(time * 2.7 + n) * 1.5 * share, dz: Float = sin(time * 7 + n) * 0.6 * share
                let end = top + V3(dx, dy, dz - fall)
                if part == .slobber { add(top, 0.6 * size, end, big * size, part, k: 1.8); return end }
                let waist = simd_mix(top, end, V3(repeating: 0.35)), thin: Float = (0.6 - 0.25 * clamp01(length / 12)) * size
                add(top, 1.1 * size, waist, thin, part, k: 1.8); add(waist, thin, end, big * size, part, k: 0.8)
                return end
            }
            layer = head + (y > 0 ? 2.96 : 2.97)                                                              // it runs out from under the lip
            add(edge(-0.4), 0.7 * size, edge(4), 0.7 * size, .slobber, k: 0)
            if y > 0 { hang(.drool, 0, 5 + 9 * d, 1.15, 0); hang(.slobber, 3.8, 4.4, 0.95, 1); hang(.slobber, 6.9, 4.4, 0.7, 2); continue }
            hang(.drool, 0.2, 5.6 + 11 * d, 1.2, 3)
            var last = hang(.drool, 4.2, 4.4 + 3.4 * d, 1, 4)
            let fall: Float = time.truncatingRemainder(dividingBy: 2.3) / 0.55
            if d < 0.35 || fall > 1 { continue }
            last.z += (2 - last.z) * fall * fall; layer = head + 2.98
            add(last + V3(0, 0, 1.8 * hs), 0.35 * size, last, 0.65 * size, .slobber, k: 0)                    // the one that lets go
        }
    }

    /// The lower half of a bulldog's head. It is as round as a ball, and its bottom is the chin, so that the two have one outline. The mouth and its teeth are painted on it. The jowls are the cheeks: they lie on both sides of the mouth, without a line around them. They hang loose, and swing along behind the head.
    func jowls(_ there: Float, _ head: Float) {
        let open = gape, arch: Float = smooth(open / 0.35), jaw: Float = -9.6 - 4.5 * open
        layer = head
        for i in 0..<3 {
            let x: Float = Float(i) / 2, bend: Float = x * x, aside: Float = 0.1 + 8 * x
            let r: Float = (18 - 2.2 * bend) * hs, high: Float = 1.2 * bend - 4.2 - 2 * open                  // a little wider than high
            add(H(-1, aside, high), r, H(-1, -aside, high), r, .head, k: i == 0 ? 8 : 2, up: U)
        }
        layer = head + 2.9 * there
        add(H(9, 6, jaw), 14.6 * hs, H(9, -6, jaw), 14.6 * hs, .chin, k: 0, up: U)                            // where the mouth is. It ends where the head does
        let w = V3(camS * sh, camS * ch, camC), a = V3(w.x, w.y * cx + w.z * sx, w.z * cx - w.y * sx)
        let sky = V3(a.x * cy - a.z * sy, a.y, a.x * sy + a.z * cy)                                           // up on the screen, seen from the bulldog
        let hang: V3 = (U + sky) * (-0.5 * hs)
        layer = head + 3 * there
        add(H(12.5, 0.4, 1.2), 5.6 * hs, H(12.5, -0.4, 1.2), 5.6 * hs, .muzzle, k: 0, up: U)
        add(H(12.5, 6, -2.4), 4.6 * arch * hs, H(12.5, -6, -2.4), 4.6 * arch * hs, .muzzle, k: 1, up: U)
        for y in [Float(1), -1] {
            let loose: V3 = y > 0 ? pose.jowlL : pose.jowlR, aside: V3 = L * (y * hs)
            let cheek: V3 = H(9.5, y * (16 + open), -3)
            let half: V3 = hang * 2.5 + aside * open, whole: V3 = hang * (4.5 + open) + aside * (0.5 + 1.5 * open)
            let mid: V3 = cheek + half + loose * 0.4
            var tip: V3 = cheek + whole + loose
            let floor: Float = rolling ? 0 : max(0, 6.5 - tip.z)                                                // asleep, they lie on the ground
            tip += V3(0, 0, floor * 0.8) + aside * (floor * 0.35)
            if y > 0 { dripL = tip } else { dripR = tip }
            let full: Float = min(max(loose.z * 0.07, -0.5), 0.6) * hs                                        // pushed up they get thicker, pulled down thinner
            let cr: Float = 7.8 * hs, mr: Float = 7.7 * hs + full * 0.5, tr: Float = 7.4 * hs + full
            let lip: V3 = H(12.5, y * (5 + arch), -4.7 + 1.9 * arch), end: V3 = H(11, y * (14 + open), -3.6), lr: Float = (5.7 - 1.1 * arch) * hs      // open, the lips are one wide arch
            layer = head + 3 * there
            add(lip, lr, end, 5.2 * hs, .muzzle, k: 1.5, up: U)
            add(cheek, cr, mid, mr, .jowl, k: 3, up: U, t0: 0, t1: 0.5); add(mid, mr, tip, tr, .jowl, k: 2, up: U, t0: 0.5, t1: 1)
            layer = head                                                                                      // the same again as a part of the head, so that they have one outline
            add(cheek, cr, mid, mr, .head, k: 7, up: U); add(mid, mr, tip, tr, .head, k: 2, up: U)
        }
    }

    // ---- Things to wear on the head

    /// Hats and bows sit lower on the low head of a bulldog.
    func worn(_ f: Float, _ l: Float, _ u: Float) -> V3 { H(f, l, u - (bull ? 2.8 : 0)) }

    /// Glasses: a lens in front of each eye, a bar between them, and arms to the ears. Dark ones are cut off straight at the top.
    func glasses(_ dark: Bool, _ frame: Part, _ k: Float) {
        let f = viewDir(F), l = viewDir(L), u = viewDir(U), head: Float = depth(pose.head) > depth(pose.chest) ? 10 : -10
        let small: Float = (dark ? 2.6 : 2.4) + 4.9 * s.eyeSize, large: Float = 2.6 + 6.5 * s.eyeSize
        let r: Float = (pug ? min(10.2, large) : min(7.7, small)) * k, wide: Float = bull ? 11.2 : folded ? 11.6 : pug ? 12.4 : 8.2, high: Float = bull ? 5 : folded ? 1.7 : 1
        let snout: Float = s.animal == .fox ? 23 : s.animal == .dog ? 19 : s.animal == .bear ? 15 : 0
        for y in [Float(1), -1] {
            let at = pug ? H(11.5, y * wide, high) : H(19.6, y * wide, 0.6), seen: Float = f.z * 0.92 + l.z * y * 0.39
            var right: V3 = l * 0.9 - f * (0.43 * y), top: V3 = u, size: Float = r * hs
            if pug {                                                                                          // round from every side, like a pug's eyes
                let n: Float = sqrt(u.x * u.x + u.y * u.y + 1e-6)
                size *= smooth((seen + 0.04) * 8); right = V3(u.y / n, -u.x / n, 0); top = V3(u.x / n, u.y / n, 0)
            }
            let raised = depth(H(10, y * wide, 1)) > depth(H(14, 0, -4)) + 3
            var above: Float = dark ? 2.25 : raised ? 4.25 : 3.2                                              // the snout is in front of dark ones, and the nose in front of all
            if bull { above = 3.75 }                                                                          // a bulldog wears them on top of its cheeks
            if f.z < 0 { above = 0.75 }
            layer = head + above + y * 0.1
            if size > 0.5 && (pug || seen > -0.1) {
                add(at, 1.15 * hs, at, 1.15 * hs, .glass, k: 0, t0: frame == .line ? 1 : 0, t1: dark ? 1 : 0, near: 11)
                let last = out.prims.count - 1
                right *= size; top *= size
                out.prims[last].b += SIMD4<Float>(right, 0); out.prims[last].up = SIMD4<Float>(top, 0)
                let ahead: Float = smooth((f.z - l.z * y) * 5)
                if !pug && snout > 0 && ahead > 0 {                                                           // the end of a snout is in front of them, but from the side only of the far one
                    let root = flat(H(15, 0, -6.5)), end = flat(H(snout, 0, -7)), aside: Float = max(-0.7, min(0.7, l.z * y))
                    let big: Float = s.animal == .bear ? 0.01 : hs * ahead * (5.9 - aside)                    // a bear's has a colour of its own, so the shader sees where it is
                    out.prims[last].sh = SIMD4<Float>(root.x, root.y, end.x, end.y); out.prims[last].b.w = big; out.prims[last].info.w = snout > 20 ? big * 0.53 : big
                }
            }
            let shown: Float = l.z * y + f.z * 0.3
            layer = head + (shown > 0 ? 0.3 : -0.3)
            if pug {
                add(H(9, y * (wide + r * 0.8), high + 1 + r * 0.25), hs, folded ? H(3, y * 21, high + 5) : H(-4, y * 24, high + 5), hs, frame, k: 0, t0: 2)
            } else if shown > 0 {
                add(H(17.5 - r * 0.4, y * (wide + r * 0.9), 0.6 + r * 0.3), 1.1, H(1, y * 19.4, 3), 1.1, frame, k: 0)
            }
        }
        let across: Float = bull ? 3.95 : dark ? 2.5 : 3.4, thick: Float = (pug && frame == .line ? 2.3 : 1.2) * hs
        layer = head + (f.z > -0.2 ? across : -3.8)
        let inner: Float = wide - r * (dark ? 0.75 : 0.9), bar: Float = r * (dark ? 0.52 : 0.42) - 1.15
        let c = H(pug ? 13 : 21, 0, (pug ? high : 0.6) + bar), side = L * (inner * hs)
        add(c + side, thick, c - side, thick, frame, k: 0, t0: 2, near: 11)
    }

    /// A glass of juice, held between the paws. The glass is painted later. The straw belongs to the animal, so that its end can be in the mouth.
    func juice(_ k: Float) {
        let hold: V3 = simd_mix(pose.fl, pose.fr, V3(repeating: 0.5)) + V3(3, 0, 2)
        var at = flat(hold); at.y = min(at.y, out.mouth.y - 18)
        let low: Float = lowered(pose), up: Float = 1 - low, tilt: Float = max(-0.3, min(0.3, (pose.fl.z - pose.fr.z) / 19))
        let lean: Float = sh < 0 ? tilt : -tilt, c: Float = cos(lean), n: Float = sin(lean), side: Float = ch > 0 ? -1 : 1
        let cheek: Float = 2.4 * max(-1, min(1, viewDir(L).x * (at.x - out.mouth.x)))                         // a pug holds it under the cheek next to the glass
        let lips = s.animal == .picture ? out.mouth : flat(bull ? H(13.5, cheek, -5) : folded ? H(21, cheek, -7.4) : pug ? H(18.5, cheek, -8) : panda ? H(20.5, 0, -9) : H(17.4, 0, -7.4))
        // From here on, seen from the glass. Down, the straw leans on its rim.
        let dx: Float = lips.x - at.x, dy: Float = lips.y - at.y, mx: Float = dx * c + dy * n, my: Float = dy * c - dx * n
        let tip = V2(mx + (6.5 * side - mx) * low, my + (21 - my) * low), foot = V2(-2.5 * side, -7)
        func onScreen(_ q: V2) -> V2 { V2(at.x + (q.x * c - q.y * n) * k, at.y + (q.x * n + q.y * c) * k) }
        out.cup = at; out.lean = lean; out.tip = tip; out.foot = foot
        let a = onScreen(tip), b = onScreen(foot), top = viewDir(U)
        let x: Float = (a.x - b.x) * low + top.x * up * 9, y: Float = (a.y - b.y) * low + top.y * up * 9, l: Float = max(sqrt(x * x + y * y), 0.01)
        out.prims.append(Prim(a: SIMD4<Float>(a.x, a.y, 0, 2.2 * k), b: SIMD4<Float>(b.x, b.y, 0, 2.2 * k), sh: SIMD4<Float>(), up: SIMD4<Float>(x / l, y / l, 0, 0), info: SIMD4<Float>(Part.straw.rawValue, k, 0, 13.58)))
    }

    /// The Santa hat of a pug or a bulldog: the one of everybody else, a little bigger and leaning forward. It is painted right after the head, so the ears hang over it. `t0` above 0 tells the shader that it is round (1 is the pompom), and `t1` is the middle of the head inside it.
    func softHat(_ tilt: Float) {
        let size: Float = 1.07, c: Float = cos(-0.24), n: Float = sin(-0.24), on: Float = bull ? 16.3 : 17.5, mid: Float = bull ? 1.6 : 3
        layer = (depth(pose.head) > depth(pose.chest) ? 10 : -10) + 0.35
        func at(_ f: Float, _ l: Float, _ u: Float) -> V3 { let x: Float = (f * c - u * n) * size - 1, z: Float = on + (u * c + f * n) * size; return H(x, l * size, z) }
        func put(_ a: V3, _ ra: Float, _ b: V3, _ rb: Float, _ part: Part, _ k: Float, _ t: Float) { add(a, ra * size, b, rb * size, part, k: k, t0: t, t1: mid) }
        let wool: [Float] = [3.9, 4.5, 3.4, 4.3, 3.6, 4.5, 3.3, 4.2, 3.8, 4.5, 3.5, 4.4, 3.7, 4.2]      // a brim with soft bumps
        func rim(_ i: Int) -> V3 { let a: Float = Float(i) / 7 * .pi, f: Float = 1 - 10 * sin(a), l: Float = 12.5 * cos(a); return at(f, l, 0) }
        for i in 0..<14 { put(rim(i), wool[i], rim(i + 1), wool[(i + 1) % 14], .white, 0, 0.5) }
        let peak = at(-5, 4, 18.5); put(at(0, 0, 2.5), 11.9, peak, 5.5, .acc, 0, 0.5); put(peak, 5.5, at(-12, 14 + tilt, 19.5), 2.6, .acc, 1, 0.5)
        put(at(-13, 18 + tilt, 15.5), 4.8, at(-13, 18 + tilt, 15.6), 4.8, .white, 0, 1)
    }

    /// A paper cone with a pompom, a little to one side.
    func partyHat() {
        let sway: Float = 4.5 + sin(time * 2) * 0.7, wide: Float = pug ? 10.5 : 10
        let brim = pug ? worn(1, 1, 19.5) : H(4, 0, 16), tip = pug ? worn(-2, sway, 41) : H(2, sway, 44)
        layer = 22; add(brim, wide * hs, tip, 1.1 * hs, .hat, k: 0)
        layer = 24
        for y in [Float(1), -1] {
            let side: V3 = L * (y * 2.3) + U * 0.8
            add(tip + side * hs, 2.3 * hs, tip + U * (2.8 * hs), 2.3 * hs, .trim, k: 0.8)
        }
    }

    /// A big bow with dots, for somebody who is bored in style.
    func bigBow(_ k: Float) {
        let knot = worn(4, 0, 22), r: Float = hs * k, near: Float = 12 * clamp01(viewDir(F).z * 2)               // in front of the ears
        for y in [Float(1), -1] {
            func at(_ f: Float, _ l: Float, _ u: Float) -> V3 {
                let way: V3 = F * f + L * (l * y) + U * u
                return knot + way * r
            }
            let flap: Float = sin(time * 2.4 + y) * 0.5
            let a = at(0, 2, 0.3), top = at(-2, 15, 9.5 + flap), low = at(-1, 14, 0.5 - flap)
            layer = 22 + y * 0.1
            add(a, 2.2 * r, top, 5.2 * r, .ribbon, k: 2, near: near); add(a, 2.2 * r, low, 4.8 * r, .ribbon, k: 2, near: near)
            add(top, 5.2 * r, low, 4.8 * r, .ribbon, k: 2, near: near)
        }
        let front: V3 = knot + F * (2 * r), side: V3 = L * r
        layer = 23; add(front + side, 3.7 * r, front - side, 3.7 * r, .ribbon, k: 1, near: near)
    }

    if pug { drawPug() } else { bones() }

    // Accessories. Some games come with sunglasses or a big bow, which take the place of what is there.
    if tied { bigBow(pose.ribbon) }
    if dark || s.accessory == .glasses {
        let own = !dark || s.accessory == .sunglasses
        glasses(dark, own ? .acc : .line, own ? 1 : min(1.1, pose.shades))
    }
    switch s.accessory {
    case .none, .glasses, .sunglasses: break
    case .birthday: if !tied { partyHat() }
    case .ring, .silk: break       // for people only
    case .santa where tied: break
    case .collar, .bow:
        let n = simd_mix(pose.chest, pose.head, V3(repeating: pug ? 0 : panda ? 0.26 : 0.42)), f = simd_normalize(pose.head - pose.chest)      // a pug has no neck to speak of
        let fw = simd_normalize(V3(f.z, 0, -f.x) + V3(0.001, 0, 0)), loose: Float = 12.6 * max(s.chub, hs) * (panda ? 1.42 : 1), r: Float = pug ? cr * 1.02 : loose, deep: Float = pug || panda ? 1 : 0.9      // a panda's goes around its arms, too
        var prev = n + fw * r * deep
        for i in 1...10 {
            let a = Float(i) / 10 * 2 * .pi, q = n + (fw * cos(a) * deep + V3(0, 1, 0) * sin(a)) * r
            over(q, n, 5.3); add(prev, 2.6, q, 2.6, .acc, k: 0); prev = q
        }
        let c = n + fw * (r + 2.5) - f * 1; over(c, n, 6.3)
        if s.accessory == .collar { add(c - f * 2.5, 4, c - f * 3, 4, .white, k: 0) }
        else {
            for y in [Float(1), -1] { add(c + V3(0, y * 1, 0), 1.6, c + V3(0, y * 8.5, 0) + f * 0.5, 5, .acc, k: 0) }
            over(c, n, 7.3); add(c + fw * 2, 2.6, c + fw * 2, 2.5, .white, k: 0)
        }
    case .cape:
        // Three soft strands from the shoulders, close enough to read as one cloth.
        let back = simd_normalize(pose.hip - pose.chest), n = simd_mix(pose.chest, pose.head, V3(repeating: 0.3)), spine = simd_mix(pose.chest, pose.hip, V3(repeating: 0.5))
        over(spine + dorsal * hr, spine, 4.6)
        for y in [Float(0), -1, 1] {
            let flap = sin(time * (4 + 13 * wind) + y * 1.3) * (0.6 + 4.4 * wind)
            let a = n + V3(-3, y * 7, 3), b = simd_mix(pose.chest, pose.hip, V3(repeating: 0.55)) + dorsal * (hr + 1.5 + 5 * wind) + V3(0, y * 9, flap * 0.4)
            var c = pose.hip + dorsal * (hr + 0.5 + 9 * wind) + back * (6 + 10 * wind) + V3(0, y * 12, flap)
            var d = c + simd_mix(V3(-5, y * 2, -14), V3(-19, y * 3, 3) + V3(0, 0, -flap * 1.7), V3(repeating: wind))
            if !rolling { c.z = max(c.z, 7); d.z = max(d.z, 5) }
            add(a, 5, b, 5.5, .acc, k: 3); add(b, 5.5, c, 6, .acc, k: 3); add(c, 6, d, 5, .acc, k: 3)
        }
        let f = simd_normalize(pose.head - pose.chest), fw = simd_normalize(V3(f.z, 0, -f.x) + V3(0.001, 0, 0)), loose: Float = 12.4 * max(s.chub, hs) * (panda ? 1.42 : 1), r: Float = pug ? cr * 1.02 : loose, o = simd_mix(pose.chest, pose.head, V3(repeating: pug ? 0 : panda ? 0.26 : 0.4)), deep: Float = pug || panda ? 1 : 0.9
        var prev = o + fw * r * deep
        for i in 1...10 { let g = Float(i) / 10 * 2 * .pi, q = o + (fw * cos(g) * deep + V3(0, 1, 0) * sin(g)) * r; over(q, o, 5.3); add(prev, 2.8, q, 2.8, .acc, k: 0); prev = q }
    case .santa:
        let tilt: Float = sin(time * 2) * 2
        if pug && !folded { softHat(tilt); break }
        let on: Float = folded ? 2.6 : 0, near: Float = folded ? 9 * clamp01(-viewDir(F).z * 2) : 0
        layer = (depth(pose.head) > depth(pose.chest) ? 10 : -10) + 0.35                                      // a pug's ears hang over it
        let peak = H(-5, 4, 33 + on); var prev = H(1, 12.5, 14.5 + on)
        for i in 1...10 { let a = Float(i) / 10 * 2 * .pi, q = H(1 - 10 * sin(a), 12.5 * cos(a), 14.5 + on); add(prev, 3.6, q, 3.6, .white, k: 0, near: near); prev = q }
        add(H(0, 0, 17 + on), 11.5, peak, 5.5, .acc, k: 0); add(peak, 5.5, H(-12, 14 + tilt, 34 + on), 2.6, .acc, k: 1)
        add(H(-13, 18 + tilt, 30 + on), 4.8, H(-13, 18 + tilt, 30.1 + on), 4.8, .white, k: 0)
    }

    let snouty = s.animal == .fox || s.animal == .dog
    out.nose = flat(bull ? H(13, 0, 5.4) : folded ? H(22, 0, 1) : pug ? H(17, 0, 1) : snouty ? H(26, 0, -2.5) : panda ? H(22.5, 0, -4.4) : H(20, 0, -3))
    out.mouth = flat(bull ? H(13.5, 0, -7) : folded ? H(21, 0, -10) : pug ? H(17.5, 0, -10) : snouty ? H(24, 0, -9) : panda ? H(21.5, 0, -10) : H(18.4, 0, -8))
    if s.animal == .picture { let ahead: Float = ch > 0 ? 1 : -1; out.nose = V2(120 + 2 * ahead, 100); out.mouth = V2(120 + 12 * ahead, 80) }      // where an emoji has them
    if pose.straw > 0.02 { juice(pose.straw) }

    // Face frame, colours and switches for the shader
    let hc = proj(world(H(1.2, 0, 0)))
    let furC = NSColorCache.rgba(s.fur), lum = simd_dot(V3(furC.x, furC.y, furC.z), V3(0.3, 0.59, 0.11))
    out.u.headC = SIMD4(hc, R)
    out.u.headF = SIMD4(viewDir(F), 0); out.u.headL = SIMD4(viewDir(L), 0); out.u.headU = SIMD4(viewDir(U), 0)
    out.u.fur = furC; out.u.fur2 = NSColorCache.rgba(s.fur2); if s.isPanda { out.u.fur2.w = 2 }; out.u.eye = NSColorCache.rgba(s.eye); out.u.pupil = NSColorCache.rgba(s.pupil)
    out.u.eye.w = pose.lid; out.u.pupil.w = pose.gaze; out.u.headU.w = dark ? 1 : 0
    out.u.outline = NSColorCache.rgba(s.outline); out.u.inner = NSColorCache.rgba(s.inner); out.u.acc = NSColorCache.rgba(s.accessoryColor)
    let l3 = V3(furC.x, furC.y, furC.z)
    out.u.line = SIMD4(lum < 0.25 ? l3 + (V3(repeating: 1) - l3) * 0.26 : l3 * 0.72, 1)
    out.u.p1 = SIMD4(Float(s.pattern.rawValue), 3.4 * s.outlineWidth, eyes.rawValue, pose.eyeOpen)
    out.u.p2 = SIMD4(gape, spinner, s.nose ? 1 : 0, s.eyeSize)
    out.u.p3 = SIMD4(0.17 * shadow, s.pupilSize, Float(Animal.allCases.firstIndex(of: s.animal)!), bull ? 3 : folded ? 4 : pug ? 2 : 0)
    if pug {
        let snout = proj(world(H(12.5, 0, bull ? -4.5 : -7.5)))
        out.u.headF.w = snout.x - hc.x; out.u.headL.w = snout.y - hc.y
        if !folded { out.prims = out.prims.enumerated().sorted { ($0.element.info.w, $0.offset) < ($1.element.info.w, $1.offset) }.map { $0.element } }
    }
    out.u.view.z = Float(out.prims.count); out.u.view.w = time
    out.head = V2(hc.x, hc.y)
    let e1 = flat(H(-4, 13, 38)), e2 = flat(H(-4, -13, 38))
    out.earTop = V2(hc.x, max(e1.y, e2.y))
    let lead = clamp01((pose.fr.x - pose.fl.x) / 12 + 0.5)
    out.paw = flat(simd_mix(pose.fl, pose.fr, V3(repeating: lead)) + V3(5, 0, -4))
    out.bones.append(tailBones)
    out.bones.append([flat(pose.hip), flat(simd_mix(pose.hip, pose.chest, V3(repeating: 0.5))), flat(pose.chest), flat(neckEnd), flat(pose.head)])
    out.bones.append([flat(pose.head), flat(H(-2, 9, 14)), flat(H(-4, 13, 36))]); out.bones.append([flat(pose.head), flat(H(-2, -9, 14)), flat(H(-4, -13, 36))])
    return out
}

import AppKit
enum NSColorCache {
    private static var map: [String: SIMD4<Float>] = [:]
    static func rgba(_ h: String) -> SIMD4<Float> {
        if let c = map[h] { return c }
        if map.count > 400 { map.removeAll() }
        let c = NSColor(hex: h).rgba; map[h] = c; return c
    }
}
