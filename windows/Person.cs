using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;
using static M;

/// What the shader needs to know about a person. The same fields as in person.hlsl.
[StructLayout(LayoutKind.Sequential)]
struct Look { public V4 view, headC, headF, headL, headU, bodyC, bodyF, bodyL, bodyU, skin, hair, iris, vest, cloth, sash, gold, edge, eyes, lids, gaze, brows, mouth, lips, extra, ring, ringA, ringB, wheel, wheelA, wheelB, wind; }

/// What only a person has: a face that shows a mood, hands, and two burning wheels to fly on. Plain floats only, so the springs can walk over the memory.
[StructLayout(LayoutKind.Sequential)]
struct Mood
{
    public float eyeL, eyeR, iris, lidL, lidR, low, arch, slant, lookX, lookY, cross, stare;       // eyes: their size, how far the lids are open, the lower lid pushed up by a smile, the curve of a closed eye (1 = laughing, -1 = asleep), angry (+) or sad (-) lids, where they look, and the big round ones he has when he holds his breath or feels shy
    public float browL, browR, frownL, frownR;                                              // brows: how high, and angry (+) or sad (-)
    public float wide, smile, open, shift, smirk, teeth, tongue, puff, blush, tears, dizzy; // mouth: half its width, its curve, how far it is open, aside, one corner up, 1 = a few teeth, 2 = all of them, 3 = small pointed ones and 4 = round ones; and full cheeks
    public float gripL, gripR, pointL, pointR, palmL, palmR, tipL, tipR, kneeL, kneeR;      // hands: 0 = open, 1 = a fist, one finger that points, how far the palm is turned away from the body, and 1 = the fingers go straight up; knees: 0 = in front, 1 = to the side
    public float wheel, flat, scarf, stalk, belly;                                          // the size of his wheels, whether they stand under his feet (0) or lie flat below him (1), his long red silk behind him, a blade of grass between his lips, and how round his stomach is after a whole pot of soup
    public float wind, fire, heart, silk;                                                   // how far everything loose trails behind, how high the flames are, a heart between the hands, and his red ribbon around the pointer
    public static readonly Mood Rest = new Mood { eyeL = 1, eyeR = 1, iris = 0.95f, lidL = 0.92f, lidR = 0.92f, low = 0.02f, arch = 1, wide = 5.6f, smile = 1.3f, smirk = 0.25f, blush = 0.8f, gripL = 0.45f, gripR = 0.45f, wind = 0.1f, fire = 1, wheel = 1 };

    /// Every part of a mood follows its goal on a spring of its own, like the joints of a pose.
    public static unsafe void Spring(ref Mood a, ref Mood v, Mood goal, float rate, float dt)
    {
        int steps = Math.Max(1, (int)Math.Ceiling(dt * 240)); float h = dt / steps;
        fixed (Mood* pa = &a, pv = &v)
        {
            float* x = (float*)pa, u = (float*)pv, g = (float*)&goal; int n = sizeof(Mood) / 4;
            for (int i = 0; i < n; i++) { float w = i == n - 4 ? rate * 0.35f : rate; for (int s = 0; s < steps; s++) { u[i] = (u[i] + w * w * h * (g[i] - x[i])) / (1 + 1.6f * w * h); x[i] += u[i] * h; } }      // the wind takes its time
        }
    }
}

/// Something a person holds or plays with: what it is, for how long already, and its size while it appears.
struct Prop { public Plaything what; public float t, show; public bool fed; }

enum Stuff { skin = 0, hair, vest, cloth, sash, gold, red, face, paint }

/// Builds a person out of cones, balls and hoops, in the way Rig builds an animal. x: forward, y: left, z: up from the wheels. The head is made in the picture itself: right, up, and towards the viewer.
sealed class Person
{
    readonly RigFrame o = new RigFrame(); readonly Pose p; readonly Mood m; readonly Style s; readonly float ch, sh, cx, sx, cy, sy, hs, time; V3 C, F, L, U, ink; int shape;
    const float camS = 0.42f, camC = 0.9075f, pivot = 30; const int flat = 3;

    Person(Pose pose, Mood mood, Style style, float heading, float now)
    {
        p = pose; m = mood; s = style; time = now; hs = s.head; ch = cos(heading); sh = sin(heading); cx = cos(p.rollX); sx = sin(p.rollX); cy = cos(p.rollY); sy = sin(p.rollY); o.person = true;
    }
    V3 Rot(V3 v) { var a = new V3(v.x * cy + v.z * sy, v.y, -v.x * sy + v.z * cy); return new V3(a.x, a.y * cx - a.z * sx, a.y * sx + a.z * cx); }
    V3 Turn(V3 v) => new V3(v.x * ch - v.y * sh, v.x * sh + v.y * ch, v.z);
    /// A place on the body, as it is seen on the screen.
    V3 See(V3 q)
    {
        q.z -= pivot; q = Rot(q); q.z += pivot; q.x *= 1 - p.squash * 0.5f; q.y *= 1 - p.squash * 0.5f; q.z = q.z * (1 + p.squash) + p.lift; return Floor(q);
    }
    /// A place that stays where it is when the body turns over, such as the ground.
    V3 Floor(V3 q) { q = Turn(q); return new V3(q.x + Rig.OriginX, q.y * camS + q.z * camC + Rig.OriginY, -q.y * camC + q.z * camS); }
    V3 Way(V3 d) { d = Turn(Rot(d)); return new V3(d.x, d.y * camS + d.z * camC, -d.y * camC + d.z * camS); }
    /// Stickers show the face: the head is seen straight on, not from above.
    V3 Level(V3 d) { d = Turn(Rot(d)); return new V3(d.x, d.z, -d.y); }
    V3 H(float f, float l, float u) => C + (F * f + L * l + U * u) * hs;
    static float Dot(V3 a, V3 b) => a.x * b.x + a.y * b.y + a.z * b.z;

    // ---- shapes, already in the picture. Shapes that follow each other melt together, until Next() begins a new one.
    void Next() => shape++;
    void Cone(V3 a, float ra, V3 b, float rb, Stuff what, float soft = 0, float kind = 0, float cut = 0) => o.prims.Add(new Prim { a = new V4(a, ra), b = new V4(b, rb), sh = new V4(0, ink.x, ink.y, ink.z), up = new V4(0, 0, 0, soft), info = new V4((float)what, kind, cut, shape) });
    void Ball(V3 c, V3 x, V3 y, float z, Stuff what, float soft = 0, float kind = 0, float cut = 0) => o.prims.Add(new Prim { a = new V4(c, z), b = new V4(x, -1), up = new V4(y, soft), sh = new V4((float)Math.Pow(x.Length * y.Length * z, 1 / 3.0), ink.x, ink.y, ink.z), info = new V4((float)what, kind, cut, shape) });
    void Ball(V3 c, float r, Stuff what, float soft = 0, float kind = 0) => Ball(c, new V3(r, 0, 0), new V3(0, r, 0), r, what, soft, kind);
    void Hoop(V3 c, V3 axis, float r, float tube, Stuff what, float soft = 0, float kind = 0)
    {
        axis = axis.Unit; V3 a = Across(axis), b = V3.Cross(axis, a);
        o.prims.Add(new Prim { a = new V4(c, tube), b = new V4(a * r, -2), up = new V4(b * r, soft), sh = new V4(0, ink.x, ink.y, ink.z), info = new V4((float)what, kind, 0, shape) });
    }
    /// The colour of everything that is made of paint from now on.
    void Dip(string hex) { var c = Style.Vec(hex); ink = new V3(c.x, c.y, c.z); }
    /// Square to `axis`, and flat on the screen.
    static V3 Across(V3 axis) { float n = hypot(axis.x, axis.y); return n < 1e-3f ? new V3(1, 0, 0) : new V3(-axis.y / n, axis.x / n, 0); }
    /// What is left of `v` when everything along `d` is taken away.
    static V3 Beside(V3 v, V3 d) => v - d * Dot(v, d);
    /// The middle joint of an arm or a leg: `n` long from both ends, and pointing towards `way`.
    static V3 Joint(V3 a, V3 b, float n, V3 way)
    {
        V3 d = b - a; float l = max(d.Length, 0.01f); d *= 1 / l; way = Beside(way, d); float h = n * n - l * l / 4;
        return V3.Mix(a, b, 0.5f) + way * ((h > 0 ? (float)Math.Sqrt(h) : 0) / max(way.Length, 0.01f));
    }

