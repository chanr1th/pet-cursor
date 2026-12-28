using System;
using System.Collections.Generic;
using System.Linq;
using System.Runtime.InteropServices;
using static M;

[StructLayout(LayoutKind.Sequential)]
struct Prim             // one rounded bone, already projected to the screen
{
    public V4 a, b;     // x, y, depth, radius
    public V4 sh;       // shadow end points on the ground
    public V4 up;       // "back of the cat" direction in view space, w = blend softness
    public V4 info;     // part, t0, t1, which ear (1 or -1)
}
[StructLayout(LayoutKind.Sequential)]
struct Uniforms
{
    public V4 view, headC, headF, headL, headU, fur, fur2, eye, pupil, outline, line, inner, acc;
    public V4 p1;       // pattern, outline width, eye mode, eye open
    public V4 p2;       // mouth, spinner (-1 = none), nose, eye size
    public V4 p3;       // shadow alpha, pupil size, animal, 2 = drawn as a pug, 3 = as a bulldog
}
enum Part { body = 0, neck, head, foreleg, forelow, hindleg, hindlow, paw, ear, tail, acc, white, muzzle, tongue, eye, line, nose, drool, glass, hat, trim, ribbon, straw }

sealed class RigFrame
{
    public List<Prim> prims = new List<Prim>(80);
    public Uniforms u;
    public V2 head, earTop, paw, nose, mouth;
    public V2 cup, tip, foot; public float lean;       // a glass of juice: its middle on the screen, both ends of its straw as seen from there, and how it leans
    public List<V2[]> bones = new List<V2[]>();
}

/// Canvas: 240 x 220 units, ground point of the cat at (120, 58), y up.
sealed class Rig
{
    public const float CanvasW = 240, CanvasH = 220, OriginX = 120, OriginY = 58;
    const float camS = 0.42f, camC = 0.9075f;       // camera looks down about 25 degrees
    public static V2 ProjectGround(float x, float y) => new V2(x, y * camS);

    readonly RigFrame o = new RigFrame();
    Pose pose; readonly float ch, sh, cx, sx, cy, sy; readonly bool rolling;
    V3 F, L, U; float hs;

    Rig(Pose p, float heading)
    {
        pose = p; ch = cos(heading); sh = sin(heading); cx = cos(p.rollX); sx = sin(p.rollX); cy = cos(p.rollY); sy = sin(p.rollY);
        rolling = abs(p.rollX) > 0.01f || abs(p.rollY) > 0.01f;
    }
    V3 Rot(V3 v) { if (!rolling) return v; var a = new V3(v.x * cy + v.z * sy, v.y, -v.x * sy + v.z * cy); return new V3(a.x, a.y * cx - a.z * sx, a.y * sx + a.z * cx); }
    V3 World(V3 q)
    {
        const float pivot = 23;
        q.z -= pivot; q = Rot(q); q.z += pivot;
        q.x *= 1 - pose.squash * 0.5f; q.y *= 1 - pose.squash * 0.5f; q.z = q.z * (1 + pose.squash) + pose.lift;
        return new V3(q.x * ch - q.y * sh, q.x * sh + q.y * ch, q.z);
    }
    V3 ViewDir(V3 d) { var q = Rot(d); var w = new V3(q.x * ch - q.y * sh, q.x * sh + q.y * ch, q.z); return new V3(w.x, w.y * camS + w.z * camC, -w.y * camC + w.z * camS); }
    static V3 Proj(V3 w) => new V3(w.x + OriginX, w.y * camS + w.z * camC + OriginY, -w.y * camC + w.z * camS);
    static V2 Ground(V3 w) => new V2(w.x + w.z * 0.24f + OriginX, (w.y - w.z * 0.02f) * camS + OriginY - 1);
    V2 Flat(V3 p) { var q = Proj(World(p)); return new V2(q.x, q.y); }
    V3 H(float f, float l, float u) => pose.head + (F * f + L * l + U * u) * hs;

    void Add(V3 a, float ra, V3 b, float rb, Part part, float k, V3? up = null, float t0 = 0, float t1 = 1, float side = 0, float near = 0)
    {
        V3 wa = World(a), wb = World(b); V2 ga = Ground(wa), gb = Ground(wb);
        V3 pa = Proj(wa), pb = Proj(wb); pa.z += near; pb.z += near;        // `near` wins from what is just in front of it
        o.prims.Add(new Prim { a = new V4(pa, ra), b = new V4(pb, rb), sh = new V4(ga.x, ga.y, gb.x, gb.y), up = new V4(ViewDir(up ?? new V3(0, 0, 1)), k), info = new V4((float)part, t0, t1, drawn ? layer : side) });
    }
    void Leg(V3 root, V3 paw, bool front)
    {
        var knee = V3.Mix(root, paw, 0.52f) + new V3(front ? -2 : 4, 0, 0); var foot = paw + new V3(3.2f, 0, 0);
        Add(root, front ? 8 : 9.4f, knee, 6.7f, front ? Part.foreleg : Part.hindleg, 6, t1: 0.5f);
        Add(knee, 6.7f, paw, 6, front ? Part.forelow : Part.hindlow, 4, t0: 0.5f);
        Add(paw, 6.2f, foot, 6, Part.paw, 2);
        o.bones.Add(new[] { Flat(root), Flat(knee), Flat(paw), Flat(foot) });
    }

