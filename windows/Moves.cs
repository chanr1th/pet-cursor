using System;
using static M;

/// What a person does just for fun while nothing happens, one after the other.
enum Fun { none, laugh, silly, puff, heart, cool, thanks, wave, cry }

/// How a person moves. The same as Moves.swift on the Mac. Animals have their poses in Pose.cs and Toys.cs.
static class Moves
{
    public static readonly Pose Stand = new Pose { hip = new V3(-1, 0, 25), chest = new V3(0.5f, 0, 42), head = new V3(1, 0, 75.5f), fl = new V3(3, 15, 30), fr = new V3(3, -15, 30), hl = new V3(0, 7.5f, 3), hr = new V3(0, -7.5f, 3), lift = 1, eyeOpen = 1 };
    public static float Length(this Fun f) { switch (f) { case Fun.wave: return 3; case Fun.cool: case Fun.cry: return 4.6f; default: return 3.8f; } }

    /// 1 between two moments, 0 outside, with soft ends.
    static float During(float x, float from, float to, float soft = 0.25f) => smooth((x - from) / soft) * (1 - smooth((x - to) / soft));

    /// The wheels are for flying. For everything else he puts them away.
    public static bool Flies(Act a, float t) => a == Act.walk || a == Act.run || a == Act.drag || a == Act.roll || a == Act.fall && t < 0.8f;

    public static void Pose(Animator a, ref Pose p, ref Mood m)
    {
        float t = a.t, now = a.time, bob = sin(now * 2.1f), look = wrapAngle(-PI / 2 - a.heading), turn = 0.55f; bool mirror = cos(a.heading) > 0 || a.act == Act.play && a.toy == Plaything.pee;
        p.chest.z += 0.25f * bob; p.head.z += 0.5f * bob; p.fl += new V3(0, 0.5f * bob, 0.4f * bob); p.fr += new V3(0, -0.5f * bob, 0.4f * bob); m.wind = 0.1f + 0.06f * sin(now * 1.7f);
        if (a.fun == Fun.none && (a.act == Act.idle || a.act == Act.walk || a.act == Act.sit)) Smile(ref m);
        switch (a.act)
        {
            case Act.idle: break;
            case Act.walk: Fly(ref p, ref m, a, 0); turn = 0.7f; break;
            case Act.run: Fly(ref p, ref m, a, 1); turn = 0.7f; break;
            case Act.sit: Sit(ref p, ref m, now); break;
            case Act.loading:           // arms folded, tapping his foot, while a ring of sparks goes round above him
                Fold(ref p, ref m); p.headRoll = 0.12f * sin(now * 1.3f); p.headPitch = 0.1f; m.lookX = sin(now * 1.3f); m.lookY = 0.7f; m.browL = 0.9f; m.browR = 0.2f; m.smile = 0.2f; m.wide = 3.6f; m.shift = 0.4f; p.hr.z += 1.6f * max(0, sin(now * 9)); break;
            case Act.sleep: if (t < 0.5f) Sit(ref p, ref m, now); else Lie(ref p, ref m, now); m.lidL = m.lidR = t < 0.35f ? 0.3f : 0; m.arch = -1; m.smile = 0.5f; m.wide = 3.2f; m.open = 0.12f + 0.12f * sin(now * 1.6f); break;
            case Act.wake: if (t < 0.2f) Lie(ref p, ref m, now); else Yawn(ref p, ref m, t < 0.7f ? 1 : 0.3f, now); break;
            case Act.stretch: Yawn(ref p, ref m, During(t, 0.05f, 1.05f, 0.2f), now); break;
            case Act.leftPaw: case Act.rightPaw: case Act.bothPaws: Punch(ref p, ref m, t, a.act != Act.rightPaw, a.act != Act.leftPaw); mirror = false; break;
            case Act.drag:              // his red ribbon is around the pointer, and he leans back and pulls
            {
                float tug = sin(now * 7); p.hip = new V3(-6, 0, 20); p.chest = new V3(-11 - tug, 0, 36); p.head = new V3(-13 - tug, 0, 68.5f); p.fl = new V3(8 - tug * 1.5f, 3, 34); p.fr = new V3(5 - tug * 1.5f, -4, 32); p.hl = new V3(9, 7, 3); p.hr = new V3(1, -8, 3); p.headPitch = 0.12f; p.lift = 7;
                m.gripL = m.gripR = 1; m.silk = 1; m.wind = 0.75f; m.fire = 1.4f; m.open = 0.42f; m.teeth = 2; m.smile = -0.4f; m.wide = 6.2f; m.frownL = m.frownR = 0.8f; m.browL = m.browR = -0.7f; m.lidL = m.lidR = 0.62f; m.low = 0.22f; break;
            }
            case Act.fall: Dizzy(ref p, ref m, t, now); break;
            case Act.purr:              // giggles, with both hands at the cheeks
                Laugh(ref m, now, 0.55f); p.head += new V3(0, sin(now * 30) * 0.5f, abs(sin(now * 11)) * 1.2f); p.fl = new V3(13, 15, 58); p.fr = new V3(13, -15, 58); m.gripL = m.gripR = 0.25f; m.palmL = m.palmR = 0.2f; m.tipL = m.tipR = 0.8f; m.blush = 1.3f; m.kneeL = m.kneeR = -0.3f; p.hl.y = 5; p.hr.y = -5; p.lift += 2 * abs(sin(now * 11)); break;
            case Act.meow:              // calls out and waves, with a laugh from ear to ear, because that is what we hear
            {
                float k = smooth(t / 0.12f) * (1 - smooth((t - 0.8f) / 0.25f)); Grin(ref m, now, k); p.head.z += 1.5f * k; p.headPitch = 0.05f * k; p.squash = 0.05f * k;
                Wave(ref p, ref m, t, k); break;
            }
            case Act.roll:              // a somersault, wheels and all
                p.hip = new V3(-5, 0, 21); p.chest = new V3(3, 0, 36); p.head = new V3(9, 0, 60); p.hl = new V3(7, 7, 6); p.hr = new V3(7, -7, 6); p.fl = new V3(16, 10, 19); p.fr = new V3(16, -10, 19); p.headPitch = -0.35f; p.rollY = a.rollAngle; p.lift = 22;
                m.gripL = m.gripR = 0.8f; m.wind = 0.5f; m.fire = 1.5f; Laugh(ref m, now, 0.5f); break;
            case Act.play: Play(a.toy, a.t, now, ref p, ref m); break;
            case Act.treat: Dine(ref p, ref m, t, now); break;
        }
        if (a.fun != Fun.none) Show(a.fun, a.funTime, now, ref p, ref m);
        if (Flies(a.act, t)) p.lift += 10; else m.wheel = m.fire = 0;       // the wheels stand below his feet. He is on the ground without them
        if (mirror) Mirror(ref p, ref m);           // what the poses above do with one hand is on the side that we see best
        if (a.act == Act.play && a.toy == Plaything.bored)       // he lies straight across the picture, wherever he looks
        {
            float q = look * (1 - smooth((abs(look) - 2) / 0.7f)), c = cos(q), n = sin(q); turn = 2; V3 Around(V3 v) => new V3(v.x * c - v.y * n, v.x * n + v.y * c, v.z);
            p.hip = Around(p.hip); p.chest = Around(p.chest); p.head = Around(p.head); p.fl = Around(p.fl); p.fr = Around(p.fr); p.hl = Around(p.hl); p.hr = Around(p.hr);
        }
        if (a.act == Act.play && a.toy == Plaything.pee)        // it is always the left hand that he spreads out, pointing to 8 o'clock on the screen
        {
            Pee(t, out float away, out _, out _, out _, out _); turn *= 1 - away; float wag = sin(t * 2.6f); p.fl = V3.Mix(p.fl, new V3(-10, 25, 32 + 1.5f * wag), away); m.gripL += (0 - m.gripL) * away; m.palmL += (1.2f - m.palmL) * away; m.tipL += (0.35f - m.tipL) * away;
        }
        p.headYaw += clamp(look, -turn, turn) * (1 - smooth((abs(look) - 2) / 0.7f));       // and he looks at us, except when he flies away
        if (a.act == Act.idle || a.act == Act.walk || a.act == Act.run)
        {
            float lean = a.push * 0.16f, bend = clamp(a.turnRate * 0.09f, -1, 1); p.rollY += lean; p.headPitch += lean * 0.8f; p.rollX -= bend * 0.16f; p.headRoll += bend * 0.10f;
        }
        bool awake = a.act == Act.idle || a.act == Act.sit || a.act == Act.walk || a.act == Act.run || a.act == Act.loading || a.act == Act.play; if (awake && a.blink) p.eyeOpen = 0;
    }

