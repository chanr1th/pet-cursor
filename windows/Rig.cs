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
enum Part { body = 0, neck, head, foreleg, forelow, hindleg, hindlow, paw, ear, tail, acc, white, muzzle, tongue, eye, line, nose, drool, glass, hat, trim, ribbon, straw, jowl, chin, slobber }

sealed class RigFrame
{
    public List<Prim> prims = new List<Prim>(80);
    public Uniforms u;
    public Look look; public bool person;       // a person is drawn by its own shader, which needs to know other things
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
        o.prims.Add(new Prim { a = new V4(pa, ra), b = new V4(pb, rb), sh = new V4(ga.x, ga.y, gb.x, gb.y), up = new V4(ViewDir(up ?? new V3(0, 0, 1)), k), info = new V4((float)part, t0, t1, !drawn ? side : folded && (part <= Part.tail || part == Part.muzzle) ? Number(part) + (layer + 20) / 64 : layer) });
    }
    /// Which part of a pug with folds a bone belongs to. The shader lays whole parts over each other, so it gets this number together with the layer.
    int Number(Part part) => part <= Part.neck ? 0 : part == Part.head ? 5 : part == Part.ear ? flap : part == Part.tail ? 8 : part == Part.muzzle ? 9 : legs;
    bool folded; int legs, flap;
    /// A panda is as round as it can be. It needs room for its tummy, so it stands a little higher and wider, on thick legs.
    void Plump()
    {
        var up = new V3(0, 0, 4); pose.hip += up; pose.chest += up; pose.head += up * 0.75f; thick = 1.24f;
        float sits = clamp01((pose.chest - pose.hip).Unit.z * 2 - 0.9f), low = sits * clamp01((14 - pose.fl.z) / 6), arms = 4 + 5 * low;        // sitting, its arms rest beside its tummy
        pose.fl += new V3(4, arms, 0); pose.fr += new V3(4, -arms, 0); pose.hl += new V3(2, 6 + 4 * low, 0); pose.hr += new V3(2, -6 - 4 * low, 0);
    }
    float thick = 1;        // of the legs

    void Leg(V3 root, V3 paw, bool front)
    {
        var knee = V3.Mix(root, paw, 0.52f) + new V3(front ? thick > 1 ? 3 : -2 : 4, 0, 0); var foot = paw + new V3(3.2f, 0, 0);
        Add(root, (front ? 8 : 9.4f) * thick, knee, 6.7f * thick, front ? Part.foreleg : Part.hindleg, 6, t1: 0.5f);
        Add(knee, 6.7f * thick, paw, 6 * thick, front ? Part.forelow : Part.hindlow, 4, t0: 0.5f);
        Add(paw, 6.2f * thick, foot, 6 * thick, Part.paw, 2);
        o.bones.Add(new[] { Flat(root), Flat(knee), Flat(paw), Flat(foot) });
    }

    public static RigFrame Build(Pose pose, Style s, float heading, EyeMode eyes, float spinner, float time, float shadow = 1) => new Rig(pose, heading).Run(s, eyes, spinner, time, shadow);

    RigFrame Run(Style s, EyeMode eyes, float spinner, float time, float shadow)
    {
        bool pug = s.Pug, dark = pose.shades > 0.5f || s.accessory == Accessory.sunglasses, tied = pose.ribbon > 0.3f; if (pug) Breathe(eyes, time);
        gape = pug && s.bull ? max(pose.mouth, eyes == EyeMode.closed ? 0 : 0.6f * (1 - pose.lid) * Lowered) : pose.mouth;

        if (s.Panda) Plump();

        // Torso and head frame
        var axis = (pose.chest - pose.hip).Unit;
        var dorsal = (new V3(-axis.z, 0, axis.x) + new V3(0, 0, 0.001f)).Unit;
        float hr = pose.hipR * s.chub, cr = pose.chestR * s.chub;
        float cyaw = cos(pose.headYaw), syaw = sin(pose.headYaw), cp = cos(pose.headPitch), sp = sin(pose.headPitch), cr2 = cos(pose.headRoll), sr = sin(pose.headRoll);
        F = new V3(cyaw * cp, syaw * cp, sp); V3 L0 = new V3(-syaw, cyaw, 0), U0 = V3.Cross(F, L0);
        L = L0 * cr2 + U0 * sr; U = U0 * cr2 - L0 * sr; hs = s.head * 1.1f;
        var neckEnd = V3.Mix(pose.chest, pose.head, 0.6f);
        float R = 19 * hs; var tail = new List<V2> { Flat(pose.hip) };
        bull = pug && s.bull; folded = s.Folded; if (pug) LevelHead(); if (bull) pose.head.z += 2.8f * hs;      // the head of a bulldog is low and round, so it holds it higher
        if (pug) Pug(s, eyes, time, dorsal, tail, dark); else Bones(s, time, dorsal, hr, cr, neckEnd, tail);

        // Accessories. Some games come with sunglasses or a big bow, which take the place of what is there.
        if (tied) Ribbon(time, pose.ribbon);
        bool own = !dark || s.accessory == Accessory.sunglasses;
        if (dark || s.accessory == Accessory.glasses) Glasses(s, dark, own ? Part.acc : Part.line, own ? 1 : min(1.1f, pose.shades));
        if (s.accessory == Accessory.collar || s.accessory == Accessory.bow)
        {
            V3 n = V3.Mix(pose.chest, pose.head, pug ? 0 : s.Panda ? 0.26f : 0.42f), f = (pose.head - pose.chest).Unit, fw = (new V3(f.z, 0, -f.x) + new V3(0.001f, 0, 0)).Unit;
            float r = pug ? cr * 1.02f : 12.6f * max(s.chub, hs) * (s.Panda ? 1.42f : 1), deep = pug || s.Panda ? 1 : 0.9f; var prev = n + fw * (r * deep);      // a panda's goes around its arms, too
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
            float tilt = sin(time * 2) * 2; if (drawn && !folded) SoftHat(tilt);
            else
            {
                float on = folded ? 2.6f : 0; layer = (Depth(pose.head) > Depth(pose.chest) ? 10 : -10) + 0.35f;      // a pug's ears hang over it
                V3 peak = H(-5, 4, 33 + on), prev = H(1, 12.5f, 14.5f + on); for (int i = 1; i <= 10; i++) { float a = i / 10f * 2 * PI; var q = H(1 - 10 * sin(a), 12.5f * cos(a), 14.5f + on); Add(prev, 3.6f, q, 3.6f, Part.white, 0, near: folded ? 9 * clamp01(-ViewDir(F).z * 2) : 0); prev = q; }
                Add(H(0, 0, 17 + on), 11.5f, peak, 5.5f, Part.acc, 0); Add(peak, 5.5f, H(-12, 14 + tilt, 34 + on), 2.6f, Part.acc, 1);
                Add(H(-13, 18 + tilt, 30 + on), 4.8f, H(-13, 18 + tilt, 30.1f + on), 4.8f, Part.white, 0);
            }
        }

        bool snout = s.animal == Animal.fox || s.animal == Animal.dog; o.nose = Flat(bull ? H(13, 0, 5.4f) : folded ? H(22, 0, 1) : pug ? H(17, 0, 1) : snout ? H(26, 0, -2.5f) : s.Panda ? H(22.5f, 0, -4.4f) : H(20, 0, -3)); o.mouth = Flat(bull ? H(13.5f, 0, -7) : folded ? H(21, 0, -10) : pug ? H(17.5f, 0, -10) : snout ? H(24, 0, -9) : s.Panda ? H(21.5f, 0, -10) : H(18.4f, 0, -8));
        if (s.animal == Animal.picture) { float ahead = ch > 0 ? 1 : -1; o.nose = new V2(120 + 2 * ahead, 100); o.mouth = new V2(120 + 12 * ahead, 80); }       // where an emoji has them
        if (pose.straw > 0.02f) Juice(s, pose.straw);

        // Face frame, colours and switches for the shader
        var hc = Proj(World(H(1.2f, 0, 0))); var fur = Style.Vec(s.fur); float lum = fur.x * 0.3f + fur.y * 0.59f + fur.z * 0.11f;
        float Line(float x) => lum < 0.25f ? x + (1 - x) * 0.26f : x * 0.72f;
        o.u.headC = new V4(hc, R); o.u.headF = new V4(ViewDir(F), 0); o.u.headL = new V4(ViewDir(L), 0); o.u.headU = new V4(ViewDir(U), 0);
        o.u.fur = fur; o.u.fur2 = Style.Vec(s.fur2); if (s.Panda) o.u.fur2.w = 2; o.u.eye = Style.Vec(s.eye); o.u.pupil = Style.Vec(s.pupil); o.u.eye.w = pose.lid; o.u.pupil.w = pose.gaze; o.u.headU.w = dark ? 1 : 0;
        o.u.outline = Style.Vec(s.outline); o.u.inner = Style.Vec(s.inner); o.u.acc = Style.Vec(s.accessoryColor);
        o.u.line = new V4(Line(fur.x), Line(fur.y), Line(fur.z), 1);
        o.u.p1 = new V4((int)s.pattern, 3.4f * s.outlineWidth, (int)eyes, pose.eyeOpen);
        o.u.p2 = new V4(gape, spinner, s.nose ? 1 : 0, s.eyeSize);
        o.u.p3 = new V4(0.17f * shadow, s.pupilSize, (int)s.animal, folded ? 4 : pug ? s.bull ? 3 : 2 : 0);
        if (pug)
        {
            var flat = Proj(World(H(12.5f, 0, bull ? -4.5f : -7.5f))); o.u.headF.w = flat.x - hc.x; o.u.headL.w = flat.y - hc.y;
            if (!folded) o.prims = o.prims.OrderBy(x => x.info.w).ToList();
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
        if (s.Panda)        // a round tummy and full cheeks
        {
            V3 belly = V3.Mix(pose.hip, pose.chest, 0.1f), wide = new V3(0, 9, 0); Add(belly + wide, hr * 0.95f, belly - wide, hr * 0.95f, Part.body, 7, dorsal, 0, 0);
            foreach (float side in new[] { 1f, -1f }) Add(H(0, side * 9.5f, -6), 12 * hs, H(4, side * 8, -7), 11 * hs, Part.head, 6, U);
        }
        bool fox = s.animal == Animal.fox;
        if (fox || s.animal == Animal.dog) Add(H(8, 0, -6), 10 * hs, H(fox ? 23 : 19, 0, -7), (fox ? 3.2f : 7) * hs, Part.muzzle, 5, U);
        if (s.Panda) Add(H(8, 0, -7.4f), 8 * hs, H(17.9f, 0, -7.2f), 5.9f * hs, Part.muzzle, 3, U);        // longer than a bear's
        else if (s.animal == Animal.bear) Add(H(8, 0, -6), 9 * hs, H(15, 0, -6), 7 * hs, Part.muzzle, 3, U);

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
            else if (s.Panda) Add(H(-2, side * 14, 11.5f), 7.6f * e, H(-3 - 4 * back, side * 15.5f, 14.5f), 7.6f * e, Part.ear, 2, F, side: side);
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

        V3 arm = s.Panda ? new V3(4, 11, -4) : new V3(0, 6, -3);
        Leg(pose.chest + arm, pose.fl, true); Leg(pose.chest + new V3(arm.x, -arm.y, arm.z), pose.fr, true);
        Leg(pose.hip + new V3(-1, 7, -3), pose.hl, false); Leg(pose.hip + new V3(-1, -7, -3), pose.hr, false);

        // Tail
        var tp = pose.hip + pose.tailBase; float el = pose.tailUp, sd = pose.tailSide; tail.Add(Flat(tp));
        if (s.animal == Animal.bunny || s.animal == Animal.bear)
        {
            var n = pose.hip + new V3(-hr * 0.95f, 0, 4);
            float puff = s.Panda ? 7.4f : 7; Add(n, puff * s.tail, n + new V3(-1, 0, 1), puff * s.tail, s.animal == Animal.bunny ? Part.white : Part.tail, 1);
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

    V3 Worn(float f, float l, float u) => H(f, l, u - (bull ? 2.8f : 0));      // hats and bows sit lower on the low head of a bulldog

    /// Glasses: a lens in front of each eye, a bar between them, and arms to the ears. Dark ones are cut off straight at the top.
    void Glasses(Style s, bool dark, Part frame, float k)
    {
        V3 f = ViewDir(F), l = ViewDir(L), u = ViewDir(U); float head = Depth(pose.head) > Depth(pose.chest) ? 10 : -10, bar = dark ? 0.52f : 0.42f;
        float r = (drawn ? min(10.2f, 2.6f + 6.5f * s.eyeSize) : min(7.7f, (dark ? 2.6f : 2.4f) + 4.9f * s.eyeSize)) * k, wide = bull ? 11.2f : folded ? 11.6f : drawn ? 12.4f : 8.2f, high = bull ? 5 : folded ? 1.7f : 1, snout = s.animal == Animal.fox ? 23 : s.animal == Animal.dog ? 19 : s.animal == Animal.bear ? 15 : 0;
        foreach (float y in new[] { 1f, -1f })
        {
            V3 at = drawn ? H(11.5f, y * wide, high) : H(19.6f, y * wide, 0.6f), right = l * 0.9f - f * (0.43f * y), up = u; float size = r * hs, seen = f.z * 0.92f + l.z * y * 0.39f;
            if (drawn) { size *= smooth((seen + 0.04f) * 8); float n = (float)Math.Sqrt(u.x * u.x + u.y * u.y + 1e-6f); right = new V3(u.y / n, -u.x / n, 0); up = new V3(u.x / n, u.y / n, 0); }      // round from every side, like a pug's eyes
            layer = head + (f.z < 0 ? 0.75f : drawn && s.bull ? 3.75f : dark ? 2.25f : Depth(H(10, y * wide, 1)) > Depth(H(14, 0, -4)) + 3 ? 4.25f : 3.2f) + y * 0.1f;      // the snout is in front of dark ones, and the nose in front of all. A bulldog wears them on top of its cheeks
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
            if (drawn) Add(H(9, y * (wide + r * 0.8f), high + 1 + r * 0.25f), hs, folded ? H(3, y * 21, high + 5) : H(-4, y * 24, high + 5), hs, frame, 0, t0: 2);
            else if (l.z * y + f.z * 0.3f > 0) Add(H(17.5f - r * 0.4f, y * (wide + r * 0.9f), 0.6f + r * 0.3f), 1.1f, H(1, y * 19.4f, 3), 1.1f, frame, 0);
        }
        layer = head + (f.z > -0.2f ? drawn && s.bull ? 3.95f : dark ? 2.5f : 3.4f : -3.8f); float inner = wide - r * (dark ? 0.75f : 0.9f); V3 c = H(drawn ? 13 : 21, 0, (drawn ? high : 0.6f) + r * bar - 1.15f), side = L * (inner * hs);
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
        V2 lips = s.animal == Animal.picture ? o.mouth : Flat(bull ? H(13.5f, aside, -5) : folded ? H(21, aside, -7.4f) : drawn ? H(18.5f, aside, -8) : s.Panda ? H(20.5f, 0, -9) : H(17.4f, 0, -7.4f)), m = new V2(lips.x - at.x, lips.y - at.y);
        m = new V2(m.x * c + m.y * n, m.y * c - m.x * n); float side = ch > 0 ? -1 : 1;                            // from here on, seen from the glass. Down, the straw leans on its rim
        V2 tip = new V2(m.x + (6.5f * side - m.x) * low, m.y + (21 - m.y) * low), foot = new V2(-2.5f * side, -7);
        V2 Out(V2 q) => new V2(at.x + (q.x * c - q.y * n) * k, at.y + (q.x * n + q.y * c) * k);
        o.cup = at; o.lean = lean; o.tip = tip; o.foot = foot;
        V2 a = Out(tip), b = Out(foot); V3 up = ViewDir(U); float x = (a.x - b.x) * low + up.x * (1 - low) * 9, y = (a.y - b.y) * low + up.y * (1 - low) * 9, l = max(hypot(x, y), 0.01f);
        o.prims.Add(new Prim { a = new V4(a.x, a.y, 0, 2.2f * k), b = new V4(b.x, b.y, 0, 2.2f * k), up = new V4(x / l, y / l, 0, 0), info = new V4((float)Part.straw, k, 0, 13.58f) });
    }

    /// The Santa hat of a pug or a bulldog: the one of everybody else, a little bigger and leaning forward. It is painted right after the head, so the ears hang over it. `t0` above 0 tells the shader that it is round (1 is the pompom), and `t1` is the middle of the head inside it.
    void SoftHat(float tilt)
    {
        const float size = 1.07f, lean = -0.24f; float on = bull ? 16.3f : 17.5f, mid = bull ? 1.6f : 3; layer = (Depth(pose.head) > Depth(pose.chest) ? 10 : -10) + 0.35f;
        V3 At(float f, float l, float u) => H((f * cos(lean) - u * sin(lean)) * size - 1, l * size, on + (u * cos(lean) + f * sin(lean)) * size);
        void Put(V3 a, float ra, V3 b, float rb, Part part, float k, float t) => Add(a, ra * size, b, rb * size, part, k, t0: t, t1: mid);
        float[] wool = { 3.9f, 4.5f, 3.4f, 4.3f, 3.6f, 4.5f, 3.3f, 4.2f, 3.8f, 4.5f, 3.5f, 4.4f, 3.7f, 4.2f };      // a brim with soft bumps
        V3 Rim(int i) { float a = i / 7f * PI; return At(1 - 10 * sin(a), 12.5f * cos(a), 0); }
        for (int i = 0; i < 14; i++) Put(Rim(i), wool[i], Rim(i + 1), wool[(i + 1) % 14], Part.white, 0, 0.5f);
        V3 peak = At(-5, 4, 18.5f); Put(At(0, 0, 2.5f), 11.9f, peak, 5.5f, Part.acc, 0, 0.5f); Put(peak, 5.5f, At(-12, 14 + tilt, 19.5f), 2.6f, Part.acc, 1, 0.5f);
        Put(At(-13, 18 + tilt, 15.5f), 4.8f, At(-13, 18 + tilt, 15.6f), 4.8f, Part.white, 0, 1);
    }

    /// A paper cone with a pompom, a little to one side.
    void PartyHat(float time)
    {
        V3 brim = drawn ? Worn(1, 1, 19.5f) : H(4, 0, 16), tip = Worn(drawn ? -2 : 2, 4.5f + sin(time * 2) * 0.7f, drawn ? 41 : 44);
        layer = 22; Add(brim, (drawn ? 10.5f : 10) * hs, tip, 1.1f * hs, Part.hat, 0);
        layer = 24; foreach (float y in new[] { 1f, -1f }) Add(tip + (L * (y * 2.3f) + U * 0.8f) * hs, 2.3f * hs, tip + U * (2.8f * hs), 2.3f * hs, Part.trim, 0.8f);
    }

    /// A big bow with dots, for somebody who is bored in style.
    void Ribbon(float time, float k)
    {
        V3 knot = Worn(4, 0, 22); float r = hs * k, near = 12 * clamp01(ViewDir(F).z * 2);        // in front of the ears
        foreach (float y in new[] { 1f, -1f })
        {
            V3 At(float f, float l, float u) => knot + (F * f + L * (l * y) + U * u) * r;
            float flap = sin(time * 2.4f + y) * 0.5f; V3 a = At(0, 2, 0.3f), top = At(-2, 15, 9.5f + flap), low = At(-1, 14, 0.5f - flap);
            layer = 22 + y * 0.1f; Add(a, 2.2f * r, top, 5.2f * r, Part.ribbon, 2, near: near); Add(a, 2.2f * r, low, 4.8f * r, Part.ribbon, 2, near: near); Add(top, 5.2f * r, low, 4.8f * r, Part.ribbon, 2, near: near);
        }
        layer = 23; Add(knot + (F * 2 + L) * r, 3.7f * r, knot + (F * 2 - L) * r, 3.7f * r, Part.ribbon, 1, near: near);
    }

    // ---- The pug. A few round shapes, painted one over the other from back to front, each with a line of ink around it.

    bool drawn, bull; float layer;        // bones with the same layer are one shape, and higher layers are painted later
    float Depth(V3 p) => Proj(World(p)).z;
    void Over(V3 at, V3 middle, float k) => layer = Depth(at) > Depth(middle) ? k : -k;
    void Stroke(V3 a, V3 b, float r) { if (!folded) Add(a, r, b, r, Part.line, 0); }
    float tongue;       // how far it is out
    V3 dripL, dripR;    // the ends of a bulldog's jowls, where its drool hangs
    float gape;         // how far the mouth is open. A bulldog always grins a little, unless it sleeps, is bored, or has a straw in its mouth

    /// A pug breathes with its whole body: calmly at rest, and fast while the tongue goes in and out. Slurping up drool takes the mouth and the head along.
    void Breathe(EyeMode eyes, float time)
    {
        float pant = max(min(1, pose.mouth * 1.5f), eyes == EyeMode.happy ? 0.9f : eyes == EyeMode.open ? pose.pant : 0) * Lowered, quick = sin(time * 15);      // not with a straw in the mouth
        float air = pose.air * 0.5f * (1 - pant) - quick * pant;        // breathing in makes the body bigger, breathing out the tongue longer
        tongue = pant * (0.7f + 0.3f * quick);
        pose.chestR *= 1 + 0.07f * air; pose.hipR *= 1 + 0.055f * air; pose.squash += 0.018f * air; pose.head.z += 0.6f * air + 2.5f * pose.slurp;
        foreach (float y in new[] { 1f, -1f }) { var shake = new V3(0, 0, sin(time * 15 - 1.2f + y * 0.4f) * 1.3f * pant + 3 * pose.slurp); if (y > 0) pose.jowlL += shake; else pose.jowlR += shake; }
        pose.headPitch += 0.12f * pose.slurp; pose.mouth = max(pose.mouth, pose.slurp); pose.eyeOpen *= 1 - 0.6f * pose.slurp;
    }

    /// Stickers show the face: the head is seen straight on, not from above, and looks a little our way when the pug walks past.
    void LevelHead()
    {
        V3 b = new V3(ch, -sh * cx, sh * sx), a = new V3(b.x * cy - b.z * sy, b.y, b.x * sy + b.z * cy);      // the screen's x axis, seen from the pug
        V3 Turn(V3 v) => v * camC - V3.Cross(a, v) * camS + a * ((a.x * v.x + a.y * v.y + a.z * v.z) * (1 - camC));
        const float nod = 0.17f; V3 f = Turn(F), u = Turn(U);
        L = Turn(L); F = f * cos(nod) - u * sin(nod); U = u * cos(nod) + f * sin(nod);
        float side = ViewDir(L).z, most = bull ? 1.6f : 1.3f, glance = max(0, abs(side) - 0.5f) * (side > 0 ? most : -most);      // a bulldog's face is flat, so it turns more of it to us
        f = F; F = F * cos(glance) + L * sin(glance); L = L * cos(glance) - f * sin(glance);
    }

    void Pug(Style s, EyeMode eyes, float time, V3 dorsal, List<V2> tail, bool dark)
    {
        drawn = true;
        float front = ViewDir(new V3(1, 0, 0)).z, left = ViewDir(new V3(0, 1, 0)).z, high = ViewDir(new V3(0, 0, 1)).z;     // the sides the viewer sees
        float up = clamp01(((pose.chest - pose.hip).Unit.z - 0.35f) * 2.2f);                                                  // sitting
        V3 hip = pose.hip + new V3((pose.chest.x - pose.hip.x) * 0.1f * (1 - up), 0, 0), chest = pose.chest;
        float hr = pose.hipR * s.chub * (s.bull ? 0.94f : 1), cr = pose.chestR * s.chub * (s.bull ? 1.14f : 1.06f), stance = s.bull ? 2.5f : 0;
        layer = 0;
        Add(hip, hr, chest, cr, Part.body, 0, dorsal);
        Add(chest, cr, V3.Mix(chest, pose.head, 0.5f), 14 * hs, Part.neck, 8, dorsal);

        void Limb(V3 root, V3 paw, bool fore, float side)
        {
            // Near legs go over the body, far ones behind it.
            legs++; float far = max(0, -side * left), slim = 1 - 0.45f * far;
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

        // Head: a wide skull on full cheeks. A bulldog's is low, with a bump over each eye. Its lower half comes with the jowls
        float face = ViewDir(F).z, ear = ViewDir(L).z, head = Depth(pose.head) > Depth(chest) ? 10 : -10;
        layer = head;
        if (bull) Add(H(-2, 0, 2.6f), 13.4f * hs, H(1, 0, -1.5f), 16 * hs, Part.head, 0, U); else Add(H(-2, 0, 2.5f), 18.6f * hs, H(1, 0, -4.5f), 17 * hs, Part.head, 0, U);
        foreach (float y in new[] { 1f, -1f }) if (bull) Add(H(-1, y * 8, 6.8f), 11.4f * hs, H(0, y * 8, -2), 14 * hs, Part.head, 4, U); else Add(H(-1, y * 6, 2), 16 * hs, H(0, y * 9.4f, -5), 15.2f * hs, Part.head, 8, U);

        // Ears: flaps that fold over at the corners of the head
        foreach (float y in new[] { 1f, -1f })
        {
            float e = s.ears * min(1, 1 + 0.65f * y * ear), back = pose.earBack, x = folded ? 4 : -1 - 8 * y * ear * clamp(face * 2, -1, 1);      // the far one looks smaller
            flap = y > 0 ? 6 : 7; layer = head + (y * ear + 0.6f * face > (folded ? 0.2f : -0.1f) ? s.bull && face > 0 ? 3.35f : 1 : -1) + y * 0.1f;      // a bulldog's hang in front of its cheeks
            float wide = bull ? 16.8f : 16.5f, top = bull ? 13 : 14.5f;
            V3 a = H(x, y * wide, top), b = H(x - 1 - 6 * back, y * (wide + 11.5f * e), top - 5 * e + 4 * back), c = H(x + 1 - 7 * back, y * (wide + 8.5f * e), top - 11.5f * e + 5 * back), m = (a + b + c) * (1 / 3f);
            Add(a, 3 * hs, b, 3.8f * hs, Part.ear, 0, F); Add(a, 3 * hs, c, 3.6f * hs, Part.ear, 3, F); Add(b, 3.8f * hs, c, 3.6f * hs, Part.ear, 3, F); Add(m, 6.2f * e * hs, m, 6.2f * e * hs, Part.ear, 3, F);
        }

        // Face: eyes like marbles, and a flat snout between them
        if (!dark && !folded) foreach (float y in new[] { 1f, -1f })      // dark glasses hide them. The shader draws those of a pug with folds, and its nose
        {
            V3 n = F * 0.92f + L * (y * 0.39f), at = bull ? H(11.5f, y * 11.2f, 5.2f) : H(10, y * 12.4f, 1); float seen = ViewDir(n).z;
            layer = head + (face < 0 ? 0.5f : Depth(at) > Depth(H(14, 0, -4)) + 3 ? 4 : s.bull ? 3.45f : 2) + y * 0.1f;      // from behind, the ears are in front of them. A bulldog's sit on top of its cheeks
            float r = 4.8f * s.eyeSize * (s.accessory == Accessory.glasses ? 1.12f : 1) * hs * smooth((seen + 0.04f) * 8); if (r > 0.5f) Add(at, r, at, r, Part.eye, 0, n);
        }
        bool there = face > -0.2f;
        layer = head + (there ? 3 : -3);
        if (s.bull) Jowls(there, head);
        else if (folded)
        {   // a wide mask, with cheeks that hang over the chin, and the nose high up
            float open = 4 * pose.mouth; Add(H(14, 1.8f, -2.4f), 4.9f * hs, H(14, -1.8f, -2.4f), 4.9f * hs, Part.muzzle, 0, U);
            foreach (float y in new[] { 1f, -1f }) Add(H(13.5f, y * 4, -6.5f), 5.8f * hs, H(12.5f, y * 6.6f, -10.5f), 6 * hs, Part.muzzle, 3, U);
            Add(H(12.5f, 2, -12.6f - open), 4.9f * hs, H(12.5f, -2, -12.6f - open), 4.9f * hs, Part.muzzle, 3, U);
        }
        else
        {
            Add(H(12.5f, 5.4f, -8.5f), 6.2f * hs, H(12.5f, -5.4f, -8.5f), 6.2f * hs, Part.muzzle, 0, U);
            Add(H(12.5f, 0.4f, -1.8f), 5.6f * hs, H(12.5f, -0.4f, -1.8f), 5.6f * hs, Part.muzzle, 4, U);
            Add(H(11.5f, 0.8f, -10.8f - 4 * pose.mouth), 7 * hs, H(11.5f, -0.8f, -10.8f - 4 * pose.mouth), 7 * hs, Part.muzzle, 4, U);
        }
        layer = head + (there ? dark || s.accessory == Accessory.glasses ? 4.5f : 3.6f : -3.6f);       // glasses sit behind the nose
        float rise = bull ? 4.5f : 0, tip = bull ? 13 : 17;       // a bulldog's nose lies flat between its eyes, so that it stays there when the head turns
        if (!folded) { Add(H(tip, 1.7f, rise - 1.5f), 2.4f * hs, H(tip, -1.7f, rise - 1.5f), 2.4f * hs, Part.nose, 0, U); Add(H(tip, 0, rise - 1.8f), 2.8f * hs, H(tip, 0, rise - 3), 2.3f * hs, Part.nose, 2, U); }
        layer = head + (there ? s.bull ? 2.95f : 3.5f : -3.5f);
        if (tongue > 0.05f) Add(H(bull ? 13.5f : folded ? 21 : 18, 0, bull ? -11.7f : folded ? -9 : -11), 2.7f * hs, H(bull ? 14 : folded ? 21.5f : 18.5f, 0, (bull ? -10.2f : -11) - 6 * tongue), 2.9f * hs, Part.tongue, 0, U);
        // Drool: a sticky thread from the corner of the mouth, thin in the middle, with a heavy drop at its end. At its longest it hangs three quarters of the way down. A bulldog's hangs from its jowls
        if (s.bull) { if (there && !rolling) Slobber(head, ear, time); }
        else if (pose.drool > 0.02f)
        {
            float d = min(pose.drool, 1), corner = 4.3f * clamp(ear * 4, -1, 1) * (1 - 0.6f * pose.slurp), thread = 1.5f - 0.7f * d;
            V3 lip = folded ? H(20.5f, corner * 1.1f, -12) : H(17, corner, -12), sway = new V3(cos(time * 2.1f), sin(time * 2.7f) * 1.5f, sin(time * 7) * 0.8f) * d, end = lip + new V3(0, 0, (5.5f - lip.z) * 0.75f * d) + sway;
            V3 above = V3.Mix(end, lip, min(0.5f, 7 / max(1, (lip - end).Length)));
            layer = there ? head + 3.55f : -13.55f;         // seen from behind, everything hides it
            Add(lip, thread + 0.6f, above, thread, Part.drool, 0); Add(above, thread, end, 2.1f + 0.9f * d, Part.drool, 2);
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

    /// The saliva of a bulldog gathers under the edge of each jowl and hangs down from there, as clear as glass: wide where it sticks to the lip, thin in the middle, and with a long slim drop at its end. There is always some of it. When nothing happens, one thread on each side sinks towards the ground and a third one follows, and now and then a drop lets go.
    void Slobber(float head, float ear, float time)
    {
        float d = min(pose.drool, 1);
        foreach (float y in new[] { 1f, -1f })
        {
            float size = smooth((y * ear + 0.75f) * 4) * hs; if (size < 0.3f) continue;      // not on the far side
            V3 tip = y > 0 ? dripL : dripR, across = new V3(ch, -sh, 0) * (-y * hs);         // towards the mouth
            V3 Edge(float x) => tip + across * x - new V3(0, 0, ((float)Math.Sqrt(55 - x * x) - 0.4f) * hs);
            V3 Hang(Part part, float x, float length, float big, int n)      // a thread or a short drop, and where it ends. It never goes into the ground
            {
                V3 top = Edge(x), sway = new V3(cos(time * 2.1f + n), sin(time * 2.7f + n) * 1.5f, sin(time * 7 + n) * 0.6f) * (length / 16), end = top - new V3(0, 0, max(0, min(length * hs, top.z - 2))) + sway;
                if (part == Part.slobber) { Add(top, 0.6f * size, end, big * size, part, 1.8f); return end; }
                V3 waist = V3.Mix(top, end, 0.35f); float thin = (0.6f - 0.25f * clamp01(length / 12)) * size;
                Add(top, 1.1f * size, waist, thin, part, 1.8f); Add(waist, thin, end, big * size, part, 0.8f); return end;
            }
            layer = head + (y > 0 ? 2.96f : 2.97f);       // it runs out from under the lip
            Add(Edge(-0.4f), 0.7f * size, Edge(4), 0.7f * size, Part.slobber, 0);
            if (y > 0) { Hang(Part.drool, 0, 5 + 9 * d, 1.15f, 0); Hang(Part.slobber, 3.8f, 4.4f, 0.95f, 1); Hang(Part.slobber, 6.9f, 4.4f, 0.7f, 2); continue; }
            Hang(Part.drool, 0.2f, 5.6f + 11 * d, 1.2f, 3); V3 last = Hang(Part.drool, 4.2f, 4.4f + 3.4f * d, 1, 4);
            float fall = time % 2.3f / 0.55f; if (d < 0.35f || fall > 1) continue;
            last.z += (2 - last.z) * fall * fall; layer = head + 2.98f; Add(last + new V3(0, 0, 1.8f * hs), 0.35f * size, last, 0.65f * size, Part.slobber, 0);      // the one that lets go
        }
    }

    /// The lower half of a bulldog's head. It is as round as a ball, and its bottom is the chin, so that the two have one outline. The mouth and its teeth are painted on it. The jowls are the cheeks: they lie on both sides of the mouth, without a line around them. They hang loose, and swing along behind the head.
    void Jowls(bool there, float head)
    {
        float open = gape, front = there ? 1 : -1, arch = smooth(open / 0.35f);
        layer = head; for (int i = 0; i < 3; i++)
        {
            float x = i / 2f, r = (18 - 2.2f * x * x) * hs, up = -4.2f + 1.2f * x * x - 2 * open;       // a little wider than high
            Add(H(-1, 0.1f + 8 * x, up), r, H(-1, -0.1f - 8 * x, up), r, Part.head, i == 0 ? 8 : 2, U);
        }
        layer = head + 2.9f * front; Add(H(9, 6, -9.6f - 4.5f * open), 14.6f * hs, H(9, -6, -9.6f - 4.5f * open), 14.6f * hs, Part.chin, 0, U);      // where the mouth is. It ends where the head does
        V3 w = new V3(camS * sh, camS * ch, camC), a = new V3(w.x, w.y * cx + w.z * sx, w.z * cx - w.y * sx), sky = new V3(a.x * cy - a.z * sy, a.y, a.x * sy + a.z * cy);      // up on the screen, seen from the bulldog
        V3 hang = (U + sky) * (-0.5f * hs);
        layer = head + 3 * front; Add(H(12.5f, 0.4f, 1.2f), 5.6f * hs, H(12.5f, -0.4f, 1.2f), 5.6f * hs, Part.muzzle, 0, U); Add(H(12.5f, 6, -2.4f), 4.6f * arch * hs, H(12.5f, -6, -2.4f), 4.6f * arch * hs, Part.muzzle, 1, U);
        foreach (float y in new[] { 1f, -1f })
        {
            V3 loose = y > 0 ? pose.jowlL : pose.jowlR, cheek = H(9.5f, y * (16 + open), -3), aside = L * (y * hs);
            V3 mid = cheek + hang * 2.5f + aside * open + loose * 0.4f, tip = cheek + hang * (4.5f + open) + aside * (0.5f + 1.5f * open) + loose;
            float floor = rolling ? 0 : max(0, 6.5f - tip.z); tip += new V3(0, 0, floor * 0.8f) + aside * (floor * 0.35f);      // asleep, they lie on the ground
            if (y > 0) dripL = tip; else dripR = tip;
            float full = clamp(loose.z * 0.07f, -0.5f, 0.6f) * hs;                                                             // pushed up they get thicker, pulled down thinner
            layer = head + 3 * front; Add(H(12.5f, y * (5 + arch), -4.7f + 1.9f * arch), (5.7f - 1.1f * arch) * hs, H(11, y * (14 + open), -3.6f), 5.2f * hs, Part.muzzle, 1.5f, U);      // open, the lips are one wide arch
            Add(cheek, 7.8f * hs, mid, 7.7f * hs + full * 0.5f, Part.jowl, 3, U, 0, 0.5f); Add(mid, 7.7f * hs + full * 0.5f, tip, 7.4f * hs + full, Part.jowl, 2, U, 0.5f, 1);
            layer = head; Add(cheek, 7.8f * hs, mid, 7.7f * hs + full * 0.5f, Part.head, 7, U); Add(mid, 7.7f * hs + full * 0.5f, tip, 7.4f * hs + full, Part.head, 2, U);      // the same again as a part of the head, so that they have one outline
        }
    }
}