    public static RigFrame Build(Pose pose, Style s, float heading, EyeMode eyes, float spinner, float time, float shadow = 1) => new Rig(pose, heading).Run(s, eyes, spinner, time, shadow);

    RigFrame Run(Style s, EyeMode eyes, float spinner, float time, float shadow)
    {
        bool pug = s.Pug, dark = pose.shades > 0.5f || s.accessory == Accessory.sunglasses, tied = pose.ribbon > 0.3f; if (pug) Breathe(eyes, time);

        // Torso and head frame
        var axis = (pose.chest - pose.hip).Unit;
        var dorsal = (new V3(-axis.z, 0, axis.x) + new V3(0, 0, 0.001f)).Unit;
        float hr = pose.hipR * s.chub, cr = pose.chestR * s.chub;
        float cyaw = cos(pose.headYaw), syaw = sin(pose.headYaw), cp = cos(pose.headPitch), sp = sin(pose.headPitch), cr2 = cos(pose.headRoll), sr = sin(pose.headRoll);
        F = new V3(cyaw * cp, syaw * cp, sp); V3 L0 = new V3(-syaw, cyaw, 0), U0 = V3.Cross(F, L0);
        L = L0 * cr2 + U0 * sr; U = U0 * cr2 - L0 * sr; hs = s.head * 1.1f;
        var neckEnd = V3.Mix(pose.chest, pose.head, 0.6f);
        float R = 19 * hs; var tail = new List<V2> { Flat(pose.hip) };
        if (pug) LevelHead();
        if (pug) Pug(s, eyes, time, dorsal, tail, dark); else Bones(s, time, dorsal, hr, cr, neckEnd, tail);

        // Accessories. Some games come with sunglasses or a big bow, which take the place of what is there.
        if (tied) Ribbon(time, pose.ribbon);
        bool own = !dark || s.accessory == Accessory.sunglasses;
        if (dark || s.accessory == Accessory.glasses) Glasses(s, dark, own ? Part.acc : Part.line, own ? 1 : min(1.1f, pose.shades));
        if (s.accessory == Accessory.collar || s.accessory == Accessory.bow)
        {
            V3 n = V3.Mix(pose.chest, pose.head, pug ? 0 : 0.42f), f = (pose.head - pose.chest).Unit, fw = (new V3(f.z, 0, -f.x) + new V3(0.001f, 0, 0)).Unit;
            float r = pug ? cr * 1.02f : 12.6f * max(s.chub, hs), deep = pug ? 1 : 0.9f; var prev = n + fw * (r * deep);
            for (int i = 1; i <= 10; i++) { float a = i / 10f * 2 * PI; var q = n + (fw * (cos(a) * deep) + new V3(0, 1, 0) * sin(a)) * r; Over(q, n, 5.3f); Add(prev, 2.6f, q, 2.6f, Part.acc, 0); prev = q; }
            var c = n + fw * (r + 2.5f) - f; Over(c, n, 6.3f);
            if (s.accessory == Accessory.collar) Add(c - f * 2.5f, 4, c - f * 3, 4, Part.white, 0);
            else
            {
                foreach (float y in new[] { 1f, -1f }) Add(c + new V3(0, y, 0), 1.6f, c + new V3(0, y * 8.5f, 0) + f * 0.5f, 5, Part.acc, 0);
                Over(c, n, 7.3f); Add(c + fw * 2, 2.6f, c + fw * 2, 2.5f, Part.white, 0);
            }
        }
        else if (s.accessory == Accessory.birthday && !tied) PartyHat(time);
        else if (s.accessory == Accessory.santa && !tied)
        {
            float tilt = sin(time * 2) * 2, brim = pug ? 17.5f : 14.5f; var prev = H(1, 12.5f, brim); layer = 23;
            for (int i = 1; i <= 10; i++) { float a = i / 10f * 2 * PI; var q = H(1 + 10 * -sin(a), 12.5f * cos(a), brim); Add(prev, 3.6f, q, 3.6f, Part.white, 0); prev = q; }
            layer = 22; Add(H(0, 0, pug ? 24.5f : 17), pug ? 10 : 11.5f, H(-5, 4, 33), 5.5f, Part.acc, 0);
            Add(H(-5, 4, 33), 5.5f, H(-12, 14 + tilt, 34), 2.6f, Part.acc, 1);
            layer = 24; Add(H(-13, 18 + tilt, 30), 4.8f, H(-13, 18 + tilt, 30.1f), 4.8f, Part.white, 0);
        }

        bool snout = s.animal == Animal.fox || s.animal == Animal.dog; o.nose = Flat(pug ? H(17, 0, 1) : snout ? H(26, 0, -2.5f) : H(20, 0, -3)); o.mouth = Flat(pug ? H(17.5f, 0, -10) : snout ? H(24, 0, -9) : H(18.4f, 0, -8));
        if (s.animal == Animal.picture) { float ahead = ch > 0 ? 1 : -1; o.nose = new V2(120 + 2 * ahead, 100); o.mouth = new V2(120 + 12 * ahead, 80); }       // where an emoji has them
        if (pose.straw > 0.02f) Juice(s, pose.straw);

        // Face frame, colours and switches for the shader
        var hc = Proj(World(H(1.2f, 0, 0))); var fur = Style.Vec(s.fur); float lum = fur.x * 0.3f + fur.y * 0.59f + fur.z * 0.11f;
        float Line(float x) => lum < 0.25f ? x + (1 - x) * 0.26f : x * 0.72f;
        o.u.headC = new V4(hc, R); o.u.headF = new V4(ViewDir(F), 0); o.u.headL = new V4(ViewDir(L), 0); o.u.headU = new V4(ViewDir(U), 0);
        o.u.fur = fur; o.u.fur2 = Style.Vec(s.fur2); o.u.eye = Style.Vec(s.eye); o.u.pupil = Style.Vec(s.pupil); o.u.eye.w = pose.lid; o.u.pupil.w = pose.gaze; o.u.headU.w = dark ? 1 : 0;
        o.u.outline = Style.Vec(s.outline); o.u.inner = Style.Vec(s.inner); o.u.acc = Style.Vec(s.accessoryColor);
        o.u.line = new V4(Line(fur.x), Line(fur.y), Line(fur.z), 1);
        o.u.p1 = new V4((int)s.pattern, 3.4f * s.outlineWidth, (int)eyes, pose.eyeOpen);
        o.u.p2 = new V4(pose.mouth, spinner, s.nose ? 1 : 0, s.eyeSize);
        o.u.p3 = new V4(0.17f * shadow, s.pupilSize, (int)s.animal, pug ? s.bull ? 3 : 2 : 0);
        if (pug)
        {
            var flat = Proj(World(H(12.5f, 0, -7.5f))); o.u.headF.w = flat.x - hc.x; o.u.headL.w = flat.y - hc.y;
            o.prims = o.prims.OrderBy(x => x.info.w).ToList();
        }
        o.u.view.z = o.prims.Count; o.u.view.w = time;
        o.head = new V2(hc.x, hc.y); o.earTop = new V2(hc.x, max(Flat(H(-4, 13, 38)).y, Flat(H(-4, -13, 38)).y));
        o.paw = Flat(V3.Mix(pose.fl, pose.fr, clamp01((pose.fr.x - pose.fl.x) / 12 + 0.5f)) + new V3(5, 0, -4));
        o.bones.Add(tail.ToArray());
        o.bones.Add(new[] { Flat(pose.hip), Flat(V3.Mix(pose.hip, pose.chest, 0.5f)), Flat(pose.chest), Flat(neckEnd), Flat(pose.head) });
        o.bones.Add(new[] { Flat(pose.head), Flat(H(-2, 9, 14)), Flat(H(-4, 13, 36)) }); o.bones.Add(new[] { Flat(pose.head), Flat(H(-2, -9, 14)), Flat(H(-4, -13, 36)) });
        return o;
    }