    static void Swap(ref float a, ref float b) { float c = a; a = b; b = c; }
    static void Mirror(ref Pose p, ref Mood m)
    {
        V3 Over(V3 v) => new V3(v.x, -v.y, v.z); V3 a = p.fl; p.fl = Over(p.fr); p.fr = Over(a); a = p.hl; p.hl = Over(p.hr); p.hr = Over(a); p.hip = Over(p.hip); p.chest = Over(p.chest); p.head = Over(p.head); p.headYaw = -p.headYaw; p.headRoll = -p.headRoll; p.rollX = -p.rollX;
        Swap(ref m.eyeL, ref m.eyeR); Swap(ref m.lidL, ref m.lidR); Swap(ref m.browL, ref m.browR); Swap(ref m.frownL, ref m.frownR); Swap(ref m.gripL, ref m.gripR); Swap(ref m.pointL, ref m.pointR); Swap(ref m.palmL, ref m.palmR); Swap(ref m.tipL, ref m.tipR); Swap(ref m.kneeL, ref m.kneeR); m.lookX = -m.lookX; m.shift = -m.shift; m.smirk = -m.smirk;
    }

    /// Skates through the air on his wheels: one leg pushes off to the back and the side while the other one glides, and the arms swing. `fast`: bent low like a racer, with the red silk behind him.
    static void Fly(ref Pose p, ref Mood m, Animator a, float fast)
    {
        float w = sin(a.time * (fast < 0.5f ? 4.6f : 8.5f)), l = max(0, w), r = max(0, -w);
        if (fast < 0.5f)
        {
            p.rollY = 0.12f; p.headPitch = 0.10f; p.lift = 9 + 1.5f * abs(w); p.hip = new V3(-2, -3 * w, 23.5f); p.chest = new V3(0.5f, -4 * w, 40.3f); p.head = new V3(2, -4.5f * w, 73.6f); p.rollX = 0.05f * w; p.hl = new V3(4 - 13 * l, 6.5f + 6 * l, 3 + 4 * l); p.hr = new V3(4 - 13 * r, -6.5f - 6 * r, 3 + 4 * r); p.fl = new V3(3 + 11 * w, 18, 33 + 3 * l); p.fr = new V3(3 - 11 * w, -18, 33 + 3 * r); m.palmL = m.palmR = -0.3f; m.scarf = 0.62f;
            m.gripL = m.gripR = 0.15f; m.wind = 0.6f; m.fire = 1.3f; return;
        }
        p.rollY = 0.30f; p.headPitch = 0.30f; p.lift = 10 + 2 * abs(w); p.hip = new V3(-6, -4 * w, 19.5f); p.chest = new V3(1, -5.5f * w, 35); p.head = new V3(6, -6 * w, 67.5f); p.rollX = 0.09f * w; p.hl = new V3(7 - 24 * l, 6.5f + 9 * l, 3 + 7 * l); p.hr = new V3(7 - 24 * r, -6.5f - 9 * r, 3 + 7 * r); p.fl = new V3(2 + 19 * w, 16 - 5 * l, 32 + 6 * l); p.fr = new V3(2 - 19 * w, -16 + 5 * r, 32 + 6 * r); m.scarf = 1;
        m.gripL = m.gripR = 0.8f; m.wind = 1.25f; m.fire = 1.7f; m.open = 0.34f; m.teeth = 2; m.smile = 2; m.wide = 6.6f; m.frownL = m.frownR = 0.55f; m.browL = m.browR = -0.5f; m.lidL = m.lidR = 0.62f; m.low = 0.16f;
    }
    /// Cross-legged on the ground, with the hands on the knees.
    static void Sit(ref Pose p, ref Mood m, float now)
    {
        float b = sin(now * 2.1f); p.hip = new V3(-4, 0, 8.5f); p.chest = new V3(-2.5f, 0, 25.5f + 0.3f * b); p.head = new V3(-1.5f, 0, 59 + 0.6f * b); p.hl = new V3(10, -4, 4); p.hr = new V3(7, 5, 3.4f); p.fl = new V3(8, 15, 15 + 0.3f * b); p.fr = new V3(8, -15, 15 + 0.3f * b); p.lift = 1;
        m.kneeL = m.kneeR = 1; m.gripL = m.gripR = 0.4f; m.palmL = m.palmR = -1.2f; m.flat = 1;
    }
    /// Lies on his back, hands behind the head, one leg over the other.
    static void Lie(ref Pose p, ref Mood m, float now)
    {
        float b = sin(now * 1.6f); p.hip = new V3(1, 0, 7); p.chest = new V3(-10, 0, 19.5f + 0.4f * b); p.head = new V3(-23, 0, 45 + 0.8f * b); p.headPitch = 0.34f; p.hl = new V3(27, 2, 13); p.hr = new V3(24, -7, 5); p.fl = new V3(-19, 15, 38); p.fr = new V3(-19, -15, 38); p.lift = 1;
        m.kneeL = m.kneeR = 0.15f; m.gripL = m.gripR = 0.5f; m.wind = 0.02f; m.flat = 1;
    }
    /// Folded arms.
    static void Fold(ref Pose p, ref Mood m) { p.fl = new V3(9.5f, -4.5f, 36.5f); p.fr = new V3(10.5f, 5, 38.5f); m.gripL = m.gripR = 0.6f; m.palmL = m.palmR = 0; }
    static void Yawn(ref Pose p, ref Mood m, float k, float now)
    {
        p.fl = V3.Mix(p.fl, new V3(-2, 15, 63), k); p.fr = V3.Mix(p.fr, new V3(-2, -13, 65), k); p.chest.z += 1.5f * k; p.head += new V3(-1.5f, 0, 1.5f) * k; p.headPitch += 0.16f * k; p.squash = 0.05f * k;
        m.gripL = m.gripR = 0.45f + 0.5f * k; m.lidL = m.lidR = 0.92f * (1 - k); m.arch = 0.3f; m.open = 0.85f * k; m.wide = 5.6f - 2 * k; m.smile = 1.3f - 1.6f * k; m.teeth = 0; m.browL = m.browR = 1.2f * k; m.tears = 0;
    }
    /// Jumps down at the pointer with a fist in front, or with both.
    static void Punch(ref Pose p, ref Mood m, float t, bool left, bool right)
    {
        bool both = left && right; m.gripL = m.gripR = 1; m.frownL = m.frownR = 0.9f; m.browL = m.browR = -0.6f; m.lidL = m.lidR = 0.75f;
        if (t < 0.07f)
        {
            p.lift = both ? 21 : 14; p.squash = 0.07f; p.chest += new V3(-2, 0, 1); p.head += new V3(-3, 0, 1); V3 up = new V3(-5, 0, 47); if (both) up = new V3(-3, 0, 62); if (left) p.fl = up + new V3(0, 13, 0); if (right) p.fr = up + new V3(0, -13, 0); m.open = 0.3f; m.teeth = 2;
        }
        else if (t < 0.3f)
        {
            p.lift = 3; p.hip = new V3(4, 0, 18.5f); p.chest = new V3(16, 0, 29); p.head = new V3(27, 0, 58); p.headPitch = -0.08f; p.squash = both ? -0.12f : -0.07f; p.hl = new V3(-4, 8, 3); p.hr = new V3(-4, -8, 3); m.open = 0.7f; m.teeth = 2; m.wide = 6.4f; m.smile = 1; m.wind = 0.5f;
            if (left) p.fl = new V3(35, both ? 4.5f : 1.5f, 8); else p.fl = new V3(-2, 16, 34); if (right) p.fr = new V3(35, both ? -4.5f : -1.5f, 8); else p.fr = new V3(-2, -16, 34);
        }
    }
    /// Too many turns. The wheels go out, he sits down and everything goes round.
    static void Dizzy(ref Pose p, ref Mood m, float t, float now)
    {
        m.dizzy = 1; m.lidL = m.lidR = 0.95f; m.eyeL = 1.12f; m.eyeR = 0.95f; m.wide = 5; m.smile = -0.8f + 0.8f * sin(now * 5); m.browL = 1; m.browR = 0.3f; m.frownL = m.frownR = -0.6f; m.gripL = m.gripR = 0.3f;
        if (t < 0.8f) { p.fl = new V3(1, 24, 44); p.fr = new V3(1, -24, 44); p.hl = new V3(-3, 9, 3); p.lift = 13; m.open = 0.6f; m.wide = 5.6f; m.wind = 0.2f; m.fire = 1.6f; return; }
        float q = t < 2.2f ? 1 : 0, w = now * 5; p.hip = new V3(-3, 0, 8.5f); p.chest = new V3(-3 + cos(w), sin(w) * 1.5f, 25.5f); p.head = new V3(-1 + 3 * cos(w), 4 * sin(w), 58); p.headRoll = 0.22f * sin(w); p.hl = new V3(19, 10, 3); p.hr = new V3(17, -11, 3.5f); p.fl = new V3(3, 17, 11); p.fr = new V3(3, -17, 11); p.lift = 1;
        m.kneeL = m.kneeR = 0.4f; m.tongue = q; m.open = 0.3f; m.flat = 1;
    }
    /// Laughs with his eyes shut: heavy lids, and a grin up to his ears with two rows of small pointed teeth.
    static void Laugh(ref Mood m, float now, float open) { m.lidL = m.lidR = 0; m.arch = 0.3f; m.low = 0.3f; m.open = 0.34f + 0.25f * open + 0.04f * sin(now * 22); m.smile = 2.7f; m.wide = 10.6f; m.teeth = 3; m.browL = m.browR = 0.8f; m.frownL = m.frownR = -0.3f; m.blush = 1.2f; m.smirk = 0; }
    /// His normal face: a wide, crooked smile that shows a few teeth, and brows that don't promise anything good.
    static void Smile(ref Mood m) { m.wide = 8.6f; m.smile = 1.6f; m.smirk = 0.8f; m.open = 0.13f; m.teeth = 1; m.browL = 0.6f; m.browR = 0.2f; m.frownL = -0.6f; m.frownR = -0.9f; m.blush = 1; }
    /// The mouth wide open from ear to ear, with small pointed teeth and round eyes.
    static void Grin(ref Mood m, float now, float k)
    {
        m.open = (0.98f + 0.10f * sin(now * 22)) * k; m.smile = 1.3f + 0.9f * k; m.smirk = 0.25f * (1 - k); m.teeth = 3; m.blush = 0.8f + 0.5f * k; m.wide = 5.6f + 6 * k; m.browL = m.browR = 0.9f * k; m.frownL = m.frownR = -0.15f * k; m.lidL = m.lidR = 0.92f + 0.08f * k; m.low = 0.02f * (1 - k); m.iris = 0.95f - 0.1f * k;
    }
    /// The hand is beside the face, where the head doesn't hide it.
    static void Wave(ref Pose p, ref Mood m, float t, float k) { p.fr = V3.Mix(p.fr, p.chest + new V3(13, -22 - 2.4f * sin(t * 13), 15), k); m.gripR += (0 - m.gripR) * k; m.palmR += (1.55f - m.palmR) * k; m.tipR = 0.9f * k; }