    /// `spinner`: how far around the brightest spark is while the computer is busy, or below 0.
    public static RigFrame Build(Pose pose, Mood mood, Style s, float heading, float spinner = -1, float time = 0, float shadow = 1, Prop prop = default) => new Person(pose, mood, s, heading, time).Run(spinner, shadow, prop);

    /// Where a place on his body is in the picture, for the tests.
    public static V3 Spot(Pose pose, Style s, float heading, V3 at) => new Person(pose, Mood.Rest, s, heading, 0).See(at);
    /// One of his things on its own, in the middle of a square of 38. Everything that isn't a toy is his treat.
    public static RigFrame Alone(Plaything what, Style s)
    {
        var w = new Person(Moves.Stand, Mood.Rest, s, -PI / 2, 0); V3 mid = new V3(19, 19, 0), up;
        if (what == Plaything.shuttlecock) { up = new V3(0.45f, 1, 0.25f).Unit; w.Shuttlecock(mid - up * 9.5f - new V3(1.5f, 0, 0), up, 1.6f); }
        else if (what == Plaything.juice) { up = new V3(0, 1, 0.34f).Unit; w.Glass(mid - up * 12.5f - new V3(1, 0, 0), mid + up * 5 - new V3(1, 0, 0), 0.9f, mid + up * 15 + new V3(5.5f, 0, 0), 1.35f); }
        else if (what == Plaything.spear) { up = new V3(0.72f, 1, 0.1f).Unit; w.Spear(mid - up * 2, up, 0.5f, 0); }
        else if (what == Plaything.pig) w.Pig(mid + new V3(0, -9.2f, 0), 0.5f, 0.4f, 0, 0);
        else if (what == Plaything.soup) { up = new V3(0, 0.80f, 0.60f); w.Pan(mid + new V3(0, -1, 0), up, new V3(1, 0, 0), 0.63f, 1); }
        else if (what == Plaything.club) { up = new V3(0.70f, 0.71f, 0.05f).Unit; w.Club(mid - up * 13.8f, up, 0.49f); }
        else if (what == Plaything.pee) w.Pot(mid + new V3(0, -13.5f, 0), new V3(0.6f, 0.8f, 0), 0.92f, 0);
        else { up = new V3(0.62f, 1, 0.2f).Unit; w.Skewer(mid - up * 11.5f, up, 3, 1.2f); }
        ref Look k = ref w.o.look; k.headC = k.bodyC = new V4(mid, 1); k.headF = k.bodyF = new V4(0, 0, 1, 0); k.headL = k.bodyL = new V4(1, 0, 0, 0); k.headU = k.bodyU = new V4(0, 1, 0, 0); k.gold = Style.Vec("E3A32B"); k.edge = new V4(1, 1, 1, 1.5f); k.extra.z = -1; return w.o;
    }

    RigFrame Run(float spinner, float shadow, Prop prop)
    {
        float cyaw = cos(p.headYaw), syaw = sin(p.headYaw), cp = cos(p.headPitch), sp = sin(p.headPitch), cr = cos(p.headRoll), sr = sin(p.headRoll);
        V3 f = new V3(cyaw * cp, syaw * cp, sp), l0 = new V3(-syaw, cyaw, 0), u0 = V3.Cross(f, l0); F = Level(f); L = Level(l0 * cr + u0 * sr); U = Level(u0 * cr - l0 * sr); C = See(p.head);
        Body(); Head(); Wear(); Hold(prop); Wheels(); Sparks(spinner);

        V4 Vec(string hex) => Style.Vec(hex); float blink = p.eyeOpen;
        ref Look k = ref o.look; k.view.w = time; k.headC = new V4(C, hs); k.headF = new V4(F, clamp01(m.stare)); k.headL = new V4(L, 0); k.headU = new V4(U, 0);
        k.skin = Vec(s.fur); k.hair = Vec(s.fur2); k.iris = Vec(s.eye); k.vest = Vec(s.top); k.cloth = Vec(s.bottom); k.sash = Vec(s.belt); k.gold = Vec("E3A32B"); k.edge = Vec(s.outline); k.edge.w = 3.4f * s.outlineWidth;
        k.eyes = new V4(m.eyeL * s.eyeSize, m.eyeR * s.eyeSize, m.iris * s.pupilSize / 0.68f, clamp01(m.dizzy)); k.lids = new V4(clamp01(m.lidL * blink), clamp01(m.lidR * blink), m.low, m.arch); k.gaze = new V4(m.lookX, m.lookY, m.cross, m.slant); k.brows = new V4(m.browL, m.browR, m.frownL, m.frownR);
        k.mouth = new V4(max(m.wide, 0.8f), m.smile, max(m.open, 0), m.shift); k.lips = new V4(m.teeth, clamp01(m.tongue), m.puff, m.smirk); k.extra = new V4(max(m.blush, 0), clamp01(m.tears), spinner, 0.17f * shadow);
        V3 axis = Way(new V3(0, 0, 1));
        V2 up = new V2(-ch * m.wind + axis.x * 0.5f, 1 - sh * camS * m.wind); float n = max(hypot(up.x, up.y), 0.01f); k.wind = new V4(up.x / n, up.y / n, Rig.OriginX, Rig.OriginY);
        o.head = new V2(C.x, C.y); o.earTop = new V2(C.x, max(H(0, 19, 30).y, H(0, -19, 30).y)); V3 e = H(19, 0, -11.5f); o.nose = new V2(e.x, e.y); e = H(17.5f, 0, -17); o.mouth = new V2(e.x, e.y); e = See(p.fl.x > p.fr.x + 5 ? p.fl : p.fr.x > p.fl.x + 5 ? p.fr : V3.Mix(p.fl, p.fr, 0.5f)); o.paw = new V2(e.x, e.y);       // the hand that is in front
        o.bones.Add(new[] { Flat(See(p.hip)), Flat(See(p.chest)), Flat(C) }); foreach (var (a, b) in new[] { (p.chest, p.fl), (p.chest, p.fr), (p.hip, p.hl), (p.hip, p.hr) }) o.bones.Add(new[] { Flat(See(a)), Flat(See(b)) });
        return o;
    }
    static V2 Flat(V3 v) => new V2(v.x, v.y);

    /// The Wind Fire Wheels: one stands under each foot, and stays low when he lifts it. When he sits down, they go flat and shrink away. They always turn a little towards us, so that they look like wheels from every side, and they are always behind him: `back` is far enough away for that. Gold of kind 1 tells the shader what a wheel is.
    void Wheels()
    {
        float lie = clamp01(m.flat), size = clamp01(m.wheel), r = (7.6f + 2.6f * lie) * size; if (size < 0.05f) return;
        V3 mid = V3.Mix(p.hl, p.hr, 0.5f), along = new V3(mid.x - p.chest.x, mid.y - p.chest.y, 0); float far = along.Length, down = smooth((far - 14) / 8); mid = new V3((mid.x + p.chest.x) / 2, (mid.y + p.chest.y) / 2, -0.8f);
        foreach (float y in new[] { 1f, -1f })
        {
            V3 foot = y > 0 ? p.hl : p.hr, up = new V3(foot.x, foot.y, min(foot.z, 5) - 6 - r), beside = V3.Mix(new V3(0, 10.4f * y, 0), along * (-0.42f * y), down), at = See(V3.Mix(up, mid + beside, lie));
            V3 side = Way(new V3(0, y, 0)); float z = (float)Math.Sqrt(side.z * side.z + 0.3f); V3 axis = V3.Mix(new V3(side.x, -0.46f * z, z).Unit, Way(new V3(0, 0, 1)), lie).Unit, a = Across(axis) * r, b = V3.Cross(axis, a); float turn = frac(time * 0.55f + (y > 0 ? 0 : 0.4f));
            V3 back = at - new V3(0, 0, 60); Next(); Hoop(back, axis, r, 0.95f * size, Stuff.gold, 0, 1); for (int i = 0; i < 4; i++) { float q = (turn * -y + i / 4f) * 2 * PI; Ball(back + a * cos(q) + b * sin(q), 1.75f * size, Stuff.gold, 1.6f, 1); }
            V4 ring = new V4(at.x, at.y, lie, max(m.fire, 0) * size), ra = new V4(a, turn), rb = new V4(b, 0); if (y > 0) { o.look.ring = ring; o.look.ringA = ra; o.look.ringB = rb; } else { o.look.wheel = ring; o.look.wheelA = ra; o.look.wheelB = rb; }
        }
    }