    /// Every other animal: bones in one coat of fur.
    void Bones(Style s, float time, V3 dorsal, float hr, float cr, V3 neckEnd, List<V2> tail)
    {
        Add(pose.hip, hr, pose.chest, cr, Part.body, 0, dorsal);
        Add(pose.chest, cr * 0.92f, neckEnd, 13 * hs, Part.neck, 9, dorsal);
        Add(H(-1.5f, 0, 2), 18 * hs, H(3, 0, -3), 16 * hs, Part.head, 8, U);
        bool fox = s.animal == Animal.fox;
        if (fox || s.animal == Animal.dog) Add(H(8, 0, -6), 10 * hs, H(fox ? 23 : 19, 0, -7), (fox ? 3.2f : 7) * hs, Part.muzzle, 5, U);
        if (s.animal == Animal.bear) Add(H(8, 0, -6), 9 * hs, H(15, 0, -6), 7 * hs, Part.muzzle, 3, U);

        // Ears
        float e = s.ears, back = pose.earBack;
        foreach (float side in new[] { 1f, -1f })
        {
            if (s.animal == Animal.bunny)
            {
                float flop = 0.12f + back * 0.7f;
                V3 mid = H(-3 - 18 * flop, side * 9, 12 + 22 * e), tip = H(-4 - 46 * flop, side * (11 + 6 * flop), 10 + 46 * e * (1 - flop * 0.5f));
                Add(H(-1, side * 7, 11), 6, mid, 7.2f, Part.ear, 5, F, 0, 0.5f, side);
                Add(mid, 7.2f, tip, 3.6f, Part.ear, 3, F, 0.5f, 1, side);
            }
            else if (s.animal == Animal.bear) Add(H(-2, side * 12, 12), 7 * e, H(-3 - 4 * back, side * 14, 17), 7 * e, Part.ear, 2, F, side: side);
            else if (s.animal == Animal.dog)
            {
                Add(H(-2, side * 13, 12), 6, H(-3 - 6 * back, side * 20, 6), 7.5f * e, Part.ear, 3, F, t1: 0.5f, side: side);
                Add(H(-3 - 6 * back, side * 20, 6), 7.5f * e, H(-2 - 12 * back, side * 21, 6 - 15 * e), 6 * e, Part.ear, 2, F, t0: 0.5f, side: side);
            }
            else
            {   // Two bones, wide in the middle, for a leaf shape instead of a spike.
                float tall = (24 - 6 * back) * e * (1 - pose.tuck * 0.55f);
                V3 mid = H(-2.5f - 4 * back, side * (11 + 2 * back), 9 + tall * 0.5f), tip = H(-4 - 11 * back, side * (13 + 6 * back), 9 + tall);
                Add(H(-2, side * 9, 7), 10.5f, mid, 6.9f, Part.ear, 6, F, 0, 0.5f, side);
                Add(mid, 6.9f, tip, 1.5f + pose.tuck * 3, Part.ear, 5, F, 0.5f, 1, side);
            }
        }

        Leg(pose.chest + new V3(0, 6, -3), pose.fl, true); Leg(pose.chest + new V3(0, -6, -3), pose.fr, true);
        Leg(pose.hip + new V3(-1, 7, -3), pose.hl, false); Leg(pose.hip + new V3(-1, -7, -3), pose.hr, false);

        // Tail
        var tp = pose.hip + pose.tailBase; float el = pose.tailUp, sd = pose.tailSide; tail.Add(Flat(tp));
        if (s.animal == Animal.bunny || s.animal == Animal.bear)
        {
            var n = pose.hip + new V3(-hr * 0.95f, 0, 4);
            Add(n, 7 * s.tail, n + new V3(-1, 0, 1), 7 * s.tail, s.animal == Animal.bunny ? Part.white : Part.tail, 1);
        }
        else
        {
            const int n = 18; float seg = 60 * s.tail * (1 - pose.tuck * 0.55f) / n;
            float Rad(float t) => 5.2f - 2.2f * t + (s.fluff - 1) * 4.2f * sin(PI * min(1, 0.12f + t * 0.86f)) + (t == 0 ? 0.8f : 0);
            for (int i = 0; i < n; i++)
            {
                var q = tp + new V3(-cos(el) * cos(sd), cos(el) * sin(sd), sin(el)) * seg;
                if (!rolling) q.z = max(q.z, 4.5f);
                float t0 = (float)i / n, t1 = (float)(i + 1) / n;
                Add(tp, Rad(t0), q, Rad(t1), Part.tail, i == 0 ? 7 : 1.5f, new V3(-1, 0, 0), t0, t1);
                tp = q; tail.Add(Flat(q));
                // Curls more towards the tip, with a slow wave running down it.
                float w = (float)i / (n - 1), share = 7f / n * (0.55f + 0.9f * w);
                el += pose.tailCurl * 1.16f * share; sd += (pose.tailSideCurl + pose.tailWave * sin(time * 3.2f - w * 3.4f)) * share;
            }
        }
    }