    /// Six of the funniest and cutest faces of his stickers, and two more. They look good standing and sitting.
    static void Show(Fun f, float t, float now, ref Pose p, ref Mood m)
    {
        float n = f.Length(), k = smooth(t / 0.3f) * (1 - smooth((t - n + 0.35f) / 0.35f)); V3 c = p.chest, h = p.head; void Hands(ref Pose q, V3 l, V3 r) { q.fl = V3.Mix(q.fl, l, k); q.fr = V3.Mix(q.fr, r, k); }
        float To(float x, float goal) => x + (goal - x) * k;
        switch (f)
        {
            case Fun.laugh:             // points at you and can't stop laughing
                Grin(ref m, now, k); Hands(ref p, c + new V3(8.5f, 3, -9), c + new V3(17, -9, -1)); m.gripR = To(m.gripR, 1); m.pointR = k; m.gripL = To(m.gripL, 0.3f); m.palmR = To(m.palmR, -0.6f);
                p.head += new V3(-1.5f, 0, abs(sin(now * 11)) * 1.4f) * k; p.chest.z += abs(sin(now * 11)) * 0.7f * k; p.headPitch += 0.14f * k; p.headRoll += (0.12f + 0.05f * sin(now * 3)) * k; break;
            case Fun.silly:             // one eye big, one eye small, all teeth, and fingers wiggling at the ears
            {
                float w = sin(now * 9); Hands(ref p, h + new V3(1, 25, -13), h + new V3(1, -25, -13)); m.gripL = To(m.gripL, 0.15f + 0.35f * max(0, w)); m.gripR = To(m.gripR, 0.15f + 0.35f * max(0, -w)); m.palmL = m.palmR = To(0, 1.5f); m.tipL = m.tipR = 0.8f * k;
                m.eyeL = To(1, 1.24f); m.eyeR = To(1, 0.82f); m.iris = To(m.iris, 0.72f); m.lidL = m.lidR = To(m.lidL, 1); m.cross = To(0, -0.75f); m.lookY = 0.3f * w * k; m.low = To(m.low, 0); m.open = To(0, 0.42f); m.teeth = 2; m.wide = To(m.wide, 8); m.smile = To(m.smile, 2.4f); m.smirk = 0; m.tongue = During(t, 1.7f, 3); m.browL = To(0, 1.5f); m.browR = To(0, 0.2f);
                p.headRoll += 0.24f * sin(now * 3.2f) * k; break;
            }
            case Fun.puff:              // eyes wide open and cheeks full of air, until he can't any more
            {
                float full = During(t, 0.25f, 2.7f, 0.3f), late = smooth((t - 1.2f) / 1.4f) * full, out1 = During(t, 2.8f, 3.4f, 0.15f); m.puff = full; m.lidL = m.lidR = To(m.lidL, 1); m.low = To(m.low, 0); m.eyeL = m.eyeR = To(1, 1.08f); m.iris = To(m.iris, 0.7f); m.cross = 0.15f * k; m.wide = To(m.wide, 3.4f); m.smile = To(m.smile, -0.7f); m.smirk = To(m.smirk, 0.5f); m.shift = 0.35f * full; m.blush = 0.7f + 0.9f * late; m.browL = m.browR = 1.1f * k; m.frownL = m.frownR = -0.35f * k; m.open = 0.55f * out1;
                Hands(ref p, c + new V3(9, 9.5f, -13), c + new V3(9, -9.5f, -13)); m.gripL = m.gripR = To(m.gripL, 1); p.head += new V3(0, sin(now * 45) * 0.8f, 1.2f) * late; p.head.z -= 2 * out1; break;
            }
            case Fun.heart:             // a heart, just for you
            {
                float beat = 1 + 0.08f * sin(now * 9), push = 3 * smooth((t - 0.5f) / 0.3f); Hands(ref p, c + new V3(11 + push, 9.5f, -1), c + new V3(11 + push, -9.5f, -1)); m.gripL = m.gripR = To(m.gripL, 0.22f); m.palmL = m.palmR = To(0, 0.2f); m.heart = During(t, 0.25f, 3.3f, 0.2f) * beat;
                m.lidL = To(m.lidL, 0.85f); m.lidR = t > 1.5f && t < 2.6f ? 0 : m.lidL; m.arch = 1; m.low = To(m.low, 0.2f); m.smile = To(m.smile, 2.1f); m.open = To(0, 0.28f); m.teeth = 1; m.blush = To(m.blush, 1.5f); m.browL = m.browR = 0.7f * k; p.headRoll += 0.2f * k; p.head += new V3(1, 1.5f, 0) * k; break;
            }
            case Fun.cool:              // sunglasses drop onto his nose, and he looks at you over the top. Number one
                p.shades = During(t, 0.35f, 4.1f, 0.35f); Hands(ref p, c + new V3(6, 13, -15), c + new V3(15, -17, 9)); m.gripL = To(m.gripL, 0.7f); m.gripR = To(m.gripR, 1); m.pointR = m.tipR = k; m.palmR = To(0, 1.2f); m.smile = To(m.smile, 1.5f); m.smirk = To(m.smirk, 0.6f); m.wide = To(m.wide, 7); m.open = 0.42f * k; m.teeth = 3; m.lidL = m.lidR = To(m.lidL, 0.95f); m.low = To(m.low, 0); m.iris = To(m.iris, 0.85f); m.browL = -0.2f * k + 0.9f * During(t, 1.4f, 3.4f); m.browR = -0.6f * k; m.frownL = m.frownR = 1.1f * k;
                p.headRoll += 0.10f * k; p.headPitch += (0.10f + 0.05f * sin(now * 5)) * k; p.head.z += 0.6f * sin(now * 5) * k; break;
            case Fun.thanks:            // palms together and a bow, the way people say hello and thank you in Cambodia
            {
                float bow = During(t, 0.8f, 2.6f, 0.35f); Hands(ref p, c + new V3(12.5f, 2.3f, 5 - 1.5f * bow), c + new V3(12.5f, -2.3f, 5 - 1.5f * bow)); m.gripL = m.gripR = To(m.gripL, 0); m.palmL = m.palmR = 0; m.tipL = m.tipR = 0.92f * k; p.chest += new V3(4, 0, -1.2f) * bow; p.head += new V3(9, 0, -3.5f) * bow; p.fl += new V3(4, 0, 0) * bow; p.fr += new V3(4, 0, 0) * bow; p.headPitch -= 0.26f * bow;
                m.lidL = m.lidR = To(m.lidL, 0.85f) * (1 - bow); m.arch = 1; m.low = To(m.low, 0.2f); m.smile = To(m.smile, 2); m.wide = To(m.wide, 6.2f); m.browL = m.browR = 0.6f * k; m.blush = To(m.blush, 1.1f); break;
            }
            case Fun.wave:              // hello, you there!
                Wave(ref p, ref m, t, k); m.lidL = m.lidR = To(m.lidL, 0.88f); m.smile = To(m.smile, 2.2f); m.open = To(0, 0.6f); m.teeth = 1; m.wide = To(m.wide, 6.2f); m.browL = m.browR = 1.1f * k; m.blush = To(m.blush, 1); p.headRoll += (0.14f + 0.05f * sin(t * 13)) * k; p.head.z += abs(sin(t * 6.5f)) * k; break;
            case Fun.cry:               // cries a river, and then peeks if anybody noticed
            {
                float peek = During(t, 2.9f, 4.1f, 0.2f), sad = k * (1 - peek); m.tears = sad; m.lidL = To(m.lidL, 0.95f); m.lidR = To(m.lidR, 0.95f - 0.5f * peek); m.lookX = 0.6f * peek; m.lookY = 0.15f * sad; m.iris = To(m.iris, 0.85f); m.low = To(m.low, 0.02f); m.open = (0.95f + 0.10f * sin(now * 20)) * sad; m.teeth = 3; m.wide = 5.6f + 2.2f * sad; m.smile = 1.3f - 3.7f * sad; m.smirk = 0.25f + peek; m.browL = 0.9f * sad + 1.3f * peek; m.browR = 0.9f * sad; m.frownL = m.frownR = -1.3f * sad; m.blush = To(m.blush, 1.2f);
                Hands(ref p, c + new V3(11, 9, -6), c + new V3(11, -9, -6)); m.gripL = m.gripR = To(m.gripL, 0.95f); p.head += new V3(1.5f, sin(now * 22) * 0.5f * sad, -1.5f + 0.8f * abs(sin(now * 8))) * k; p.headRoll += 0.12f * sin(now * 4) * sad + 0.16f * peek; break;
            }
        }
    }