    /// The computer is busy: a ring of sparks goes round above his head.
    void Sparks(float spinner)
    {
        if (spinner < 0) return; V3 at = C + new V3(0, 41 * hs, 0);
        for (int i = 0; i < 8; i++) { float q = i / 8f, k = 1 - frac(spinner - q); k *= k; Dip(k > 0.5f ? "FFD23E" : k > 0.15f ? "FF9A1F" : "E8532B"); Next(); Ball(at + new V3(sin(q * 2 * PI), cos(q * 2 * PI), 0) * 7, 1.1f + 1.3f * k, Stuff.paint, 0, 1); }
    }

    void Body()
    {
        V3 axis = (p.chest - p.hip).Unit, front = Beside(new V3(1, 0, 0.001f), axis).Unit, left = V3.Cross(axis, front); float w = s.chub;
        V3 At(V3 from, float f, float l, float u) => from + front * f + left * l + axis * u;
        V3 fv = Way(front), lv = Way(left), uv = Way(axis);
        o.look.bodyC = new V4(See(At(p.hip, 0, 0, 6)), 1 + clamp(m.belly, 0, 1.2f)); o.look.bodyF = new V4(fv, 0); o.look.bodyL = new V4(lv, 0); o.look.bodyU = new V4(uv, 0);

        float flatOut = clamp01((0.6f - abs(axis.z)) * 3), side = left.z > 0 ? 1 : -1;       // lying on his side, and which side is up
        // Legs: baggy trousers, gathered above bare feet
        float fat = clamp(m.belly, 0, 1.2f); Next(); Ball(See(At(p.hip, 2.5f * fat, 0, 0)), fv * (9.2f * w + 6 * fat), lv * (10.4f * w + 5 * fat), 7.6f + fat, Stuff.cloth); V3 shinL = default, shinR = default;
        foreach (float y in new[] { 1f, -1f })
        {
            V3 foot = y > 0 ? p.hl : p.hr, root = At(p.hip, 0, 5 * y, -1), knee = Joint(root, foot, 12, V3.Mix(new V3(1, 0.5f * y, 0.1f), new V3(0.15f, y, 0.25f), y > 0 ? m.kneeL : m.kneeR) + new V3(0.4f, 0, y == side ? 0.8f : 0) * flatOut) + new V3(0, 0, 1.5f), shin = (foot - knee).Unit;
            Cone(See(root), 7 * w, See(knee), 6.7f * w, Stuff.cloth, 6); Cone(See(knee), 6.7f * w, See(foot - shin * 5.5f), 3.6f, Stuff.cloth, 6, 1); if (y > 0) shinL = shin; else shinR = shin;
        }
        foreach (float y in new[] { 1f, -1f })
        {
            V3 foot = y > 0 ? p.hl : p.hr, shin = y > 0 ? shinL : shinR; float air = max(clamp01((foot.z - 5) / 6), flatOut); V3 down = V3.Mix(new V3(0, 0, -1), shin, air).Unit, toes = Beside(new V3(1, 0.14f * y, 0.35f * air), down).Unit, wide = V3.Cross(down, toes);
            Next(); Hoop(See(foot - down * 3.4f), Way(down), 2.5f, 1.2f, Stuff.red);
            Next(); Cone(See(foot - down * 3), 2.4f, See(foot + down * 0.8f), 2.5f, Stuff.skin); Ball(See(foot + toes * 3 + down * 1), Way(toes) * 5.4f, Way(wide) * -3, 2.3f, Stuff.skin, 3, 2);
        }

        // Tummy, vest and sash
        Next(); Ball(See(At(p.chest, -0.4f, 0, 0)), fv * 7.2f, lv * 9, 8.6f, Stuff.skin); Ball(See(At(p.hip, 0.8f + 6.5f * fat, 0, 6.5f + 0.5f * fat)), fv * (7.8f * w + 9.5f * fat), lv * (8.8f * w + 7.5f * fat), 8.5f + 6 * fat, Stuff.skin, 8);
        Next(); Ball(See(At(p.hip, -0.3f, 0, 13.5f)), fv * (9.4f * w + 7.5f * fat), lv * (10.6f * w + 9 * fat), 15.5f + fat, Stuff.vest, 0, 0, 1);
        Next(); Hoop(See(At(p.hip, 4 * fat, 0, 5.2f - 5 * fat)), (uv + fv * (0.22f * fat)).Unit, 9.3f * w + 8.5f * fat, 1.7f, Stuff.sash);
        V3 knot = At(p.hip, 10.4f * w + 12.5f * fat, 0, 4.6f - 9.5f * fat); Next(); foreach (float y in new[] { 1f, -1f }) Cone(See(knot), 1.5f, See(knot + left * (4.6f * y) + axis * 0.8f), 2.1f, Stuff.sash, 1.5f); Ball(See(knot), fv * 2, lv * 2.1f, 1.9f, Stuff.sash, 1.5f);
        foreach (float y in new[] { 1f, -1f }) Strand(See(knot + left * (0.8f * y) - axis * 0.5f), Way(left * (0.5f * y) - axis), 12.5f, 1.8f, Stuff.sash, 0.6f);

        // Arms
        V3 armL = default, armR = default, wayL = default, wayR = default;
        foreach (float y in new[] { 1f, -1f })
        {
            V3 hand = y > 0 ? p.fl : p.fr, root = At(p.chest, -0.3f, 8.2f * y, 3); float over = max(smooth((hand.z - root.z - 14) / 12), min(fat, 1)) * (1 - flatOut); root += (left * (3 * y) + front * 2) * (over * smooth((hand.z - root.z - 10) / 16)); float far = (hand - root).Length, big = 1 + 0.2f * clamp01((far - 22) / 16) * (1 - flatOut);       // a hand that is far up pulls the shoulder out of the vest. An arm that reaches far is only a little thicker, so that it still fits the other one
            V3 elbow = V3.Mix(Joint(root, hand, max(9.6f, 0.55f * over * far), V3.Mix(new V3(-0.5f, 0.8f * y, -0.6f), new V3(0.5f, y, 0.1f), over)), new V3(hand.x + 2.5f * axis.x - 6 * front.x, hand.y + 2.5f * axis.y - 6 * front.y, 3), y == side ? 0 : flatOut), dir = (hand - elbow).Unit;
            Next(); float wrist = 0.25f + 0.75f * big; Cone(See(root), 3.4f * big, See(elbow), 2.8f * big, Stuff.skin); Cone(See(elbow), 2.8f * big, See(hand), 2.1f * wrist, Stuff.skin, 3 * big); if (y > 0) { armL = V3.Mix(elbow, hand, 0.3f); wayL = dir; } else { armR = V3.Mix(elbow, hand, 0.3f); wayR = dir; }
            float up = clamp01(y > 0 ? m.tipL : m.tipR); V3 way = V3.Mix(dir, new V3(0.12f, 0, 1), up).Unit; if (y > 0) Hand(hand, way, y, m.gripL, m.pointL, m.palmL, wrist); else Hand(hand, way, y, m.gripR, m.pointR, m.palmR, wrist);
            Next(); Hoop(See(hand - dir * wrist), Way(dir), 2.5f * wrist, 0.85f * wrist, Stuff.gold);
        }

        // Neck, with his ring around it: a thin one, or the Qiankun Ring, which is thicker, wider and full of light
        V3 nape = At(p.chest, -0.4f, 0, 6); Next(); Cone(See(nape), 4.2f, C + U * (-17 * hs), 4.2f, Stuff.skin);
        if (s.accessory == Accessory.ring)
        {
            V3 at = See(At(p.chest, 1.9f, 0, 6.8f)), up = (uv * 0.87f + fv * 0.50f).Unit, a = Across(up), b = V3.Cross(up, a); float glow = 0.5f + 0.5f * sin(time * 3); const float r = 8.6f;
            Next(); Hoop(at, up, r, 1.55f, Stuff.gold); Dip(glow > 0.5f ? "FFE27A" : "FFD455"); Next(); Hoop(at + up * 1.1f, up, r + 0.45f, 0.5f + 0.15f * glow, Stuff.paint, 0, 7);
            Dip("D8342C"); for (int i = 0; i < 6; i++) { float q = i * PI / 3 + 0.5f; Next(); Ball(at + (a * cos(q) + b * sin(q)) * (r + 1.0f) + up * 0.3f, 0.85f, Stuff.paint, 0, 1); }
        }
        else { Next(); Hoop(See(At(p.chest, 0.9f, 0, 8.2f)), uv * 0.93f + fv * 0.36f, 6.7f, 1.15f, Stuff.gold); }
        if (s.accessory == Accessory.silk) Huntian(armL, wayL, armR, wayR);
        else if (m.scarf > 0.05f)           // a red scarf: around his neck, and both ends fly far behind him
        {
            float k = clamp01(m.scarf); V3 back = new V3(-ch, -sh * camS, 0.3f * sh); Next(); Hoop(See(At(p.chest, 0.2f, 0, 7.2f)), uv * 0.96f + fv * 0.26f, 8.2f, 2.1f * k, Stuff.red);
            foreach (float y in new[] { 1f, -1f })
            {
                V3 from = See(At(p.chest, -6, 4.5f * y, 7)), wave = new V3(-back.y, back.x, 0) * 1f; if (wave.Length < 0.5f) wave = wave.Unit * 0.5f; Next(); float wide = 1.8f * k;
                for (int i = 1; i <= 6; i++) { V3 to = from + back * (8.6f * k) + wave * (3.4f * k * sin(time * 9 - i * 1.15f + y)) + new V3(0, 1.3f - 0.5f * i + 0.8f * y, -1); float next = (i == 6 ? 1.1f : 2.7f - 0.1f * i) * k; Cone(from, wide, to, next, Stuff.red, 1.6f, flat); from = to; wide = next; }
            }
        }
    }