    // ---- Things to wear on the head

    /// Glasses: a lens in front of each eye, a bar between them, and arms to the ears. Dark ones are cut off straight at the top.
    void Glasses(Style s, bool dark, Part frame, float k)
    {
        V3 f = ViewDir(F), l = ViewDir(L), u = ViewDir(U); float head = Depth(pose.head) > Depth(pose.chest) ? 10 : -10, bar = dark ? 0.52f : 0.42f;
        float r = (drawn ? min(10.2f, 2.6f + 6.5f * s.eyeSize) : min(7.7f, (dark ? 2.6f : 2.4f) + 4.9f * s.eyeSize)) * k, wide = drawn ? 12.4f : 8.2f, snout = s.animal == Animal.fox ? 23 : s.animal == Animal.dog ? 19 : s.animal == Animal.bear ? 15 : 0;
        foreach (float y in new[] { 1f, -1f })
        {
            V3 at = drawn ? H(11.5f, y * wide, 1) : H(19.6f, y * wide, 0.6f), right = l * 0.9f - f * (0.43f * y), up = u; float size = r * hs, seen = f.z * 0.92f + l.z * y * 0.39f;
            if (drawn) { size *= smooth((seen + 0.04f) * 8); float n = (float)Math.Sqrt(u.x * u.x + u.y * u.y + 1e-6f); right = new V3(u.y / n, -u.x / n, 0); up = new V3(u.x / n, u.y / n, 0); }      // round from every side, like a pug's eyes
            layer = head + (f.z < 0 ? 0.75f : dark ? 2.25f : Depth(H(10, y * wide, 1)) > Depth(H(14, 0, -4)) + 3 ? 4.25f : 3.2f) + y * 0.1f;      // the snout is in front of dark ones, and the nose in front of all
            if (size > 0.5f && (drawn || seen > -0.1f))
            {
                Add(at, 1.15f * hs, at, 1.15f * hs, Part.glass, 0, null, frame == Part.line ? 1 : 0, dark ? 1 : 0, 0, 11);
                var q = o.prims[o.prims.Count - 1]; q.b.x += right.x * size; q.b.y += right.y * size; q.b.z += right.z * size; q.up = new V4(up * size, 0);
                float ahead = smooth((f.z - l.z * y) * 5); if (!drawn && snout > 0 && ahead > 0)       // the end of a snout is in front of them, but from the side only of the far one
                {
                    V2 root = Flat(H(15, 0, -6.5f)), end = Flat(H(snout, 0, -7));
                    float big = s.animal == Animal.bear ? 0.01f : hs * ahead * (5.9f - clamp(l.z * y, -0.7f, 0.7f));       // a bear's has a colour of its own, so the shader sees where it is
                    q.sh = new V4(root.x, root.y, end.x, end.y); q.b.w = big; q.info.w = snout > 20 ? big * 0.53f : big;
                }
                o.prims[o.prims.Count - 1] = q;
            }
            layer = head + (l.z * y + f.z * 0.3f > 0 ? 0.3f : -0.3f);
            if (drawn) Add(H(9, y * (wide + r * 0.8f), 2 + r * 0.25f), hs, H(-4, y * 24, 6), hs, frame, 0, t0: 2);
            else if (l.z * y + f.z * 0.3f > 0) Add(H(17.5f - r * 0.4f, y * (wide + r * 0.9f), 0.6f + r * 0.3f), 1.1f, H(1, y * 19.4f, 3), 1.1f, frame, 0);
        }
        layer = head + (f.z > -0.2f ? dark ? 2.5f : 3.4f : -3.8f); float inner = wide - r * (dark ? 0.75f : 0.9f); V3 c = H(drawn ? 13 : 21, 0, (drawn ? 1 : 0.6f) + r * bar - 1.15f), side = L * (inner * hs);
        float thick = (drawn && frame == Part.line ? 2.3f : 1.2f) * hs; Add(c + side, thick, c - side, thick, frame, 0, t0: 2, near: 11);
    }