    // ---- his own games
    const float Up = 0.92f, Lead = 0.03f;       // from one kick to the next, and how much earlier the leg starts, because it needs a moment
    /// Where the shuttlecock is, how it stands, which foot is next, and how far the kick has come: four kicks from foot to foot, a very high one, and then it lands on his head.
    public static void Kick(float t, out V3 at, out V3 up, out int foot, out float q)
    {
        float u = t % 9.2f; int n = (int)(u / Up); q = frac(u / Up); up = new V3(0, 0, 1); V3 From(int i) => new V3(17, i % 2 == 0 ? -3.5f : 3.5f, 25);
        foot = n % 2; at = V3.Mix(From(n), From(n + 1), q); at.z += (n % 4 == 3 ? 62 : 50) * 4 * q * (1 - q);
        V3 top = new V3(2, 0, 104); float s = u - 5 * Up, ahead = 1;      // ahead: it flies around his big head, not through it
        if (s >= 0 && s < 1.5f) { q = s / 1.5f; foot = 1; at = V3.Mix(From(5), top, q); at.z += 74 * 4 * q * (1 - q); ahead = 1 - smooth((q - 0.3f) / 0.4f); }                       // the high one
        else if (s >= 1.5f && s < 3.4f) { q = 1; ahead = 0; at = top + new V3(0, 0, 0.6f * sin(t * 9)); up = new V3(0.12f * sin(t * 5), 0.2f * sin(t * 4), 1).Unit; }       // on his head
        else if (s >= 3.4f) { float v = (s - 3.4f) / (9.2f - 5 * Up - 3.4f); q = v; foot = 0; at = V3.Mix(top, From(0), smooth(v)); at.z = top.z + (25 - top.z) * v + 30 * 4 * v * (1 - v); ahead = smooth((v - 0.08f) / 0.32f); }
        at.x += 23 * ahead * smooth((at.z - 32) / 22);
        float tilt = (n % 2 == 0 ? 0.35f : -0.35f) * sin(q * 2 * PI); if (s < 1.5f) up = new V3(0.1f, tilt, 1).Unit;
    }
    static void Play(Plaything toy, float t, float now, ref Pose p, ref Mood m)
    {
        switch (toy)
        {
            case Plaything.pee:         // turns his back on us, and is in front of a jade pot. He looks up, whistles, checks over his shoulder that nobody watches, shivers, and comes back very pleased with himself
            {
                Pee(t, out float away, out _, out float flow, out float peek, out float shiver); float easy = flow * (1 - peek), shake = sin(t * 48) * shiver, w = sin(t * 1.9f); Smile(ref m);
                p.fl = V3.Mix(new V3(2, 14.5f, 29), new V3(10.5f, 3.4f, 27), away); p.fr = V3.Mix(new V3(2, -14.5f, 29), new V3(10.5f, -3.4f, 27), away); m.gripL = m.gripR = 0.75f; p.hip += new V3(2.5f * away, 0.5f * shake, 0); p.chest += new V3(-1.5f * away, 0.9f * shake + 0.6f * w * away, 0); p.head += new V3(-3 * away, 1.2f * shake + 1.2f * w * easy, 0.8f * shiver);
                p.hl += new V3(0, 2.5f, 0) * away; p.hr += new V3(0, -2.5f, 0) * away; p.headPitch = 0.24f * easy; p.headRoll = 0.07f * w * easy; p.headYaw = 1.45f * peek;
                if (away > 0.5f) { m.lookY = 0.6f * easy; if (peek > 0.4f) { m.lookX = 0.5f; m.browL = m.browR = 0.8f; } else if (shiver > 0.3f) { m.lidL = m.lidR = 0; m.arch = 1; } else { m.wide = 2.2f; m.open = 0.22f; m.teeth = 0; m.smirk = 0; m.lidL = m.lidR = 0.6f; } } else { m.lidL = m.lidR = 0.85f; m.browL = m.browR = 0.8f; p.headPitch = 0.10f; } break;
            }
            case Plaything.juice:
            {
                Toys.Drink(t, out float sip, out _, out float down); float sway = sin(t * 2.2f); Sit(ref p, ref m, now); p.shades = 1; p.head += new V3(1.5f - 2 * down, sway, 1.4f * down - 0.6f * sip); p.headPitch = -0.04f + 0.2f * down; p.headRoll = sway * (0.05f + 0.1f * down);
                V3 glass = p.chest + new V3(14.5f, 0, -1 - 5 * down); p.fl = glass + new V3(-1.5f, 5.6f, 0); p.fr = glass + new V3(-1.5f, -5.6f, 0); m.gripL = m.gripR = 0.5f; m.palmL = m.palmR = 0;
                m.wide = 2.2f + 4.4f * down; m.smile = 0.2f + 2 * down; m.smirk = 0; m.puff = 0.35f * sip; m.open = 0.45f * During(t % 8, 5, 6.3f); m.teeth = 1; m.browL = m.browR = 0.5f + 0.8f * down; m.blush = 1; break;
            }
            case Plaything.bored:       // lies flat on his side, his head on one hand, the elbow far out on the ground, and a blade of grass between his lips. Nothing here, nothing there, and a long sigh
            {
                float u = t % 9, see = During(u, 0.4f, 3) - During(u, 3.4f, 5.3f), breath = During(u, 5.5f, 6.1f), slump = During(u, 6.2f, 8.4f), tap = During(u, 3.2f, 5), b = sin(now * 1.7f);
                p.hip = new V3(0, 14, 10.5f); p.chest = new V3(0, -2.5f, 11.5f + 0.8f * breath + 0.2f * b); p.head = new V3(5, -27, 34 + 1.2f * breath - 1.5f * slump + 0.3f * b); p.headRoll = 0.46f + 0.07f * slump; p.headPitch = -0.02f + 0.08f * breath - 0.06f * slump; p.fr = new V3(13, -42, 18.5f); m.gripR = 0.35f; m.tipR = 1; m.palmR = 0.2f;
                p.hl = new V3(5, 35, 8 + 2.5f * tap * abs(sin(t * 8))); p.hr = new V3(7, 38, 3.5f); p.fl = new V3(5, 16, 23); m.gripL = 0.35f; m.palmL = -0.3f; m.stalk = 1;
                m.lidL = 0.36f - 0.10f * slump + 0.2f * breath; m.lidR = m.lidL - 0.05f; m.arch = 0; m.lookX = 0.15f + see * 0.75f; m.lookY = -0.05f - 0.35f * slump; m.low = 0.02f; m.smile = -0.9f - 0.8f * slump; m.wide = 3.9f; m.smirk = -0.4f; m.shift = 0.5f; m.open = 0; m.teeth = 0; m.browL = -0.2f; m.browR = -0.7f; m.frownL = -0.5f - 0.5f * slump; m.frownR = 0.1f - 0.7f * slump; m.blush = 0.5f; m.wind = 0.02f; break;
            }
            case Plaything.spear:       // twirls it, thrusts three times until the tip burns, and then stands there like a hero, until he has to wink
            {
                Spear(t, out V3 at, out V3 way, out float hot); float u = t % 9.6f, twirl = 1 - smooth((u - 2.9f) / 0.3f), hero = smooth((u - 6) / 0.4f), hit = hot * (1 - hero), wink = During(u, 8, 9.1f, 0.15f); m.gripL = m.gripR = 1; m.scarf = 1 - twirl * 0.6f;
                p.fr = at + way * (4 + twirl - 17 * hero); p.fl = at - way * (11 - 6 * twirl - 24 * hero); m.palmL = m.palmR = 0.3f;
                p.hl = V3.Mix(new V3(-3, 15, 3), p.hl, twirl); p.hr = V3.Mix(new V3(5, -15, 3), p.hr, twirl); p.hip = V3.Mix(new V3(-2, -3 * hit, 19), p.hip, twirl); p.chest = V3.Mix(new V3(1, -7 * hit, 35.5f), p.chest, twirl); p.head = V3.Mix(new V3(3, -8 * hit, 68.5f), p.head, twirl); p.rollX = 0.08f * hit;
                m.frownL = m.frownR = 0.8f * (1 - wink); m.browL = m.browR = -0.6f + 1.4f * wink; m.lidL = m.lidR = 0.6f; m.low = 0.15f; m.smile = 0.6f + 1.4f * twirl - 1.1f * hero * (1 - wink) + wink; m.open = 0.7f * hit + 0.15f * twirl; m.teeth = 2; m.wide = 5.6f; m.wind = 0.15f + 0.3f * hit; if (wink > 0.5f) { m.lidL = 0; m.arch = 1; m.smirk = 1.2f; } p.headRoll = 0.12f * wink; break;
            }
            case Plaything.silk:        // whirls the ribbon beside him, writes an eight into the air, and then it dances around him on its own
            {
                float u = t % 9.8f, own = smooth((u - 6.1f) / 0.5f) * (1 - smooth((u - 9.3f) / 0.5f)), w = sin(t * 4.2f); p.fr = V3.Mix(Silk(t, 0), new V3(6, -19, 60 + 2 * w), own); p.fl = V3.Mix(new V3(-1, 22, 44 + 4 * w), new V3(6, 19, 60 - 2 * w), own); m.gripR = 1 - own; m.gripL = 0.1f; m.palmL = 0.8f; m.palmR = 1.4f * own; m.tipL = m.tipR = own;
                p.hip.y = 2 * w; p.chest.y = 3 * w; p.head += new V3(0, 3 * w, abs(w)); p.headRoll = 0.10f * w; p.hl += new V3(-6 * max(0, w), 2, 5 * max(0, w)); p.hr += new V3(-6 * max(0, -w), -2, 5 * max(0, -w)); m.lidL = m.lidR = 0.85f; m.smile = 2; m.wide = 6; m.open = 0.25f + 0.2f * own; m.teeth = 1; m.browL = m.browR = 0.7f; m.blush = 1.1f; m.lookX = -0.6f * (1 - own); m.lookY = 0.3f; m.wind = 0.25f; if (own > 0.5f) Laugh(ref m, now, 0.35f); break;
            }
            case Plaything.pig:         // rides on the flying pig, one arm in the air. It is a very bumpy ride, so the pig gets a pat at the end
            {
                Ride(t, out float hop, out _, out float tilt, out float glad); p.lift = 9 + hop; p.rollX = tilt; p.hip = new V3(-6, 0, 42); p.chest = new V3(-4 + 4 * glad, 0, 58.8f); p.head = new V3(-2 + 9 * glad, 30 * tilt, 91.5f - 2 * glad); p.headRoll = -tilt * 0.6f; p.hl = new V3(10, 22, 17); p.hr = new V3(10, -22, 17); m.kneeL = m.kneeR = 0.6f; m.flat = 1;
                float up = 1 - glad; p.fr = V3.Mix(new V3(14, -7, 47.5f + 2.2f * sin(t * 9)), new V3(-6, -22, 77 + 3 * sin(t * 8)), up); p.fl = V3.Mix(new V3(4, 17, 45), new V3(9, 7, 46), up); m.gripL = 0.8f; m.gripR = 0.1f; m.tipR = up; m.palmR = 1.2f * up; m.scarf = up;
                if (glad > 0.5f) { m.lidL = m.lidR = 0.8f; m.smile = 2; m.lookY = -0.7f; p.headPitch = -0.12f; m.blush = 1.3f; m.browL = m.browR = 0.5f; m.open = 0.42f; m.wide = 10; m.teeth = 3; } else { Laugh(ref m, now, 0.6f); if (hop > 7) { m.lidL = m.lidR = 1; m.eyeL = m.eyeR = 1.1f; m.low = 0; } } m.wind = 0.35f * up + 0.1f; break;
            }
            default:                    // the shuttlecock
            {
                t += Lead; Kick(t, out V3 at, out _, out int foot, out float q); float s = t % 9.2f - 5 * Up; bool high = s > 0.25f && s < 1.5f, landed = s >= 1.5f && s < 3.4f; float hit = landed || high ? 0 : max(1 - q / 0.22f, (q - 0.72f) / 0.28f); hit = smooth(clamp01(hit)); int next = q > 0.5f ? (s >= 3.4f ? 0 : 1 - foot) : foot; if (s >= 0 && s < 0.25f) { next = 1; hit = smooth(1 - s / 0.25f); }
                float y = next == 0 ? -1 : 1; p.hip += new V3(-1.5f, -2.5f * y * hit, -0.5f); p.chest += new V3(-3 * hit, -3 * y * hit, 0); p.head += new V3(-2 * hit, -3.5f * y * hit, 0); p.lift = 1 + 2.5f * hit; p.fl = new V3(2, 23, 40 + 5 * hit); p.fr = new V3(2, -23, 40 + 5 * hit); m.gripL = m.gripR = 0.1f;
                V3 kick = new V3(14, 3.5f * y, 20); if (y > 0) { p.hl = V3.Mix(p.hl, kick, hit); m.kneeL = hit; } else { p.hr = V3.Mix(p.hr, kick, hit); m.kneeR = hit; }
                p.headPitch = clamp((at.z - 70) * 0.006f, -0.12f, 0.34f); m.lookY = clamp((at.z - 62) / 40, -1, 1); m.lookX = -0.1f * at.y; m.lidL = m.lidR = 0.85f; m.smile = 1.9f; m.open = 0.3f + 0.2f * hit; m.teeth = 1; m.browL = m.browR = 0.7f; m.wind = 0.1f + 0.1f * hit;
                if (high) { p.fr = p.head + new V3(15, -12, -3); m.gripR = 0; m.palmR = 1.3f; p.headPitch = 0.34f; m.lookY = 1; m.open = 0.35f; }       // where did it go?
                if (landed) { float k = smooth((s - 1.5f) / 0.15f); p.squash = -0.06f * (1 - smooth((s - 1.5f) / 0.3f)); p.headPitch = 0.05f; m.lookX = 0; m.lookY = 1; m.cross = 0.8f * k; m.lidL = m.lidR = 1; m.wide = 3.4f; m.open = s < 2.5f ? 0.3f : 0.12f; m.smile = s < 2.5f ? 0 : 2; m.browL = m.browR = 1.5f; p.headRoll = 0.06f * sin(t * 4); if (s > 2.5f) { m.cross = 0; Laugh(ref m, now, 0.4f); } }
                break;
            }
        }
    }