    /// The Huntian Ling, as he wears it in the film: a long flat ribbon that floats behind his head, comes back in a wide arch on both sides, lies over his arms, and floats away again. Waves run along it, and it turns over again and again. `armL`, `armR`: where it lies on them, and `wayL`, `wayR`: where they point.
    void Huntian(V3 armL, V3 wayL, V3 armR, V3 wayR)
    {
        float fly = clamp01(m.scarf); V3 nape = p.head + new V3(-21, 0, 5); const float half = 0.58f; const int n2 = 54;
        V3 Path(float k, float y)           // one half of it, without the waves: from behind his head, at 0, to the loose end, at 1
        {
            V3 arm = y > 0 ? armL : armR; float v = k < half ? k / half : (k - half) / (1 - half), n = 1 - v, a = n * n * n, b = 3 * n * n * v, c = 3 * n * v * v, d = v * v * v;
            if (k < half) return nape * a + (nape + new V3(-2, 48 * y, 2)) * b + (arm + new V3(-14 - 10 * fly, 50 * y, 16)) * c + arm * d + new V3(-22, 0, -13) * (4 * v * n * fly) + new V3(0, 0, 112 * v * v * n * n);
            return arm * a + (arm + new V3(3, 6 * y, -25)) * b + (arm + new V3(-8, 30 * y, -30)) * c + (arm + new V3(-12, 54 * y, -6)) * d + new V3(-30 * fly * v, 0, 5 * fly * v * v);
        }
        V3 Line(float k, float y)
        {
            bool arch = k < half; float v = arch ? k / half : (k - half) / (1 - half), high = arch ? 5 * smooth((v - 0.18f) * 2.2f) * smooth((1 - v) * 2.4f) : 6 * smooth(v * 2.2f), turn = v * (arch ? 11.5f : 10.5f) - time * 1.5f + 1.3f * y; V3 at = Path(k, y), on = Path(k + 0.01f, y) - Path(k - 0.01f, y), up = new V3(0, -on.z, on.y).Unit;
            at += up * (high * sin(turn)) + new V3(0.7f * high * cos(turn), 0, 0); at.z = max(at.z, 2 - p.lift); return See(at);
        }
        for (int side = 0; side < 2; side++)
        {
            float y = side == 0 ? 1 : -1; V3 from = Line(0, y); float Face(float k) => cos(k * 17 + 0.9f * y * min(k * 5, 1) + 0.6f * sin(time * 1.2f + k * 3)); float Wide(float f, float k) => (0.47f + 1.15f * (float)Math.Sqrt(f * f + 0.04f)) * (1 - 0.6f * smooth((k - 0.88f) / 0.12f)); float f0 = Face(0), w0 = Wide(f0, 0); Next();
            for (int i = 1; i <= n2; i++) { float k = i / (float)n2, f1 = Face(k), w1 = Wide(f1, k); V3 to = Line(k, y); o.prims.Add(new Prim { a = new V4(from, w0), b = new V4(to, w1), up = new V4(0.66f + 0.5f * f0, 0.66f + 0.5f * f1, 0, 0.8f), info = new V4((float)Stuff.red, 12, 0, shape) }); from = to; f0 = f1; w0 = w1; }
            Next(); Hoop(See(y > 0 ? armL : armR), Way(y > 0 ? wayL : wayR), 2.6f, 0.75f, Stuff.red);
        }
    }

    /// A palm, four fingers and a thumb. Without a turn the palm looks at the body and the thumb is in front, as with arms that hang down.
    void Hand(V3 wrist, V3 dir, float y, float grip, float point, float turn, float z)
    {
        V3 n0 = Beside(new V3(0.05f, -y, -0.25f), dir).Unit, t0 = V3.Cross(n0, dir) * y, n = n0 * cos(turn) + t0 * sin(turn), t = t0 * cos(turn) - n0 * sin(turn), palm = wrist + dir * (2.6f * z); grip = clamp01(grip);
        Ball(See(palm), Way(dir) * (3 * z), Way(t) * (2.7f * z), 2 * z, Stuff.skin, 2.5f * z);
        for (int i = 0; i < 4; i++)
        {
            float side = 1.5f - i, bend = 0.12f + 2.1f * grip * (i == 0 ? 1 - clamp01(point) : 1); V3 root = palm + (dir * (2.2f - abs(side) * 0.25f) + t * (side * 1.2f)) * z, way = (dir * cos(bend) + n * sin(bend) + t * (side * 0.16f * (1 - grip))).Unit;
            Cone(See(root), 0.98f * z, See(root + way * ((3.7f - abs(side - 0.5f) * 0.45f) * z)), 0.8f * z, Stuff.skin, 0.9f * z);
        }
        V3 thumb = palm + (t * 1.9f - dir * 0.8f) * z, to = V3.Mix(t * 0.85f + dir * 0.6f, dir * 0.75f + n * 0.75f - t * 0.1f, grip).Unit; Cone(See(thumb), 1.1f * z, See(thumb + to * (3.1f * z)), 0.88f * z, Stuff.skin, 1.2f * z);
    }