    /// How far a glass of juice is down, 0 to 1. While it is up, the straw is in the mouth.
    float Lowered => pose.straw > 0 ? clamp01((24 - (pose.fl.z + pose.fr.z) / 2) / 5) : 1;

    /// A glass of juice, held between the paws. The glass is painted later. The straw belongs to the animal, so that its end can be in the mouth.
    void Juice(Style s, float k)
    {
        V3 hold = V3.Mix(pose.fl, pose.fr, 0.5f) + new V3(3, 0, 2); V2 at = Flat(hold); at.y = min(at.y, o.mouth.y - 18);
        float low = Lowered, lean = clamp((pose.fl.z - pose.fr.z) / 19, -0.3f, 0.3f) * (sh < 0 ? 1 : -1), c = cos(lean), n = sin(lean);
        float aside = drawn ? 2.4f * clamp(ViewDir(L).x * (at.x - o.mouth.x), -1, 1) : 0;                       // a pug holds it under the cheek next to the glass
        V2 lips = s.animal == Animal.picture ? o.mouth : Flat(drawn ? H(18.5f, aside, -8) : H(17.4f, 0, -7.4f)), m = new V2(lips.x - at.x, lips.y - at.y);
        m = new V2(m.x * c + m.y * n, m.y * c - m.x * n); float side = ch > 0 ? -1 : 1;                            // from here on, seen from the glass. Down, the straw leans on its rim
        V2 tip = new V2(m.x + (6.5f * side - m.x) * low, m.y + (21 - m.y) * low), foot = new V2(-2.5f * side, -7);
        V2 Out(V2 q) => new V2(at.x + (q.x * c - q.y * n) * k, at.y + (q.x * n + q.y * c) * k);
        o.cup = at; o.lean = lean; o.tip = tip; o.foot = foot;
        V2 a = Out(tip), b = Out(foot); V3 up = ViewDir(U); float x = (a.x - b.x) * low + up.x * (1 - low) * 9, y = (a.y - b.y) * low + up.y * (1 - low) * 9, l = max(hypot(x, y), 0.01f);
        o.prims.Add(new Prim { a = new V4(a.x, a.y, 0, 2.2f * k), b = new V4(b.x, b.y, 0, 2.2f * k), up = new V4(x / l, y / l, 0, 0), info = new V4((float)Part.straw, k, 0, 13.58f) });
    }