    /// The spear: where its middle is, which way it points, and how much its tip burns.
    public static void Spear(float t, out V3 at, out V3 way, out float hot)
    {
        float u = t % 9.6f, a = u * 8.5f + 0.7f, k = smooth((u - 2.9f) / 0.35f), n = clamp01((u - 3.3f) / 2.7f) * 3, q = frac(n), stab = u < 3.3f || u > 6 ? 0 : smooth(q / 0.16f) * (1 - smooth((q - 0.45f) / 0.45f)), hero = smooth((u - 6) / 0.4f) * (1 - smooth((u - 9.3f) / 0.3f)); if (u > 9.3f) k *= 1 - smooth((u - 9.3f) / 0.3f);
        V3 twirl = new V3(0.15f, cos(a), sin(a)); at = V3.Mix(new V3(17, -4, 38), new V3(10, -4 - 15 * stab, 35), k); way = V3.Mix(twirl, new V3(0.25f, -0.95f, 0.14f), k).Unit; hot = max(stab, 0.55f * hero); at = V3.Mix(at, new V3(9, 8, 35), hero); way = V3.Mix(way, new V3(0.1f, 0.80f, 0.60f), hero); way = way.Length < 0.05f ? new V3(0, 0, 1) : way.Unit;
    }
    /// The silk: where the part `k` of it is, 0 in his hand and 1 at the loose end. First circles, then a lying eight, and then a spiral around him.
    public static V3 Silk(float t, float k)
    {
        float u = t % 9.8f, s = t - k * 1.05f, a = s * 6.4f, eight = smooth((u - 3.2f - k * 0.4f) / 0.5f), own = smooth((u - 6.1f - k * 0.3f) / 0.6f) * (1 - smooth((u - 9.3f + 0.2f * k) / 0.45f)), w = 8 + 13 * k;
        V3 round = new V3(11 + 3 * sin(a * 0.5f), -20 - 17 * k + w * cos(a), 47 + w * sin(a)), lying = new V3(15 + 3 * k, -15 - 14 * k + (10 + 14 * k) * sin(s * 4.2f), 48 + (5 + 8 * k) * sin(s * 8.4f)), spiral = new V3((21 + 2 * sin(u * 3)) * cos(k * 11 - t * 5), (24 + 2 * sin(u * 3)) * sin(k * 11 - t * 5), 8 + 42 * k);
        return V3.Mix(V3.Mix(round, lying, eight), spiral, own);
    }
    /// A pee break: how far he has turned his back on us, how big the pot is, how much runs, whether he looks over his shoulder, and the shiver at the end.
    public static void Pee(float t, out float away, out float pot, out float flow, out float peek, out float shiver)
    {
        float u = t % 11; away = smooth((u - 0.1f) / 0.6f) * (1 - smooth((u - 8.9f) / 0.6f)); pot = smooth((u - 0.6f) / 0.35f) * (1 - smooth((u - 8.5f) / 0.35f)); shiver = During(u, 7.5f, 8.2f, 0.15f);
        flow = max(smooth((u - 1.6f) / 0.25f) * (1 - smooth((u - 5.9f) / 0.8f)), 0.6f * max(During(u, 6.8f, 6.95f, 0.1f), During(u, 7.2f, 7.35f, 0.1f))); peek = During(u, 3.5f, 5.3f, 0.3f);
    }
    /// The ride: how high the pig jumps, how its ears beat, how it leans, and how glad it is about being patted.
    public static void Ride(float t, out float hop, out float flap, out float tilt, out float glad)
    {
        float u = t % 10.4f, wild = During(u, 3.6f, 6.8f, 0.5f); glad = During(u, 7.4f, 9.9f, 0.4f); hop = (3 + 5 * wild) * (1 - 0.8f * glad) * (1 + sin(t * (glad > 0.3f ? 3 : 7))) ; flap = sin(t * (glad > 0.3f ? 5 : 13)) * (1 - 0.4f * glad); tilt = (0.05f + 0.15f * wild) * (1 - glad) * sin(t * 3.4f);
    }