    /// Something loose, such as a ribbon: it begins in one direction and ends hanging down, trailing behind him, or swinging when he stops.
    void Strand(V3 from, V3 way, float length, float wide, Stuff what, float loose = 1)
    {
        V3 j = Turn(p.jowlL) * (0.06f * loose), end = (new V3(-ch * m.wind * loose + j.x, -1 + 0.6f * m.wind * loose - sh * camS * m.wind * loose + j.z * 0.5f, 0)).Unit; const int n = 4; Next(); float r = wide * 0.6f; V3 aside = new V3(end.y, -end.x, 0) * (way.x * end.y < way.y * end.x ? -0.5f : 0.5f);
        for (int i = 0; i < n; i++) { way = V3.Mix(way, (end + aside * (i == n - 1 ? 1 : 0)).Unit, 0.35f + 0.1f * i).Unit; V3 to = from + way * (length / n); float big = i == n - 1 ? wide * 0.7f : wide * (0.8f + 0.12f * i); Cone(from, r, to, big, what, 1.5f, flat); from = to; r = big; }
    }

    void Head()
    {
        float puff = max(0, m.puff);
        Next(); Ball(H(0, 0, -1), F * (18 * hs), L * (19 * hs), 20.5f * hs, Stuff.face);
        foreach (float y in new[] { 1f, -1f }) Ball(H(6, (8.5f + 0.5f * puff) * y, -12.2f - 3.3f * puff), F * ((9.8f + 1.5f * puff) * hs), L * ((9.9f - 0.5f * puff) * hs), (9 + 0.2f * puff) * hs, Stuff.face, 12);
        Ball(H(6.8f, 0, -17.6f - 1.4f * puff), F * (7.4f * hs), L * (8.5f * hs), 6 * hs, Stuff.face, 12); Ball(H(17.9f, 0, -11.7f), F * (2.5f * hs), L * (2.7f * hs), 2.1f * hs, Stuff.face, 4.5f);
        foreach (float y in new[] { 1f, -1f }) { Next(); V3 n = (F * 0.94f + L * (0.34f * y)).Unit, side = (L * (0.94f * y) - F * 0.34f).Unit; Ball(H(-0.5f, 20.5f * y, -7), n * (2.2f * hs), side * (5.2f * s.ears * hs), 6.4f * s.ears * hs, Stuff.skin, 0, 1); }

        // Hair: a cap that is open in front of the face, and what falls down behind the ears
        V3 j = p.jowlR * 0.35f; float back = 6 * m.wind;
        Next(); Ball(H(-1, 0, 3), F * (19.4f * hs), L * (20.3f * hs), 21 * hs, Stuff.hair, 0, 0, 1);
        Ball(H(-7.5f, 0, -8), F * (11.5f * hs), L * (17.6f * hs), 13 * hs, Stuff.hair, 14);
        for (int i = -3; i <= 3; i++) Cone(H(-7 - 3.5f * cos(i * 0.5f), i * 4.5f, -13), (5.6f - 0.35f * abs(i)) * hs, H(-7 - 2 * cos(i * 0.5f) - back + j.x, i * 5.8f + j.y, -28.5f + abs(i % 2) * 2.4f + back * 0.6f + max(0, j.z) * 0.5f), 0.7f * hs, Stuff.hair, 8);
        foreach (float y in new[] { 1f, -1f })
        {
            Next(); Cone(H(-1, 11 * y, 15), 4 * hs, H(-1.7f, 14.5f * y, 18.6f), 3.6f * hs, Stuff.hair); Ball(H(-2, 19 * y, 23), F * (7.2f * hs), L * (7.2f * hs), 7 * hs, Stuff.hair, 1.5f);
            Next(); Cone(H(-1.4f, 14.2f * y, 17.6f), 5 * hs, H(-1.6f, 15.6f * y, 19.2f), 5 * hs, Stuff.red); foreach (float n in new[] { 0f, 1f }) Strand(H(-3 - n, 16.5f * y, 16.5f), (L * (y * (1 + 0.5f * n)) - U * (0.1f + 0.5f * n) - F * 0.4f).Unit, (16 + 4 * n) * hs, 2 * hs, Stuff.red);
        }
    }

    /// Hats, glasses and what else one can put on in the settings.
    void Wear()
    {
        var w = s.accessory; float on = max(clamp01(p.shades), w == Accessory.sunglasses ? 1 : 0); string dye = s.accessoryColor;
        if (on > 0.05f || w == Accessory.glasses)
        {
            bool dark = on > 0.05f; float z = dark ? min(1, on * 1.6f) : 1, up = dark ? (1 - on) * 30 : 0, low = dark ? -9 : -5.6f; Dip(dark ? "17171C" : dye);
            foreach (float y in new[] { 1f, -1f })
            {
                V3 n = (F + L * (0.22f * y)).Unit, side = (L - F * (0.22f * y)).Unit, at = H(19.4f, 8.8f * y, (dark ? -11.2f : -7) + up); V3 On(float x, float h, float d = 0) => at + (side * (x * y) + U * h + n * d) * (hs * z);       // a place on this glass: away from the nose, up, and in front
                Next();
                if (dark)                   // sunglasses with a thick, straight frame, low on his nose
                {
                    void Bar(float x0, float h0, float r0, float x1, float h1, float r1) => Cone(On(x0, h0), r0 * hs * z, On(x1, h1), r1 * hs * z, Stuff.paint, 1.5f, 1);
                    Bar(-5.4f, 2.5f, 1.6f, 7, 3, 1.8f); Bar(-5.1f, 0.4f, 1.8f, 6.2f, 0.7f, 2); Bar(-4.4f, -1.4f, 1.8f, 5.4f, -1.2f, 2); Bar(-3.2f, -2.7f, 1.6f, 4, -2.7f, 1.7f);
                    Dip("40262B"); Next(); Ball(On(0.5f, -0.1f, 1.5f), side * (5.9f * hs * z), U * (3.4f * hs * z), 0.7f * hs * z, Stuff.paint, 0, 1); Dip("17171C");
                }
                else Hoop(at, n, 6.9f * hs, 0.75f * hs, Stuff.paint, 0, 1);
                Next(); Cone(dark ? On(7.4f, 3) : H(18.4f, 15.6f * y, -5.6f + up), 0.75f * hs * z, H(1, 20.6f * y, -4.6f + up), 0.7f * hs * z, Stuff.paint, 0, 1);
            }
            Next(); Cone(H(20.6f, 2.2f, low + up), 0.75f * hs * z, H(20.6f, -2.2f, low + up), 0.75f * hs * z, Stuff.paint, 0, 1);
        }
        if (w == Accessory.birthday)
        {
            Dip(dye); Next(); Cone(H(1, 0, 20), 7.6f * hs, H(0, 0, 41), 0.8f * hs, Stuff.paint, 0, 5); Dip("FAFAF7"); Next(); Ball(H(0, 0, 42.5f), 2.7f * hs, Stuff.paint, 0, 6);
        }
        if (w == Accessory.santa)
        {
            V3 j = p.jowlL * 0.3f; Dip(dye); Next(); Cone(H(0, 0, 21), 10.5f * hs, H(-3, 2, 33), 6.4f * hs, Stuff.paint); Cone(H(-3, 2, 33), 6.4f * hs, H(-7 + j.x, 12 + j.y, 36), 2.4f * hs, Stuff.paint, 5);
            Dip("FAFAF7"); Next(); Hoop(H(0, 0, 20.4f), U, 11.4f * hs, 2.9f * hs, Stuff.paint, 0, 6); Next(); Ball(H(-8.5f + 1.4f * j.x, 15.5f + 1.4f * j.y, 33 + j.z), 3.7f * hs, Stuff.paint, 0, 6);
        }
    }