    /// A paper cone with a pompom, a little to one side.
    void PartyHat(float time)
    {
        V3 brim = drawn ? H(1, 1, 19.5f) : H(4, 0, 16), tip = H(drawn ? -2 : 2, 4.5f + sin(time * 2) * 0.7f, drawn ? 41 : 44);
        layer = 22; Add(brim, (drawn ? 10.5f : 10) * hs, tip, 1.1f * hs, Part.hat, 0);
        layer = 24; foreach (float y in new[] { 1f, -1f }) Add(tip + (L * (y * 2.3f) + U * 0.8f) * hs, 2.3f * hs, tip + U * (2.8f * hs), 2.3f * hs, Part.trim, 0.8f);
    }

    /// A big bow with dots, for somebody who is bored in style.
    void Ribbon(float time, float k)
    {
        V3 knot = H(4, 0, 22); float r = hs * k, near = 12 * clamp01(ViewDir(F).z * 2);        // in front of the ears
        foreach (float y in new[] { 1f, -1f })
        {
            V3 At(float f, float l, float u) => knot + (F * f + L * (l * y) + U * u) * r;
            float flap = sin(time * 2.4f + y) * 0.5f; V3 a = At(0, 2, 0.3f), top = At(-2, 15, 9.5f + flap), low = At(-1, 14, 0.5f - flap);
            layer = 22 + y * 0.1f; Add(a, 2.2f * r, top, 5.2f * r, Part.ribbon, 2, near: near); Add(a, 2.2f * r, low, 4.8f * r, Part.ribbon, 2, near: near); Add(top, 5.2f * r, low, 4.8f * r, Part.ribbon, 2, near: near);
            layer = 22.5f; if (drawn) Stroke(At(1, 4, 1.8f), At(1, 8, 3.2f), 0.5f);
        }
        layer = 23; Add(knot + (F * 2 + L) * r, 3.7f * r, knot + (F * 2 - L) * r, 3.7f * r, Part.ribbon, 1, near: near);
    }

    // ---- The pug. A few round shapes, painted one over the other from back to front, each with a line of ink around it.

    bool drawn; float layer;        // bones with the same layer are one shape, and higher layers are painted later
    float Depth(V3 p) => Proj(World(p)).z;
    void Over(V3 at, V3 middle, float k) => layer = Depth(at) > Depth(middle) ? k : -k;
    void Stroke(V3 a, V3 b, float r) => Add(a, r, b, r, Part.line, 0);
    float tongue;       // how far it is out

    /// A pug breathes with its whole body: calmly at rest, and fast while the tongue goes in and out. Slurping up drool takes the mouth and the head along.
    void Breathe(EyeMode eyes, float time)
    {
        float pant = max(min(1, pose.mouth * 1.5f), eyes == EyeMode.happy ? 0.9f : eyes == EyeMode.open ? pose.pant : 0) * Lowered, quick = sin(time * 15);      // not with a straw in the mouth
        float air = pose.air * 0.5f * (1 - pant) - quick * pant;        // breathing in makes the body bigger, breathing out the tongue longer
        tongue = pant * (0.7f + 0.3f * quick);
        pose.chestR *= 1 + 0.07f * air; pose.hipR *= 1 + 0.055f * air; pose.squash += 0.018f * air; pose.head.z += 0.6f * air + 2.5f * pose.slurp;
        pose.headPitch += 0.12f * pose.slurp; pose.mouth = max(pose.mouth, pose.slurp); pose.eyeOpen *= 1 - 0.6f * pose.slurp;
    }

    /// Stickers show the face: the head is seen straight on, not from above, and looks a little our way when the pug walks past.
    void LevelHead()
    {
        V3 b = new V3(ch, -sh * cx, sh * sx), a = new V3(b.x * cy - b.z * sy, b.y, b.x * sy + b.z * cy);      // the screen's x axis, seen from the pug
        V3 Turn(V3 v) => v * camC - V3.Cross(a, v) * camS + a * ((a.x * v.x + a.y * v.y + a.z * v.z) * (1 - camC));
        const float nod = 0.17f; V3 f = Turn(F), u = Turn(U);
        L = Turn(L); F = f * cos(nod) - u * sin(nod); U = u * cos(nod) + f * sin(nod);
        float side = ViewDir(L).z, glance = max(0, abs(side) - 0.5f) * (side > 0 ? 1.3f : -1.3f);
        f = F; F = F * cos(glance) + L * sin(glance); L = L * cos(glance) - f * sin(glance);
    }