    // ---- his treat: three candied haws on a stick
    /// Where the stick is: it falls from the sky, he catches it, and then it stays in his right hand.
    public static void Haws(float t, Pose p, out V3 at, out V3 up)
    {
        float fall = clamp01(t / 0.95f), spin = (1 - fall) * 9; V3 hand = p.fr + new V3(2, 1, 1.5f); at = t < 0.95f ? new V3(hand.x, hand.y, hand.z) + new V3(0, 0, 130 * (1 - fall * fall)) : hand; up = t < 0.95f ? new V3(0, sin(spin), cos(spin)) : new V3(0.12f, 0.30f, 1).Unit;
    }
    static void Dine(ref Pose p, ref Mood m, float t, float now)
    {
        Toys.Eat(t, out float bite, out float left); float chew = sin(t * 17), full = During(t, 4.3f, 5.4f), up = 1 - smooth((t - 0.85f) / 0.2f);
        if (t < 1.35f) { p.fr = new V3(9, -13, 60 - 6 * smooth((t - 0.95f) / 0.2f)); p.headPitch = 0.3f * up; m.lookY = up; m.lidL = m.lidR = 0.95f; m.open = 0.55f; m.smile = 2; m.teeth = 1; m.browL = m.browR = 1.3f; m.gripR = t < 0.93f ? 0 : 0.95f; p.squash = -0.06f * During(t, 0.95f, 1.1f, 0.1f); return; }
        p.fr = p.chest + new V3(14, -6, 2.5f); p.fl = p.chest + new V3(9, 8, -11); m.gripR = 0.95f; m.gripL = 0.4f; p.headRoll = 0.05f * sin(t * 1.9f) + 0.1f * full; p.head += new V3(1.5f * bite, -1.2f * bite, -1.2f * bite + 0.5f * chew * (bite + full));
        m.open = 0.62f * bite * bite + 0.05f * full; m.teeth = 2; m.wide = 5.2f; m.smile = 1.2f + 1.2f * full; m.puff = 0.45f * clamp01((t - 2.3f) * 3) * (1 - full) * (0.7f + 0.3f * chew); m.blush = 1 + 0.6f * full; m.browL = m.browR = 0.6f; m.lidL = m.lidR = full > 0.5f || t > 2.4f && bite < 0.3f && left > 0.02f ? 0 : 0.85f; m.arch = 1; m.low = 0.15f;
        if (full > 0) { p.fr = V3.Mix(p.fr, new V3(9, -15, 58), full); p.fl = V3.Mix(p.fl, new V3(9, 15, 58), full); m.gripL = 0.9f; p.lift += 4 * full * abs(sin(t * 7)); if (full > 0.5f) Laugh(ref m, t, 0.45f); else m.open = 0.45f * full; }
    }
}