    /// What is in his hands or in the air. It has the same clock as the pose.
    void Hold(Prop q)
    {
        if (m.heart > 0.05f)
        {
            float z = m.heart * (1 + 0.06f * sin(time * 9)); V3 at = See(V3.Mix(p.fl, p.fr, 0.5f) + new V3(4, 0, 3)); z *= 1.45f; V3 S(float x, float y, float n) => at + new V3(x * z, y * z, n * z); Dip("F0304A"); Next();
            foreach (float y in new[] { 1f, -1f }) { Ball(S(2.7f * y, 2, 0), 3.5f * z, Stuff.paint, 1.5f, 1); Cone(S(2.4f * y, 1.2f, 0), 3.2f * z, S(0, -5.4f, 0), 0.7f * z, Stuff.paint, 1.5f, 1); }
        }
        if (m.silk > 0.05f)                 // his red ribbon, tied to the pointer
        {
            V3 from = See(V3.Mix(p.fl, p.fr, 0.5f)), to = V3.Mix(from, Floor(new V3(33, 0, 1)), m.silk), was = from; Next();
            for (int i = 1; i <= 4; i++) { float k = i / 4f; V3 next = V3.Mix(from, to, k) + new V3(sin(time * 13 + k * 5) * 1.6f, -9 * k * (1 - k) + cos(time * 11 + k * 6) * 1.2f, 0) * (1 - k * k); Cone(was, 1.3f, next, 1.3f, Stuff.red, 1.5f, flat); was = next; }
            Next(); Hoop(to, new V3(0.2f, 1, 0.5f), 3, 1.1f, Stuff.red);
        }
        float turned = ch > 0 ? -1 : 1; V3 Over(V3 v) => new V3(v.x, v.y * turned, v.z);       // seen from the other side, he does everything with the other hand
        if (m.stalk > 0.05f)                // a blade of grass between his lips
        {
            float k = m.stalk, chew = sin(time * 3) * 1.2f; V3 lip = H(18.2f, 3 * turned, -17.4f), mid = H(23.5f, 9 * turned, -17 + 0.5f * chew), end = H(24, 18 * turned, -14.5f + 2 * chew); Dip("6FA83A"); Next(); Cone(lip, 0.45f, V3.Mix(lip, mid, k), 0.5f, Stuff.paint); Cone(V3.Mix(lip, mid, k), 0.5f, V3.Mix(lip, end, k), 0.35f, Stuff.paint, 1);
            Next(); Ball(V3.Mix(lip, end, 0.9f * k) + U * 0.8f, (end - mid).Unit * (3 * k), Across((end - mid).Unit) * (0.95f * k), 0.6f, Stuff.paint, 0, flat);
        }
        if (q.show < 0.03f) return;
        if (q.fed) { Haws(q); return; }
        switch (q.what)
        {
            case Plaything.shuttlecock: { Moves.Kick(q.t, out V3 at, out V3 up, out _, out _); Shuttlecock(See(Over(at)), Way(Over(up)).Unit, 1.35f * q.show); break; }
            case Plaything.juice: Drink(q); break;
            case Plaything.pee:
            {
                var l = Moves.Pee(q.t); V3 ahead = new V3(cos(Moves.PotAt), sin(Moves.PotAt), 0); float pot = l.pot * q.show;
                if (pot > 0.03f) Pot(new V3(Moves.PotFar * ahead.x + Rig.OriginX, Moves.PotFar * ahead.y * camS + Rig.OriginY, -Moves.PotFar * ahead.y * camC), ahead, 1.45f * pot, l.flow * q.show); break;
            }
            case Plaything.spear: { Moves.Spear(q.t, out V3 at, out V3 way, out float hot); Spear(See(Over(at)), Way(Over(way)).Unit, q.show, hot * q.show); break; }
            case Plaything.soup:        // it stands in front of him, then it is where his hands are, and at last it flies over his shoulder
            {
                var l = Moves.Soup(q.t); float z = q.show * l.pot * (1 - smooth((l.toss - 0.55f) / 0.45f)); if (z < 0.03f) break; Moves.Pan(l, Over(p.head), Moves.Aside((float)Math.Atan2(sh, ch)), out V3 at, out V3 up); at = Over(at); if (l.toss <= 0) at = V3.Mix(at, V3.Mix(p.fl, p.fr, 0.5f) - Over(Moves.Hold(up)), smooth((l.grab - 0.8f) / 0.2f));
                Pan(See(at), Way(Over(up)).Unit, Way(new V3(0, 1, 0)), z, 1 - clamp01((l.tip - 0.3f) / 1.2f)); break;
            }
            case Plaything.club: { Moves.Club(q.t, out _, out V3 way, out float slide, out float hit); V3 hand = ch > 0 ? p.fl : p.fr; Club(See(hand - Over(way) * slide), Way(Over(way)).Unit, q.show); if (hit >= 0) Dust(Over(new V3(hand.x, hand.y * turned, 0) + new V3(way.x, way.y, 0) * (Moves.Tip - 9)), hit, q.show); break; }
            case Plaything.pig: { Moves.Ride(q.t, out _, out float flap, out _, out float glad); Pig(See(new V3(0, 0, 2 + 15 * (1 - q.show))), 1.15f * q.show, flap, glad, time); break; }
        }
    }
    /// A pot of jade with a golden rim, low in front and high at the back. `low`: the place on the ground below it. `ahead`: where its back is, on the ground. `flow`: how much runs into it.
    void Pot(V3 low, V3 ahead, float z, float flow)
    {
        V3 To(float x, float y, float u) { var d = new V3(ahead.x * x - ahead.y * y, ahead.y * x + ahead.x * y, u); return new V3(d.x, d.y * camS + d.z * camC, -d.y * camC + d.z * camS) * z; } V3 At(float x, float y, float u) => low + To(x, y, u);
        V3 tilt = To(-0.55f, 0, 0.835f).Unit; const float r = 12;
        Dip("16804A"); Next(); foreach (var (x, y) in new[] { (-6f, 7f), (-6f, -7f), (8f, 0f) }) Cone(At(x, y, 6), 3 * z, At(x * 1.15f, y * 1.15f, 1.5f), 2.1f * z, Stuff.paint, 0, 1);
        Dip("22A062"); Next(); Ball(At(0, 0, 10.5f), To(12.5f, 0, 0), To(0, 13, 0), 7 * z, Stuff.paint, 0, 1); Ball(At(2, 0, 15.5f), To(0.835f * 11.5f, 0, 0.55f * 11.5f), To(0, 12, 0), 5 * z, Stuff.paint, 5, 1);
        V3 mid = At(-0.5f, 0, 21.5f); Dip("0B5A33"); Next(); Ball(mid, To(0.835f * r, 0, 0.55f * r), To(0, r, 0), 1.2f * z, Stuff.paint); Next(); Hoop(mid + tilt * (0.8f * z), tilt, r * z, 1.5f * z, Stuff.gold); Next(); Ball(At(0.835f * r + 0.5f, 0, 21.5f + 0.55f * r + 1.5f), 2.7f * z, Stuff.gold);
        if (flow < 0.05f) return;
        V3 from = At(-17.5f, 0, 18.5f), to = At(1 + 2 * flow, 0, 22); Dip("D6F1F5"); Next(); V3 was = from;       // a thin bow of water, and the drops where it lands
        for (int i = 1; i <= 6; i++) { float k = i / 6f; V3 next = V3.Mix(from, to, k) + new V3(0.3f * sin(time * 23 + k * 7), 5.5f * 4 * k * (1 - k), 0) * z; Cone(was, 0.8f * flow, next, 0.8f * flow, Stuff.paint, 0.6f, 1); was = next; }
        for (int i = 0; i < 3; i++) { float q = frac(time * 2.6f + i / 3f), way = (i - 1) * 4.5f; Next(); Ball(to + new V3(way * q, 5 * 4 * q * (1 - q) * 0.6f, 1) * z, 0.9f * flow * (1 - q) + 0.15f, Stuff.paint, 0, 1); }
    }
    /// A big old pot of bronze. `up`: where its opening points, `side`: where one of its two handles is, `soup`: how much is left in it.
    void Pan(V3 at, V3 up, V3 side, float z, float soup)
    {
        side = Beside(side, up).Unit; V3 fore = V3.Cross(side, up); float r = Moves.Kettle * z; V3 At(float x, float y, float u) => at + (fore * x + side * y + up * u) * r;
        Dip("6B5A3C"); Next(); foreach (float q in new[] { PI / 3, PI, -PI / 3 }) Cone(At(0.5f * cos(q), 0.5f * sin(q), -0.55f), 0.18f * r, At(0.60f * cos(q), 0.60f * sin(q), -0.80f), 0.13f * r, Stuff.paint);
        Dip("94805A"); Next(); Ball(At(0, 0, -0.10f), fore * r, side * r, 0.74f * r, Stuff.paint); Ball(At(0, 0, 0.36f), fore * (0.86f * r), side * (0.86f * r), 0.27f * r, Stuff.paint, 0.3f * r);
        Dip("6B5A3C"); foreach (float y in new[] { 1f, -1f }) { Next(); Hoop(At(0, 1.02f * y, 0.26f), (up * 0.5f + fore * 0.86f).Unit, 0.24f * r, 0.07f * r, Stuff.paint); }
        Next(); Hoop(At(0, 0, 0.12f), up, 0.99f * r, 0.06f * r, Stuff.paint); Dip("3A2D20"); Next(); Ball(At(0, 0, 0.70f), fore * (0.80f * r), side * (0.80f * r), 0.05f * r, Stuff.paint); Dip("B09A6E"); Next(); Hoop(At(0, 0, 0.72f), up, 0.82f * r, 0.105f * r, Stuff.paint);
        if (soup > 0.05f && up.z > -0.2f)
        {
            Dip("E8932F"); Next(); Ball(At(0, 0, 0.745f), fore * (0.73f * r * soup), side * (0.73f * r * soup), 0.05f * r, Stuff.paint, 0, 1);
            foreach (var (x, y, dye) in new[] { (0.25f, 0.30f, "F4E8C8"), (-0.28f, -0.22f, "6FAE3E"), (0.05f, -0.45f, "E2502B"), (-0.15f, 0.42f, "6FAE3E") }) { Dip(dye); Next(); Ball(At(x * soup, y * soup, 0.79f + 0.02f * sin(time * 3 + x * 9)), 0.095f * r * soup, Stuff.paint); }
        }
    }
    /// A club from the land of the marmots: twisted roots that grow into a fat head, tied up with rope and full of thorns, and cloth around the handle. `at`: the middle of the handle.
    void Club(V3 at, V3 way, float z)
    {
        V3 a = Across(way), b = V3.Cross(way, a); V3 On(float s) => at + way * (s * z); float Fat(float s) => s < 26 ? 2.7f + 1.5f * clamp01((s - 12) / 14) : s < 46 ? 4.2f + 7.8f * smooth((s - 26) / 20) : 12;
        Dip("7A5A38"); Next(); Ball(On(-9), 3 * z, Stuff.paint, 0, 10); Dip("A9A294"); Next(); Cone(On(-8), 2.5f * z, On(11), 2.7f * z, Stuff.paint, 0, 11);
        Dip("8B683F"); Next(); Cone(On(10), 2.4f * z, On(27), 4.4f * z, Stuff.paint, 0, 10); Cone(On(27), 4.4f * z, On(43), 11.1f * z, Stuff.paint, 3 * z, 10); Cone(On(43), 11.1f * z, On(Moves.Tip - 11.5f), 11.5f * z, Stuff.paint, 2 * z, 10);
        Dip("CDAA70"); foreach (var (s, x, y) in new[] { (29f, 0.1f, 0.1f), (37f, 0.3f, 0.2f), (43f, -0.38f, 0.1f), (50f, 0.34f, -0.25f), (58f, -0.2f, 0.25f) }) { Next(); Hoop(On(s), (way + a * x + b * y).Unit, (Fat(s) + 0.5f) * z, 1.15f * z, Stuff.paint, 0, 11); }
        Dip("F0E6D0"); for (int i = 0; i < 13; i++)
        {
            float s = 36 + i * 8.3f % 27, q = i * 2.4f + 0.3f; V3 n = a * cos(q) + b * sin(q); if (n.z < -0.25f) continue; float cap = s > 58 ? 0.72f : 1; V3 root = On(s) + n * ((Fat(s) * cap - 0.6f) * z); Next(); Cone(root, 1.75f * z, root + (n * 0.9f + way * (s > 58 ? 0.8f : 0.25f)) * (5.2f * z), 0.2f * z, Stuff.paint);
        }
    }
    /// What flies up when something heavy lands on the ground.
    void Dust(V3 on, float since, float z)
    {
        float q = clamp01(since / 0.75f); if (q >= 1) return; Dip("DDBE86"); for (int i = 0; i < 7; i++) { float a = i * 2 * PI / 7 + 0.4f, far = 5 + 19 * (1 - (1 - q) * (1 - q)); Next(); Ball(Floor(on + new V3(cos(a), sin(a), 0) * far + new V3(0, 0, 3 + (8 + i % 3 * 3) * q)), (6.4f - 1.6f * (i % 2)) * (1 - q * q) * z + 0.2f, Stuff.paint, 0, 6); }
    }
    /// The Fire-tipped Spear: a silver shaft, gold at both ends, a blade like a flame, and real flames when he thrusts. `at` is its middle.
    void Spear(V3 at, V3 way, float z, float hot)
    {
        V3 side = Across(way), top = at + way * (30 * z), low = at - way * (31 * z); Dip("DDE3EC"); Next(); Cone(low, 1.15f * z, top, 1.15f * z, Stuff.paint, 0, 1);
        Next(); Cone(top - way * (5 * z), 1.7f * z, top + way * (1.5f * z), 2.3f * z, Stuff.gold); Next(); Cone(low, 1.9f * z, low + way * (6 * z), 1.6f * z, Stuff.gold); Cone(low, 1.7f * z, low - way * (4.5f * z), 0.3f * z, Stuff.gold);
        Next(); Cone(top - way * (1 * z), 2.2f * z, top - way * (5.5f * z) + new V3(0, -3.5f * z, 0) + side * (1.8f * z), 1.6f * z, Stuff.red, 1); Cone(top - way * (1 * z), 2.2f * z, top - way * (5.5f * z) + new V3(0, -3.5f * z, 0) - side * (1.8f * z), 1.6f * z, Stuff.red, 1);
        Next(); Ball(top + way * (7 * z), way * (5.4f * z), side * (3.4f * z), 1.2f * z, Stuff.gold); Cone(top + way * (9 * z), 2.5f * z, top + way * (17.5f * z), 0.25f * z, Stuff.gold, 2); foreach (float y in new[] { 1f, -1f }) Cone(top + way * (3 * z) + side * (1.5f * z * y), 1.3f * z, top + way * (8 * z) + side * (5.4f * z * y), 0.25f * z, Stuff.gold, 1);
        if (hot < 0.05f) return;
        foreach (var (dye, big) in new[] { ("F2560F", 1f), ("FFC22E", 0.6f) })
        {
            Dip(dye); Next(); V3 fore = new V3(0, 0, big < 1 ? 3 : 0), from = top + way * (6 * z) + fore; Ball(from, 5.4f * big * hot, Stuff.paint, 0, 7);
            for (int i = -1; i <= 1; i++) { float beat = 0.75f + 0.35f * sin(time * 23 + i * 2.2f); Cone(from + way * (3 * hot), 4.6f * big * hot, from + way * ((21 - 6 * abs(i)) * hot * beat * (0.45f + 0.55f * big)) + side * (6.5f * i * hot * big) + new V3(0, 2.5f * hot, 0), 0.4f, Stuff.paint, 2.5f, 7); }
        }
    }
    /// The flying pig: fat, pink and always a little startled. Its ears are its wings. `low`: the place on the ground below it. `flap`: from -1 to 1. `glad`: it closes its eyes while somebody pats it.
    void Pig(V3 low, float z, float flap, float glad, float now)
    {
        V3 At(float x, float y, float u) => low + Way(new V3(x, y, u)) * z; V3 To(float x, float y, float u) => Way(new V3(x, y, u)) * z; bool shut = glad > 0.5f || frac(now * 0.23f + 0.5f) < 0.03f;
        Dip("F0A3AC"); Next(); Ball(At(-2, 0, 15), To(19, 0, 0), To(0, 18, 0), 15.5f * z, Stuff.paint, 0, flat); Ball(At(8, 0, 25), To(11, 0, 0), To(0, 13, 0), 12 * z, Stuff.paint, 9, flat); Ball(At(12, 0, 12), To(9, 0, 0), To(0, 12.5f, 0), 9.5f * z, Stuff.paint, 7, flat);
        foreach (float x in new[] { 8f, -9f }) foreach (float y in new[] { 1f, -1f }) { Next(); Cone(At(x, 8.5f * y, 5), 4 * z, At(x + 2 + 2 * sin(now * 7 + x + y), 10 * y, -3), 1.9f * z, Stuff.paint, 0, flat); }
        Next(); V3 was = At(-20, 0, 17); for (int i = 1; i <= 3; i++) { V3 to = At(-20 - 2.2f * i, 2.6f * sin(i * 2.1f), 17 + 2.4f * i + 1.4f * cos(i * 2.1f)); Cone(was, 1.4f * z, to, 1.1f * z, Stuff.paint, 1, flat); was = to; }
        foreach (float y in new[] { 1f, -1f })          // long ears, which beat like wings
        {
            Next(); V3 a = At(4, 9.5f * y, 32); float r = 3.4f; for (int i = 0; i < 4; i++) { float q = 0.55f + 0.75f * flap - 0.42f * i * (1 - 0.3f * flap); V3 b = a + To(-1.6f, y * cos(q) * 8.2f, sin(q) * 8.2f); float n = new[] { 4.6f, 4.8f, 3.8f, 1.6f }[i]; Dip(i == 0 ? "F0A3AC" : "E98C98"); Cone(a, r * z, b, n * z, Stuff.paint, 2, flat); a = b; r = n; }
        }
        Dip("E4707F"); Next(); Ball(At(20.5f, 0, 21.5f), To(0, 8.2f, 0), To(0.9f, 0, 7), 4 * z, Stuff.paint, 0, 0); Dip("6E2531"); foreach (float y in new[] { 1f, -1f }) { Next(); Ball(At(24.2f, 2.9f * y, 21.7f), To(0, 1.55f, 0), To(0.2f, 0, 3.3f), 0.9f * z, Stuff.paint); }
        foreach (float y in new[] { 1f, -1f })
        {
            if (shut) { Dip("6E2531"); Next(); V3 e = At(18.6f, 6.4f * y, 31); foreach (float x in new[] { 1f, -1f }) Cone(e + To(0.4f, 0, 0.9f), 0.65f * z, e + To(-0.6f, 2.9f * x, -0.8f), 0.55f * z, Stuff.paint, 0.5f); continue; }
            Dip("FFFFFF"); Next(); Ball(At(16.6f, 5.4f * y, 31.5f), 3.9f * z, Stuff.paint, 0, 1); Dip("2A1512"); Next(); Ball(At(20.1f, 5.1f * y, 31.8f), 1.5f * z, Stuff.paint, 0, 1);
        }
        float gape = 1 - 0.75f * glad; Dip("5A1822"); Next(); Ball(At(20.2f, 0, 10.6f), To(0, 4.3f, 0), To(0, 0, 2.7f * gape + 0.3f), 1.5f * z, Stuff.paint);
        Dip("2B2326"); foreach (float y in new[] { 1f, 0, -1f }) { Next(); Cone(At(9, y, 36), 0.7f * z, At(8 - abs(y), 3.4f * y, 42 - abs(y)), 0.25f * z, Stuff.paint); }
    }
    /// Four bright feathers on a heavy golden foot.
    void Shuttlecock(V3 at, V3 up, float z)
    {
        V3 a = Across(up), b = V3.Cross(up, a); Dip("D8342C"); Next(); Ball(at, a * (3.3f * z), b * (3.3f * z), 1.2f * z, Stuff.gold); Next(); Cone(at + up * (0.6f * z), 1.7f * z, at + up * (3.2f * z), 1.2f * z, Stuff.paint, 0, 1); int n = 0;
        foreach (var dye in new[] { "E83E8C", "2FA36B", "F6B21B", "2F8FD8" }) { float q = n++ * PI / 2 + 0.6f; V3 way = (up + (a * cos(q) + b * sin(q)) * 0.42f).Unit, mid = at + up * (2.6f * z) + way * (6.4f * z); Dip(dye); Next(); Ball(mid, way * (6.8f * z), Beside(new V3(-way.y, way.x, 0.2f), way).Unit * (2.5f * z), 0.8f * z, Stuff.paint, 0, 4); }
    }
    /// A tall glass between his hands. The straw is in his mouth, or leans on the rim when he has put the glass down.
    void Drink(Prop q)
    {
        Toys.Drink(q.t, out _, out float level, out float down); float z = q.show; V3 mid = V3.Mix(p.fl, p.fr, 0.5f) + new V3(2.6f, 0, 0.5f), up = new V3(-0.10f + 0.06f * down, 0, 1).Unit, low = See(mid - up * (6 * z)), top = See(mid + up * (6.5f * z)), way = (top - low).Unit;
        Glass(low, top, level, V3.Mix(H(18.6f, 0, -17), top + way * (11 * z) + Across(way) * 2, max(down, 1 - z)), z);
    }
    /// A glass, how full it is, a slice of orange on the rim, and a straw that ends at `tip`.
    void Glass(V3 low, V3 top, float level, V3 tip, float z)
    {
        V3 way = (top - low).Unit, a = Across(way), b = V3.Cross(way, a), foot = low + way * (4 * z);
        Dip("FF9A1F"); Next(); Cone(low, 3.7f * z, top, 4.9f * z, Stuff.paint, 0, 2, 2); o.prims[o.prims.Count - 1] = Filled(o.prims[o.prims.Count - 1], level);
        Dip("FFC45A"); Next(); Ball(top - way * (0.4f * z), a * (4.6f * z), b * (4.6f * z), 0.5f * z, Stuff.paint, 0, 7);
        Dip("FFFFFF"); Next(); Hoop(top, way, 4.8f * z, 0.5f * z, Stuff.paint, 0, 1); Dip("FFB02E"); Next(); Ball(top + a * (4.6f * z) + way * (1.2f * z), a * (3.2f * z), way * (3.2f * z), 0.8f * z, Stuff.paint, 0, 8);
        Dip("FFFFFF"); Next(); Cone(foot, 0.75f * z, tip, 0.75f * z, Stuff.paint, 0, 9); o.cup = Flat(top); o.tip = Flat(tip); o.foot = Flat(foot);
    }
    static Prim Filled(Prim q, float level) { q.up.x = level; return q; }
    /// Candied haws on a stick. There is one less after every bite.
    void Haws(Prop q)
    {
        Toys.Eat(q.t, out float bite, out float left); Moves.Haws(q.t, p, out V3 at, out V3 up); float z = q.show; V3 low = See(at), way = Way(up), lips = H(20.5f, 0, -17.5f); int n = (int)Math.Ceiling(left * 3 - 0.02f);
        if (n > 0 && bite > 0) low += (lips - (low + way * ((4.5f + 5.6f * n) * z))) * (0.85f * bite);
        // Nearer to us than his face, which changes nothing but what hides what: it must never fall into his cheek. Seen from behind, he hides it himself.
        low.z += max(0, C.z + 30 * hs - min(low.z, low.z + way.z * 20 * z)) * smooth((F.z + 0.3f) / 0.3f); if (q.t < 5.5f) Skewer(low, way, n, z);
    }
    void Skewer(V3 low, V3 way, int n, float z)
    {
        Dip("D9A766"); Next(); Cone(low - way * (5 * z), 0.7f * z, low + way * ((n > 0 ? 20 : 12) * z), 0.6f * z, Stuff.paint);
        Dip("D81E2C"); for (int i = 0; i < n; i++) { Next(); Ball(low + way * ((6 + 5.6f * i) * z), 3.5f * z, Stuff.paint, 0, 1); }
    }
}