    void Pug(Style s, EyeMode eyes, float time, V3 dorsal, List<V2> tail, bool dark)
    {
        drawn = true;
        float front = ViewDir(new V3(1, 0, 0)).z, left = ViewDir(new V3(0, 1, 0)).z, high = ViewDir(new V3(0, 0, 1)).z;     // the sides the viewer sees
        float up = clamp01(((pose.chest - pose.hip).Unit.z - 0.35f) * 2.2f);                                                  // sitting
        V3 hip = pose.hip + new V3((pose.chest.x - pose.hip.x) * 0.1f * (1 - up), 0, 0), chest = pose.chest;
        float hr = pose.hipR * s.chub * (s.bull ? 0.94f : 1), cr = pose.chestR * s.chub * (s.bull ? 1.14f : 1.06f), jaw = s.bull ? 1.28f : 1, stance = s.bull ? 2.5f : 0;
        layer = 0;
        Add(hip, hr, chest, cr, Part.body, 0, dorsal);
        Add(chest, cr, V3.Mix(chest, pose.head, 0.5f), 14 * hs, Part.neck, 8, dorsal);

        void Limb(V3 root, V3 paw, bool fore, float side)
        {
            // Near legs go over the body, far ones behind it.
            float far = max(0, -side * left), slim = 1 - 0.45f * far;
            V3 way = paw - V3.Mix(hip, chest, 0.5f), knee = V3.Mix(root, paw, 0.5f) + new V3(fore ? 0 : 2, 0, 0), foot = paw + new V3(4, 0, 0);
            bool near = way.x * front * (0.4f + 1.4f * up) + way.y * left * 1.6f + way.z * high * 0.25f > 0;
            layer = (near ? 2 : -4) + (fore == front > 0 ? 0.5f : 0) + (side * left > 0 ? 0.2f : 0);
            if (fore) Add(root, 6.8f, knee, 5.4f, Part.foreleg, 3, t1: 0.5f);
            else
            {   // Sitting down, the thigh is a round haunch over a long flat foot.
                Add(root, 11 * slim, V3.Mix(knee, root + new V3(4, side, -2), up), (7.4f + 2.6f * up) * slim, Part.hindleg, 3, new V3(1, 0, 0.3f) * up, 0.5f * up, 0.5f);
                knee = V3.Mix(knee, paw - new V3(12, 0, 0), up); if (up > 0.5f) layer += 0.02f;
            }
            Add(knee, 5.4f, paw, 5.2f, fore ? Part.forelow : Part.hindlow, 4, t0: fore || up < 0.5f ? 0.5f : 0);
            Add(paw, 5.6f, foot, 5.5f, Part.paw, 2, t0: 1);
            o.bones.Add(new[] { Flat(root), Flat(knee), Flat(paw), Flat(foot) });
            layer += 0.05f;
            if (front + abs(left) * (far > 0 ? 0 : 0.6f) > 0.2f) foreach (float turn in new[] { -0.34f, 0.34f })     // toes
            {
                float y = (float)Math.Atan2(left, front) * 0.45f + turn;
                V3 Toe(float z, float r) => foot + new V3(cos(y) * r, sin(y) * r, z);
                Stroke(Toe(-2.8f, 4.6f), Toe(1.2f, 5.3f), 0.5f);
            }
        }
        foreach (float side in new[] { 1f, -1f })
        {
            float away = max(0, -side * left) * (1 - up), ahead = 7 * away;        // the far legs show beside the near ones
            V3 fp = side > 0 ? pose.fl : pose.fr, hp = side > 0 ? pose.hl : pose.hr;
            Limb(chest + new V3(1 + 5 * up, side * (10.5f + up + stance), -5), fp + new V3(1 + up + ahead, side * (5.2f + 1.4f * up + stance), 0), true, side);
            Limb(hip + new V3(-1 - up + ahead * 0.7f, side * (10 + 6 * up), -3 - 2.5f * up), hp + new V3((hip.x - pose.hip.x) * 0.8f - 3 - 4 * up + ahead, side * (4 + 4 * up + 5.5f * away), 0), false, side);
        }

        // Head: a wide skull on full cheeks
        float face = ViewDir(F).z, ear = ViewDir(L).z, head = Depth(pose.head) > Depth(chest) ? 10 : -10;
        layer = head;
        Add(H(-2, 0, 2.5f), 18.6f * hs, H(1, 0, -4.5f), 17 * hs, Part.head, 0, U);
        Add(H(-1, 6, 2), 16 * hs, H(0, 9.4f, -5), 15.2f * hs, Part.head, 8, U);
        Add(H(-1, -6, 2), 16 * hs, H(0, -9.4f, -5), 15.2f * hs, Part.head, 8, U);

        // Ears: flaps that fold over at the corners of the head
        foreach (float y in new[] { 1f, -1f })
        {
            float e = s.ears * min(1, 1 + 0.65f * y * ear), back = pose.earBack, x = -1 - 8 * y * ear * clamp(face * 2, -1, 1);      // the far one looks smaller
            layer = head + (y * ear + 0.6f * face > -0.1f ? 1 : -1) + y * 0.1f;
            V3 a = H(x, y * 16.5f, 14.5f), b = H(x - 1 - 6 * back, y * (16.5f + 11.5f * e), 14.5f - 5 * e + 4 * back), c = H(x + 1 - 7 * back, y * (16.5f + 8.5f * e), 14.5f - 11.5f * e + 5 * back), m = (a + b + c) * (1 / 3f);
            Add(a, 3 * hs, b, 3.8f * hs, Part.ear, 0, F); Add(a, 3 * hs, c, 3.6f * hs, Part.ear, 3, F); Add(b, 3.8f * hs, c, 3.6f * hs, Part.ear, 3, F); Add(m, 6.2f * e * hs, m, 6.2f * e * hs, Part.ear, 3, F);
        }

        // Face: eyes like marbles, and a flat snout between them
        if (!dark) foreach (float y in new[] { 1f, -1f })      // dark glasses hide them
        {
            V3 n = F * 0.92f + L * (y * 0.39f), at = H(10, y * 12.4f, 1); float seen = ViewDir(n).z;
            layer = head + (face < 0 ? 0.5f : Depth(at) > Depth(H(14, 0, -4)) + 3 ? 4 : 2) + y * 0.1f;      // from behind, the ears are in front of them
            float r = 4.8f * s.eyeSize * (s.accessory == Accessory.glasses ? 1.12f : 1) * hs * smooth((seen + 0.04f) * 8); if (r > 0.5f) Add(at, r, at, r, Part.eye, 0, n);
        }
        bool there = face > -0.2f;
        layer = head + (there ? 3 : -3);
        Add(H(12.5f, 6.8f * jaw - 1.4f, -8.5f), 6.2f * jaw * hs, H(12.5f, 1.4f - 6.8f * jaw, -8.5f), 6.2f * jaw * hs, Part.muzzle, 0, U);
        Add(H(12.5f, 0.4f, -1.8f), 5.6f * hs, H(12.5f, -0.4f, -1.8f), 5.6f * hs, Part.muzzle, 4, U);
        Add(H(11.5f, 14 * jaw - 13.2f, -10.8f - 4 * pose.mouth), 7 * hs, H(11.5f, 13.2f - 14 * jaw, -10.8f - 4 * pose.mouth), 7 * hs, Part.muzzle, 4, U);
        layer = head + (there ? dark || s.accessory == Accessory.glasses ? 4.5f : 3.6f : -3.6f);       // glasses sit behind the nose
        Add(H(17, 1.7f, -1.5f), 2.4f * hs, H(17, -1.7f, -1.5f), 2.4f * hs, Part.nose, 0, U); Add(H(17, 0, -1.8f), 2.8f * hs, H(17, 0, -3), 2.3f * hs, Part.nose, 2, U);
        layer = head + (there ? 3.5f : -3.5f);
        if (tongue > 0.05f) Add(H(18, 0, -11), 2.7f * hs, H(18.5f, 0, -11 - 6 * tongue), 2.9f * hs, Part.tongue, 0, U);
        // Drool: a sticky thread from the corner of the mouth, thin in the middle, with a heavy drop at its end. A bulldog has thicker ones at both corners, and a short one between them.
        float turned = clamp01(-ear * 4), fat = s.bull ? 1.7f : 1; V2[] threads = s.bull ? new[] { new V2(jaw, 1 - 0.55f * turned), new V2(-jaw, 0.45f + 0.55f * turned), new V2(0.2f, 0.25f) } : new[] { new V2(clamp(ear * 4, -1, 1), 1) };      // where they are, and how long
        if (pose.drool > 0.02f) for (int n = 0; n < threads.Length; n++)
        {
            float d = min(pose.drool, 1) * threads[n].y, corner = 4.3f * threads[n].x * (1 - 0.6f * pose.slurp), thread = (1.5f - 0.7f * d) * fat, drop = (2.1f + 0.9f * d) * fat;
            V3 lip = H(17, corner, -12), sway = new V3(cos(time * 2.1f + n), sin(time * 2.7f + n) * 1.5f, sin(time * 7 + n) * 0.8f) * d, end = lip + new V3(0, 0, (5.5f * fat - lip.z) * d) + sway;
            V3 above = V3.Mix(end, lip, min(0.5f, 7 / max(1, (lip - end).Length)));
            layer = (there ? head + 3.55f : -13.55f) + n * 0.01f;         // seen from behind, everything hides it
            Add(lip, thread + 0.6f, above, thread, Part.drool, 0); Add(above, thread, end, drop, Part.drool, 2);
        }

        // Tail: a curl on the rump
        float big = 7.8f * s.tail * (1 + (s.fluff - 1) * 0.15f) * (1 - pose.tuck * 0.35f), wag = pose.tailSide * 5 + pose.tailWave * sin(time * 6) * 2;
        V3 curl = hip + new V3(-hr * 0.9f - 5, 7 * clamp(left * 2, -1, 1) + wag, 2 - 7 * up), last = default;
        bool rump = front < -0.25f; layer = rump ? 6 : -6;
        Add(rump ? curl : hip + new V3(-hr * 0.6f, 0, 0), rump ? big : 4, curl, big, Part.tail, 0, new V3(-1, 0, 0)); tail.Add(Flat(curl));
        layer += 0.05f;
        if (abs(left) > 0.3f) for (int i = 0; i <= 8; i++)
        {
            float a = i / 8f * 4.6f - 0.6f, r = big * (0.16f + 0.5f * i / 8); V3 q = curl + new V3(-cos(a) * r, 0, sin(a) * r);
            if (i > 0) Stroke(last, q, 0.55f); last = q;
        }
    }
}
