using System;
using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.Linq;
using static M;

/// What the character plays with when it is left alone. The same as Toys.swift on the Mac.
enum Plaything { none, any, yarn, mouse, feather, laser, fish, bone, bamboo, ball, juice, bored, shuttlecock, spear, pig, pee, opera, soup, club }

struct Spot { public V3 p; public float turn; public bool back; public float hold; public V3 face; }      // hold: how much it sticks to the nose or the mouth, which this pose has at `face`

static class Toys
{
    public static readonly Plaything[] Real = { Plaything.yarn, Plaything.mouse, Plaything.feather, Plaything.laser, Plaything.fish, Plaything.bone, Plaything.bamboo, Plaything.ball, Plaything.juice, Plaything.bored };
    /// What suits each animal. Juice and being bored are for everybody, and a picture can be anything.
    public static readonly Dictionary<Animal, Plaything[]> For = new Dictionary<Animal, Plaything[]>
    {
        [Animal.cat] = new[] { Plaything.yarn, Plaything.mouse, Plaything.feather, Plaything.laser, Plaything.fish, Plaything.juice, Plaything.bored },
        [Animal.dog] = new[] { Plaything.ball, Plaything.bone, Plaything.juice, Plaything.bored },
        [Animal.fox] = new[] { Plaything.mouse, Plaything.feather, Plaything.ball, Plaything.juice, Plaything.bored },
        [Animal.bunny] = new[] { Plaything.ball, Plaything.yarn, Plaything.juice, Plaything.bored },
        [Animal.bear] = new[] { Plaything.fish, Plaything.ball, Plaything.juice, Plaything.bored },
        [Animal.picture] = Real,
        [Animal.person] = new[] { Plaything.shuttlecock, Plaything.spear, Plaything.club, Plaything.pig, Plaything.soup, Plaything.opera, Plaything.pee, Plaything.juice, Plaything.bored },
    };
    static readonly Plaything[] Panda = { Plaything.bamboo, Plaything.fish, Plaything.juice, Plaything.bored };
    /// What suits one character: a panda is a bear, but it would rather have bamboo.
    public static Plaything[] Of(Style s) => s.Panda ? Panda : For[s.animal];
    /// The chosen toy, or the first one that suits the pet.
    public static Plaything Read(string s, Plaything[] suits) => Enum.TryParse(s, out Plaything p) && (p == Plaything.none || p == Plaything.any || suits.Contains(p)) ? p : suits[0];
    public static Plaything Pick(this Plaything p, Plaything[] suits) => p == Plaything.any ? suits[Math.Min(suits.Length - 1, (int)random(0, suits.Length))] : p == Plaything.none ? suits[0] : p;

    /// One tap of the ball: from which side, how far along, and whether it flies up this time.
    static void Bat(float t, out float side, out float q, out bool high) { float c = t / 0.75f; int n = (int)c; side = n % 2 == 0 ? 1 : -1; q = frac(c); high = n % 5 == 4; }

    /// Three sips through the straw, a sigh of delight, and the glass is full again. `down`: the glass is lowered, and the straw out of the mouth.
    public static void Drink(float t, out float sip, out float level, out float down)
    {
        float u = t % 8; sip = 0; level = 1; for (int n = 0; n < 3; n++) { float q = clamp01((u - 0.5f - 1.3f * n) / 1.05f); sip += sin(q * PI); level -= 0.29f * smooth(q); }
        level += 0.87f * smooth((u - 5.9f) / 1.1f); down = smooth((u - 4.5f) / 0.5f) * (1 - smooth((u - 7.2f) / 0.6f));
    }
    /// Three big bites of bamboo, a moment to chew with delight, and there is a new stalk. `left`: how much of it there is, `down`: it is out of the mouth.
    public static void Munch(float t, out float bite, out float left, out float down)
    {
        float u = t % 7.4f; bite = 0; left = 1; for (int n = 0; n < 3; n++) { float q = clamp01((u - 0.5f - 1.35f * n) / 1.1f); bite += sin(q * PI); left -= 0.27f * smooth(q); }
        left += 0.81f * smooth((u - 5.5f) / 0.9f); down = smooth((u - 4.7f) / 0.5f) * (1 - smooth((u - 6.6f) / 0.6f));
    }
    /// How far the sigh of a bored one has come, 0 to 1.
    static float Sigh(float t) => clamp01((t % 9 - 5.6f) / 2.2f);

    // ---- treats. One is given from the menu, whenever somebody likes to.
    /// What each animal likes best. Everybody without a favourite gets a fish.
    public static Plaything Treat(Style s) => s.animal == Animal.dog ? Plaything.bone : s.animal == Animal.bear ? Plaything.bamboo : Plaything.fish;
    /// It falls from above, bounces twice, is picked up, and is gone after three bites. Then there is a moment of delight.
    public const float Meal = 5.6f; public static readonly float[] Bites = { 1.95f, 2.8f, 3.65f };
    const float Snap = 0.3f;        // from opening the mouth until it closes, and a piece is gone
    public static void Eat(float t, out float bite, out float left) { bite = 0; left = 1; foreach (float b in Bites) { bite += sin(clamp01((t - b) / 0.72f) * PI); left -= smooth((t - b - Snap + 0.05f) / 0.1f) / 3; } left = max(0, left); }
    /// The mouth closed between these two moments, which is what can be heard.
    public static bool Crunch(float before, float now) => Bites.Any(b => before < b + Snap && now >= b + Snap);
    /// How high it is above the floor before it is picked up.
    static float Drop(float t) { float Hop(float from, float secs, float high) { float q = clamp01((t - from) / secs); return 4 * high * q * (1 - q); } return t < 0.5f ? 150 * (1 - 4 * t * t) : Hop(0.5f, 0.38f, 22) + Hop(0.88f, 0.2f, 6); }
    /// 0 = on the floor, 1 = at the mouth.
    static float Raised(float t) => smooth((t - 1.25f) / 0.45f);

    /// Looks up, follows it down, picks it up with both paws, and sits there eating.
    public static void Dine(ref Pose p, float t)
    {
        Eat(t, out float bite, out float left); float z = Drop(t), sway = sin(t * 1.9f), chew = sin(t * 17), full = Between(t, 4.3f, 5.5f);
        p.hip = new V3(-8, 0, 17); p.hipR = 18.5f; p.chestR = 14.5f; p.tailBase = new V3(-13, 0, -10); p.tailUp = -0.1f; p.tailCurl = 0.1f; p.tailWave = 0;
        if (t < 1.02f)
        {
            p.chest = new V3(2, 0, 38); p.head = new V3(8, 0, 62); p.headPitch = clamp((z - 45) * 0.007f, -0.3f, 0.55f); p.earBack = -0.12f; p.gaze = 0;
            p.fl = new V3(13, 6, 5); p.fr = new V3(13, -6, 5); p.hl = new V3(4, 11, 5); p.hr = new V3(4, -11, 5); p.tailSide = 0.6f + sin(t * 13) * 0.35f; p.tailSideCurl = 0.15f; return;
        }
        p.hl = new V3(12, 14, 5); p.hr = new V3(12, -14, 5); p.tailSide = 0.85f + sway * 0.15f; p.tailSideCurl = 0.25f;
        if (t < 1.36f) { p.chest = new V3(9, 0, 29); p.head = new V3(20, 0, 46); p.headPitch = -0.28f; p.fl = new V3(38, 7, 9); p.fr = new V3(38, -7, 9); return; }
        float nod = 0.6f * chew * (bite + full), grip = left > 0.02f ? 49 - 13 * left : 33;
        p.chest = new V3(1, sway * 0.5f, 37); p.head = new V3(6, sway * 1.4f, 61 - 1.8f * bite + nod); p.headPitch = -0.06f - 0.12f * bite + 0.2f * full; p.headRoll = sway * (0.05f + 0.1f * full);
        p.fl = new V3(24, 6, grip); p.fr = new V3(24, -6, grip - 5 * left); p.mouth = 0.45f * bite * bite + full * (0.12f + 0.1f * chew);
    }
    /// Where the laser dot stops on the floor. It waits for the jump at the last one.
    static readonly V3[] Stops = { new V3(46, 17, 1), new V3(50, -15, 1), new V3(40, 12, 1), new V3(52, -18, 1), new V3(44, 0, 1) };

    /// Where the toy is after `t` seconds of play, in cat space. The cat's pose follows the same clock.
    public static Spot At(this Plaything toy, float t)
    {
        var s = new Spot();
        switch (toy)
        {
            case Plaything.mouse:
            {
                float u = t % 5.6f, g = 2 * PI * smooth(u / 2.8f);
                s.p = new V3(48 + 7 * sin(2 * g), 22 * sin(g), 5); s.back = u < 2.8f && cos(g) < 0;
                if (u > 3.1f && u < 4.6f) { s.p.y = sin(t * 42) * 0.7f; s.turn = sin(t * 31) * 0.05f; }
                break;
            }
            case Plaything.feather:
                s.p = new V3(37 + 3 * sin(t * 2.3f), 15 * sin(t * 1.9f), 47 + 9 * sin(t * 3.1f)); s.turn = 0.45f * sin(t * 1.9f + 1.2f) + 0.12f * sin(t * 9); break;
            case Plaything.laser:           // darts about, lets itself be caught, and then sits on the nose, where nobody looks for it
            {
                float u = t % 7; int n = Math.Min(4, (int)(u / 0.62f)); V3 paws = Stops[4] + new V3(0, 0, 9); s.face = new V3(30, 0, 62);
                if (u < 3.3f) s.p = V3.Mix(Stops[(n + 4) % 5], Stops[n], smooth((u - 0.62f * n) / 0.19f)) + new V3(0, sin(t * 31) * 0.4f, 0);
                else if (u < 4.2f) s.p = V3.Mix(Stops[4], paws, smooth((u - 3.3f) / 0.15f));
                else { float k = smooth((u - 4.2f) / 0.3f), back = smooth((u - 6.3f) / 0.3f); s.hold = k * (1 - back); s.p = V3.Mix(V3.Mix(paws, s.face, k), Stops[4], back); }
                break;
            }
            case Plaything.fish:
            {
                float u = t % 6.4f; V3 floor = new V3(42, 0, 6), held = new V3(-1, 0, 53);
                if (u < 2.1f) { float q = frac(u / 0.7f), hop = 4 * q * (1 - q); s.p = floor + new V3(0, 0, 13 * hop); s.turn = sin(q * 2 * PI) * 0.5f; }
                else if (u < 5.4f) { float k = smooth((u - 2.1f) / 0.4f); s.p = V3.Mix(floor, held, k) + new V3(0, sin(t * 15) * 0.8f * k, sin(t * 15) * 1.2f * k + 10 * sin(k * PI)); s.turn = k * (0.25f + sin(t * 15) * 0.09f); }
                else { float k = smooth((u - 5.4f) / 0.5f); s.p = V3.Mix(held, floor, k) + new V3(0, 0, 10 * sin(k * PI)); s.turn = (1 - k) * 0.25f; }
                break;
            }
            case Plaything.bone:            // gnawed between the paws, shaken, tossed up and caught again
            {
                float u = t % 6.6f; V3 low = new V3(37, 0, 15), held = new V3(39, 0, 41), floor = new V3(40, 0, 8);
                if (u < 3.4f) { s.p = low + new V3(0, sin(t * 9) * 0.6f, sin(t * 18) * 0.5f); s.turn = 1.05f + sin(t * 9) * 0.07f; }
                else if (u < 5) { float k = s.hold = smooth((u - 3.4f) / 0.4f), wild = Between(u, 3.8f, 4.8f); s.p = V3.Mix(low, held, k) + new V3(0, sin(t * 25) * 5.5f * wild, 0); s.turn = 1.05f * (1 - k) + sin(t * 25 + 0.6f) * 0.24f * wild; }
                else if (u < 6) { float q = u - 5; s.hold = 1 - q; s.p = V3.Mix(held, floor, q) + new V3(0, 0, 230 * q * (1 - q)); s.turn = 2 * PI * q; }
                else { float k = smooth((u - 6) / 0.5f); s.p = V3.Mix(floor, low, k); s.turn = 1.05f * k; }
                s.face = held; break;
            }
            case Plaything.bamboo:          // eaten from the top, held in both paws
                Munch(t, out float bite, out _, out float away); s.hold = 1; s.face = new V3(24, 0, 52); s.p = s.face + new V3(0, 0, -13 * away + sin(t * 17) * 0.5f * bite); s.turn = 0.4f - 0.16f * away + sin(t * 17) * 0.02f * bite; break;
            case Plaything.ball:            // four times up from the nose, down to the floor, and back up with a paw
            {
                float u = t % 6.6f; V3 nose = new V3(30, 0, 80), floor = new V3(44, 0, 10); s.face = nose; s.turn = t * 2.2f; s.hold = u < 3.2f ? 1 : u < 5.7f ? 1 - clamp01((u - 3.2f) / 0.7f) : clamp01((u - 5.7f) / 0.9f);
                if (u < 3.2f) { float q = frac(u / 0.8f); s.p = nose + new V3(0, sin(u * PI / 1.6f) * 2.5f, 144 * q * (1 - q)); }
                else if (u < 5.7f)
                {
                    float v = u - 3.2f, z = v < 0.7f ? 70 + 57.5f * v - 225 * v * v : v < 1.38f ? 225 * (v - 0.7f) * (1.38f - v) : v < 1.78f ? 225 * (v - 1.38f) * (1.78f - v) : 0;
                    s.p = V3.Mix(nose, floor, min(1, v / 1.78f)); s.p.z = 10 + max(0, z);
                }
                else { float v = u - 5.7f; s.p = V3.Mix(floor, nose, v / 0.9f); s.p.z = 10 + 280.3f * v - 225 * v * v; }
                break;
            }
            case Plaything.juice: { Drink(t, out _, out _, out float down); s.p = new V3(25, 0, 26 - 5 * down); break; }
            case Plaything.bored: s.p = new V3(38, 0, 44); break;       // there is nothing here but a sigh
            default:
            {
                Bat(t, out float a, out float q, out bool high); float e = 1 - (1 - q) * (1 - q);
                s.p = new V3(42, a * 12 * (1 - 2 * e), 8.5f + (high ? 34 : 4) * 4 * q * (1 - q)); s.turn = -s.p.y / 8.5f; break;
            }
        }
        return s;
    }

    /// The pose that goes with the toy.
    public static void Pose(this Plaything toy, ref Pose p, float t)
    {
        float y = toy.At(t).p.y, z = toy.At(t).p.z;
        p.tailBase = new V3(-13, 0, -4); p.tailUp = 0.35f; p.tailCurl = 0.1f; p.tailSide = sin(t * 5) * 0.6f; p.tailSideCurl = sin(t * 5 - 0.9f) * 0.12f;
        switch (toy)
        {
            case Plaything.mouse:
            {
                float u = t % 5.6f; p.tailBase = new V3(-11, 0, 5); p.tailUp = 1;
                if (u < 2.8f)           // low in front, back end wiggling
                {
                    float w = u > 1.7f ? 1 : 0.3f;
                    p.hip = new V3(-15, sin(t * 17) * 2.6f * w, 33); p.chest = new V3(9, 0, 20); p.head = new V3(20, y * 0.22f, 35); p.headPitch = -0.12f; p.headYaw = y * 0.034f;
                    p.fl = new V3(25, 6, 5); p.fr = new V3(25, -6, 5); p.tailSide = sin(t * 9) * 0.5f;
                }
                else if (u < 3.1f)      // jump
                {
                    p.lift = 15 * sin((u - 2.8f) / 0.3f * PI); p.squash = 0.07f;
                    p.hip = new V3(-10, 0, 35); p.chest = new V3(15, 0, 33); p.head = new V3(28, 0, 49); p.headPitch = -0.25f; p.fl = new V3(36, 6, 20); p.fr = new V3(36, -6, 20);
                }
                else if (u < 4.6f)      // got it
                {
                    float b = sin(t * 12) * 1.3f;
                    p.hip = new V3(-13, 0, 36); p.chest = new V3(15, 0, 21); p.head = new V3(25, 0, 38 + b); p.headPitch = -0.3f + b * 0.04f; p.headRoll = sin(t * 6) * 0.12f;
                    p.fl = new V3(42, 6, 7); p.fr = new V3(42, -6, 7); p.squash = u < 3.25f ? -0.1f : 0; p.tailSide = sin(t * 11) * 0.5f;
                }
                else { p.hip = new V3(-14, 0, 28); p.chest = new V3(6, 0, 29); p.head = new V3(17, 0, 51); p.headRoll = 0.2f; p.headPitch = -0.1f; p.fl = new V3(24, 7, 5); p.fr = new V3(20, -7, 5); }
                break;
            }
            case Plaything.feather:
            {
                float c = t / 0.7f, q = frac(c); bool jump = (int)c % 4 == 3, left = y > 0;
                p.hip = new V3(-9, 0, 18); p.chest = new V3(3, 0, 38); p.head = new V3(9, y * 0.18f, 63); p.hipR = 18; p.chestR = 14;
                p.fl = new V3(13, 6, 5); p.fr = new V3(13, -6, 5); p.hl = new V3(3, 11, 5); p.hr = new V3(3, -11, 5); p.headYaw = y * 0.03f; p.headPitch = 0.1f + (z - 47) * 0.02f; p.headRoll = y * 0.01f;
                if (jump && q < 0.6f) { float k = sin(q / 0.6f * PI); p.lift = 9 * k; p.hip.z += 8 * k; p.squash = 0.06f * k; p.fl = new V3(31, y + 5, z - 8); p.fr = new V3(31, y - 5, z - 8); }
                else { var to = q < 0.45f ? new V3(30, y, z - 6 + 6 * cos(q / 0.45f * PI)) : new V3(23, left ? 8 : -8, 27); if (left) p.fl = to; else p.fr = to; }
                break;
            }
            case Plaything.laser:
            {
                float u = t % 7, q = frac(u / 0.62f), look = Between(u, 4.6f, 5.3f) - Between(u, 5.5f, 6.2f);
                if (u < 3.1f || u > 6.5f)       // low in front, always one swipe too late
                {
                    float w = u > 2.3f && u < 3.1f ? 1 : 0.3f;
                    p.tailBase = new V3(-11, 0, 5); p.tailUp = 1; p.tailSide = sin(t * 9) * 0.5f; p.gaze = clamp(y / 14, -1, 1);
                    p.hip = new V3(-15, sin(t * 17) * 2.6f * w, 31); p.chest = new V3(8, 0, 21); p.head = new V3(19, y * 0.22f, 37); p.headPitch = -0.16f; p.headYaw = y * 0.034f; p.fl = new V3(24, 6, 5); p.fr = new V3(24, -6, 5);
                    if (u < 2.4f && q > 0.5f) { var hit = new V3(37, y * 0.7f, q < 0.72f ? 19 : 7); if (y > 0) p.fl = hit; else p.fr = hit; }
                }
                else if (u < 3.4f)      // jump
                {
                    p.lift = 14 * sin((u - 3.1f) / 0.3f * PI); p.squash = 0.07f;
                    p.hip = new V3(-10, 0, 35); p.chest = new V3(15, 0, 33); p.head = new V3(28, 0, 49); p.headPitch = -0.25f; p.fl = new V3(36, 5, 20); p.fr = new V3(36, -5, 20);
                }
                else if (u < 4.3f)      // got it
                {
                    p.hip = new V3(-13, 0, 35); p.chest = new V3(15, 0, 21); p.head = new V3(25, 0, 39); p.headPitch = -0.32f; p.fl = new V3(41, 5, 7); p.fr = new V3(41, -5, 7); p.squash = u < 3.55f ? -0.1f : 0; p.tailUp = 0.9f; p.tailSide = sin(t * 11) * 0.5f;
                }
                else                    // where did it go?
                {
                    p.hip = new V3(-9, 0, 18); p.chest = new V3(3, 0, 38); p.head = new V3(9, look * 3, 62); p.hipR = 18; p.chestR = 14; p.gaze = look; p.headYaw = look * 0.38f; p.headRoll = look * 0.16f; p.headPitch = 0.06f;
                    p.fl = new V3(13, 6, 5); p.fr = new V3(13, -6, 5); p.hl = new V3(3, 11, 5); p.hr = new V3(3, -11, 5);
                }
                break;
            }
            case Plaything.fish:
            {
                float u = t % 6.4f;
                if (u < 2.1f)
                {
                    float q = frac(u / 0.7f); bool left = (int)(u / 0.7f) % 2 == 0;
                    Crouch(ref p); p.head.z += (z - 6) * 0.35f; p.headPitch = -0.3f + (z - 6) * 0.025f;
                    var paw = q < 0.25f ? new V3(38, left ? 3 : -3, 9) : new V3(28, left ? 7 : -7, 5 + 14 * smooth((q - 0.6f) / 0.3f)); if (left) p.fl = paw; else p.fr = paw;
                }
                else if (u < 5.4f)      // on its back, hugging and kicking
                {
                    float k = sin(t * 15) * 6;
                    p.rollX = PI * 0.92f; p.lift = 2; p.hip = new V3(-16, 0, 33); p.chest = new V3(12, 0, 34); p.head = new V3(31, 0, 33); p.headPitch = -0.6f; p.headYaw = 0.3f;
                    p.fl = new V3(13, 9, -4); p.fr = new V3(13, -9, -4); p.hl = new V3(-15 + k, 7, -2); p.hr = new V3(-15 - k, -7, -2); p.tailUp = 0; p.tailCurl = 0.03f; p.tailBase = new V3(-13, 0, 0);
                }
                else Crouch(ref p);
                break;
            }
            case Plaything.bone:
            {
                float u = t % 6.6f, wild = Between(u, 3.8f, 4.8f);
                if (u < 3.4f || u > 6.1f)       // lying down with it
                {
                    p.hip = new V3(-12, 0, 17); p.chest = new V3(6, 0, 20); p.head = new V3(19, sin(t * 1.9f) * 1.5f, 38 + sin(t * 18) * 0.9f); p.hipR = 17; p.chestR = 14; p.headPitch = -0.16f + sin(t * 9) * 0.05f; p.headRoll = sin(t * 1.9f) * 0.22f;
                    p.fl = new V3(33, 7, 8); p.fr = new V3(33, -7, 8); p.hl = new V3(-4, 12, 5); p.hr = new V3(-4, -12, 5); p.mouth = u < 3.4f ? 0.22f + 0.2f * sin(t * 18) : 0; p.tailSide = sin(t * 7) * 0.6f;
                }
                else
                {
                    p.hip = new V3(-13, 0, 31); p.chest = new V3(11, 0, 32); p.head = new V3(21, y * 0.4f, 51); p.headYaw = sin(t * 25) * 0.3f * wild; p.headRoll = sin(t * 25 + 0.6f) * 0.1f * wild; p.headPitch = u < 5 ? 0 : (z - 45) * 0.012f;
                    p.fl = new V3(17, 7, 5); p.fr = new V3(17, -7, 5); p.hl = new V3(-16, 8, 5); p.hr = new V3(-16, -8, 5); p.earBack = 0.4f * wild; p.tailUp = 0.9f; p.tailSide = sin(t * 12) * 0.5f; if (u > 4.85f && u < 5.1f) { p.head.z += 5; p.headPitch = 0.45f; }
                }
                break;
            }
            case Plaything.bamboo:
            {
                Munch(t, out float bite, out _, out float down); float sway = sin(t * 1.9f), chew = sin(t * 17), u = t % 7.4f, full = Between(u, 4.7f, 6.2f);
                p.hip = new V3(-8, 0, 17); p.chest = new V3(1, sway * 0.5f, 37); p.head = new V3(6, sway * 1.2f, 61 + 1.5f * down - 1.4f * bite + 0.5f * chew * (bite + full)); p.hipR = 18.5f; p.chestR = 14.5f; p.headPitch = -0.06f - 0.1f * bite + 0.24f * down; p.headRoll = sway * (0.05f + 0.07f * down);
                p.fl = new V3(24, 6, z - 14 + chew * 0.4f * bite); p.fr = new V3(24, -6, z - 20 + chew * 0.4f * bite); p.hl = new V3(12, 14, 5); p.hr = new V3(12, -14, 5); p.mouth = 0.3f * bite * (0.6f + 0.4f * chew) + full * (0.14f + 0.12f * chew);
                p.tailBase = new V3(-13, 0, -10); p.tailUp = -0.1f; p.tailSide = 0.85f + sway * 0.12f; p.tailSideCurl = 0.25f; break;
            }
            case Plaything.ball:
            {
                float u = t % 6.6f, q = frac(u / 0.8f); bool up = u < 3.35f || u > 6;
                if (up)         // sits and looks up, and pushes when it lands
                {
                    float push = u < 3.3f ? max(0, 1 - q / 0.16f) - 0.6f * clamp01((q - 0.8f) / 0.2f) : 0;
                    p.hip = new V3(-9, 0, 18); p.chest = new V3(3, 0, 38 + push * 2); p.head = new V3(9, y * 0.5f, 62 + push * 5); p.hipR = 18; p.chestR = 14; p.headPitch = 0.4f + (z - 80) * 0.005f; p.headRoll = -y * 0.03f; p.squash = push * 0.05f;
                    p.fl = new V3(13, 6, 5); p.fr = new V3(13, -6, 5); p.hl = new V3(3, 11, 5); p.hr = new V3(3, -11, 5); p.tailSide = sin(t * 7.85f) * 0.6f;
                }
                else
                {
                    Crouch(ref p); p.headPitch = -0.25f + (z - 10) * 0.012f; p.head.z += (z - 10) * 0.12f; float wiggle = Between(u, 4.9f, 5.6f);
                    p.hip += new V3(0, sin(t * 19) * 2.6f, 9) * wiggle; p.head.z -= 8 * wiggle; p.chest.z -= 6 * wiggle; p.tailUp = 0.35f + 0.6f * wiggle;
                    if (u > 5.6f) p.fr = new V3(41, -2, 6 + min(26, (u - 5.6f) * 90));
                }
                break;
            }
            case Plaything.juice:
            {
                Drink(t, out float sip, out _, out float down); float sway = sin(t * 2.2f);
                p.shades = 1; p.hip = new V3(-8, 0, 17); p.chest = new V3(1, sway * 0.6f, 38); p.head = new V3(6, sway * 1.4f, 62 + 2 * down - 0.8f * sip); p.hipR = 18.5f; p.chestR = 14.5f + 0.5f * sip; p.headPitch = 0.02f + 0.3f * down; p.headRoll = sway * (0.05f + 0.09f * down);
                p.fl = new V3(22, 9.5f, z - 2 + sway * 0.5f); p.fr = new V3(22, -9.5f, z - 2 - sway * 0.5f); p.hl = new V3(11, 13, 5); p.hr = new V3(11, -13, 5); p.straw = 1; p.mouth = 0.5f * Between(t % 8, 5, 6.3f) + (0.16f + 0.1f * sip) * (1 - down); p.slurp = (0.1f + 0.3f * sip) * (1 - down);
                p.tailBase = new V3(-13, 0, -10); p.tailUp = -0.1f; p.tailSide = 0.85f + sway * 0.12f; p.tailSideCurl = 0.25f; break;
            }
            case Plaything.bored:
            {
                float u = t % 9, look = Between(u, 0.6f, 2.6f) - Between(u, 3.1f, 5.3f), q = Sigh(t), breath = Between(u, 5.5f, 6.1f), slump = Between(u, 6.2f, 8.2f), tap = Between(u, 3.3f, 4.9f);
                p.ribbon = 1; p.gaze = look; p.lid = 0.5f + 0.08f * abs(look) - 0.12f * breath + 0.22f * slump;
                p.hip = new V3(-8, 0, 17); p.chest = new V3(4, 0, 37 + 2.5f * breath - 3 * slump); p.head = new V3(9 + 2 * slump, look * 2, 61 + 3 * breath - 6 * slump); p.hipR = 18.5f; p.chestR = 14.5f + 1.6f * breath - 0.6f * slump;
                p.headYaw = look * 0.2f; p.headRoll = -look * 0.1f + 0.16f * slump; p.headPitch = 0.1f + 0.14f * breath - 0.28f * slump; p.earBack = 0.25f + 0.2f * slump;
                p.fl = new V3(12, 5, 5); p.fr = new V3(13, -6, 5 + 5 * tap * abs(sin(t * 9))); p.hl = new V3(5, 11, 5); p.hr = new V3(5, -11, 5);
                p.tailBase = new V3(-13, 0, -10); p.tailUp = -0.1f; p.tailSide = 0.85f + sin(t * 1.4f) * 0.25f; p.tailSideCurl = 0.25f; break;
            }
            default:
            {
                Bat(t, out float a, out float q, out bool high);
                Crouch(ref p); p.head.y = y * 0.3f; p.headYaw = y * 0.035f; p.headRoll = -y * 0.008f;
                if (high) { p.head.z += (z - 8) * 0.3f; p.headPitch += (z - 8) * 0.022f; }
                V3 hit = new V3(36, a * (12 - 10 * min(1, q / 0.25f)), 11), wait = new V3(30, -a * 13, 7 + 11 * smooth((q - 0.45f) / 0.3f));
                if (q < 0.35f) { if (a > 0) p.fl = hit; else p.fr = hit; }
                if (q > 0.45f) { if (a > 0) p.fr = wait; else p.fl = wait; }
                break;
            }
        }
    }
    static void Crouch(ref Pose p)
    {
        p.hip = new V3(-11, 0, 18); p.chest = new V3(6, 0, 30); p.head = new V3(17, 0, 50); p.hipR = 18; p.chestR = 14; p.headPitch = -0.22f;
        p.fl = new V3(19, 7, 5); p.fr = new V3(19, -7, 5); p.hl = new V3(-1, 11, 5); p.hr = new V3(-1, -11, 5);
    }
    /// 1 between two moments, 0 outside, with soft ends.
    static float Between(float x, float from, float to) => smooth((x - from) / 0.2f + 0.5f) * (1 - smooth((x - to) / 0.2f + 0.5f));
    public static bool Happy(this Plaything toy, float t)
    {
        switch (toy)
        {
            case Plaything.mouse: return t % 5.6f > 3.2f && t % 5.6f < 4.6f;
            case Plaything.laser: return t % 7 > 3.5f && t % 7 < 4.2f;
            case Plaything.fish: return t % 6.4f > 2.6f && t % 6.4f < 5.3f;
            case Plaything.bone: return t % 6.6f > 0.6f && t % 6.6f < 3.2f;
            case Plaything.bamboo: return t % 7.4f > 4.8f && t % 7.4f < 6.2f;
            case Plaything.juice: return t % 8 > 5 && t % 8 < 6.3f;
            default: return false;
        }
    }

    // ---- drawings. Canvas units, y up.
    /// The treat: on its way down, on the floor, and then at the mouth, where it gets shorter with every bite.
    static void Serve(Graphics g, Animator a, RigFrame f, Plaything what)
    {
        float t = a.toyTime, h = a.heading, k = a.toyShow, up = Raised(t), high = Drop(t), side = cos(h) <= 0 ? -1 : 1; Eat(t, out float bite, out float left); if (k < 0.02f) return;
        float x = 120 + 40 * cos(h), ground = 58 + 40 * sin(h) * 0.42f; PointF to = P(f.mouth.x, f.mouth.y), p = P(x + (to.X - x) * up, ground + (high + 6) * 0.9075f * (1 - up) + (to.Y - ground) * up);
        if (left > 0.02f)
        {
            float far = max(0.35f, 1 - high / 160), w = 27 * far; using (var b = new SolidBrush(Color.FromArgb((int)(38 * k * far * (1 - up)), 0, 0, 0))) g.FillEllipse(b, x - w / 2 + 2, ground - 4, w, 6.5f * far);
            // Lying on the floor it is on its side. At the mouth it stands up, and its upper end is where the teeth are.
            float turn = (PI / 2 * (1 - up) - 0.12f * up + (t < 0.5f ? (0.5f - t) * 9 : 0) + sin(t * 17) * 0.03f * bite) * side, gone = 30 * (1 - left);
            var st = g.Save(); g.TranslateTransform(p.X, p.Y); g.ScaleTransform(k * 1.12f, k * 1.12f); g.RotateTransform(turn * 57.29578f); g.TranslateTransform(0, up * (gone - 11));
            if (gone > 0) using (var r = new Region(new RectangleF(-30, -40, 60, 40 + 14 - gone))) { foreach (float at in new[] { -7.2f, -2.4f, 2.4f, 7.2f }) using (var tooth = Oval(at, 14.4f - gone, 2.7f, 2.7f)) r.Exclude(tooth); g.SetClip(r, CombineMode.Intersect); }
            Upright(what, g, t); g.Restore(st);
        }
        if (bite < 0.05f) return;
        var crumbs = what == Plaything.bone ? new[] { "F8E9CB", "D3B183" } : what == Plaything.bamboo ? new[] { "8CC152", "4F9A3A" } : new[] { "BFE3F4", "F08A4B" };
        for (int i = 0; i < 6; i++) { float q = frac(t * 1.7f + i * 0.21f), r = 1.3f; using (var b = new SolidBrush(Color.FromArgb((int)(255 * k * min(1, bite) * (1 - q * q)), Style.Rgb(crumbs[i % 2])))) g.FillEllipse(b, to.X + (i - 2.5f) * (2 + 5 * q) - r, to.Y - 1 - 20 * q * q - r, 2 * r, 2 * r); }
    }
    /// A treat around (0, 0) that stands on its end, 30 units high.
    static void Upright(Plaything what, Graphics g, float t) { var st = g.Save(); g.RotateTransform(what == Plaything.bamboo ? 36 : 90); what.Paint(g, what == Plaything.fish ? t * 0.4f : 0, null, true); g.Restore(st); }

    public static void Draw(Graphics g, Animator a, RigFrame f, Style who)
    {
        if (f.person) { if (a.toy == Plaything.bored && !a.fed) Puff(g, f, Sigh(a.toyTime), a.toyShow); return; }        // what people hold is part of their picture
        if (a.fed) { Serve(g, a, f, Treat(who)); return; }
        var s = a.toy.At(a.toyTime); float h = a.heading, k = a.toyShow;
        PointF On(V3 v) => new PointF(120 + v.x * cos(h) - v.y * sin(h), 58 + (v.x * sin(h) + v.y * cos(h)) * 0.42f + v.z * 0.9075f);
        PointF p = On(s.p), low = On(new V3(s.p.x, s.p.y, 0)), face = On(s.face), to = a.toy == Plaything.ball ? P(f.nose.x, f.nose.y + 11) : a.toy == Plaything.laser ? P(f.nose.x, f.nose.y) : P(f.mouth.x, f.mouth.y);
        p.X += s.hold * (to.X - face.X); p.Y += s.hold * (to.Y - face.Y); low.X += s.hold * (to.X - face.X);        // the nose and the mouth are somewhere else on every animal
        float turn = s.turn * (cos(h) <= 0 ? -1 : 1); if (a.toy == Plaything.juice) { p = P(f.cup.x, f.cup.y); turn = f.lean; }
        float far = max(0.4f, 1 - s.p.z / 90), w = a.toy == Plaything.fish || a.toy == Plaything.bone ? 26 : 19;
        if (a.toy != Plaything.juice && a.toy != Plaything.bored && a.toy != Plaything.laser && a.toy != Plaything.bamboo) using (var b = new SolidBrush(Color.FromArgb((int)(clamp01(0.15f * k * far) * 255), 0, 0, 0))) g.FillEllipse(b, low.X - w / 2 * far + 2, low.Y - 4, w * far, 6.5f * far);
        if (a.toy == Plaything.feather)     // the string goes up and fades
        {
            var top = new PointF(120 + (p.X - 120) * 0.45f, Rig.CanvasH - 4); PointF Q(float q) => new PointF(p.X + (top.X - p.X) * q * q, p.Y + (top.Y - p.Y) * q);
            for (int i = 0; i < 14; i++) using (var n = Round(Color.FromArgb((int)(clamp01((1 - i / 14f) * 0.9f * k) * 255), Style.Rgb("8A6A5A")), 1.3f)) g.DrawLine(n, Q(i / 14f), Q((i + 1) / 14f));
        }
        if (a.toy == Plaything.bored) Puff(g, f, Sigh(a.toyTime), k);
        if (k < 0.02f || a.toy == Plaything.bored) return;
        var st = g.Save(); g.TranslateTransform(p.X, p.Y); g.ScaleTransform(k * (s.back ? -1 : 1), k); g.RotateTransform(turn * 57.29578f); a.toy.Paint(g, a.toyTime, f); g.Restore(st);
    }
    /// A little cloud that drifts away from the mouth.
    static void Puff(Graphics g, RigFrame f, float q, float k)
    {
        k *= smooth(q * 5) * (1 - smooth((q - 0.45f) * 2)); if (k < 0.02f) return;
        float dx = f.mouth.x - f.head.x, x = f.mouth.x + Math.Sign(dx) * (4 + 15 * q), y = f.mouth.y - 3 - 4 * q, big = 0.6f + 0.7f * q;
        var l = new[] { (0f, 0f, 4.4f), (4.6f, 1.4f, 3.4f), (3.2f, -2.4f, 2.8f), (-4.2f, -0.8f, 2.8f) };
        foreach (var (edge, c) in new[] { (0.9f, Color.FromArgb((int)(255 * k), Style.Rgb("B9C6D1"))), (0f, Color.FromArgb((int)(255 * k), Style.Rgb("FAFAF7"))) })
            using (var b = new SolidBrush(c)) using (var all = new GraphicsPath(FillMode.Winding)) { foreach (var (cx, cy, r) in l) all.AddEllipse(x + (cx - r) * big - edge, y + (cy - r) * big - edge, 2 * r * big + 2 * edge, 2 * r * big + 2 * edge); g.FillPath(b, all); }
    }
    static Pen Round(Color c, float w) => new Pen(c, w) { StartCap = LineCap.Round, EndCap = LineCap.Round, LineJoin = LineJoin.Round };
    static PointF P(float x, float y) => new PointF(x, y);
    static GraphicsPath Oval(float x, float y, float rx, float ry) { var p = new GraphicsPath(); p.AddEllipse(x - rx, y - ry, 2 * rx, 2 * ry); return p; }
    static void Bow(GraphicsPath p, PointF a, PointF b, PointF c) => p.AddBezier(a, P(a.X + (b.X - a.X) * 2 / 3, a.Y + (b.Y - a.Y) * 2 / 3), P(c.X + (b.X - c.X) * 2 / 3, c.Y + (b.Y - c.Y) * 2 / 3), c);
    static GraphicsPath Arc(PointF a, PointF b, PointF c) { var p = new GraphicsPath(); Bow(p, a, b, c); return p; }
    static GraphicsPath Curve(PointF a, PointF b, PointF c, PointF d) { var p = new GraphicsPath(); p.AddBezier(a, b, c, d); return p; }

    /// One toy around (0, 0), about 26 units wide. `f` is the animal that plays with it. `real`: something to eat, so the fish isn't a plush one.
    public static void Paint(this Plaything toy, Graphics g, float t, RigFrame f = null, bool real = false)
    {
        var all = new List<GraphicsPath>(); GraphicsPath Keep(GraphicsPath p) { all.Add(p); return p; }
        void Edge(params GraphicsPath[] l) { using (var n = Round(Style.Rgb("FAFAF7"), 3.6f)) foreach (var p in l) g.DrawPath(n, p); }
        void Fill(GraphicsPath p, string k) { using (var b = new SolidBrush(Style.Rgb(k))) g.FillPath(b, p); using (var n = Round(Color.FromArgb(56, 0, 0, 0), 0.7f)) g.DrawPath(n, p); }
        void Line(GraphicsPath p, string k, float w, float al = 1) { using (var n = Round(Color.FromArgb((int)(al * 255), Style.Rgb(k)), w)) g.DrawPath(n, p); }
        switch (toy)
        {
            case Plaything.mouse:
            {
                float wag = sin(t * 14) * 3, w = 1.2f + abs(cos(t * 9)) * 3.4f;
                var tail = Keep(Curve(P(-10, -2), P(-15, -5), P(-18, 5 - wag), P(-23, 1 + wag))); var body = Keep(new GraphicsPath()); body.AddBezier(P(13, -2), P(8, 11), P(-11, 12), P(-11, -4)); body.AddBezier(P(-11, -4), P(-9, -6), P(10, -6), P(13, -2)); body.CloseFigure();
                var key = Keep(new GraphicsPath()); key.AddLine(-3, 6, -3, 10); key.StartFigure(); key.AddEllipse(-3 - w, 10, w, 4.4f); key.StartFigure(); key.AddEllipse(-3, 10, w, 4.4f); var ear = Keep(Oval(3.5f, 6, 3.6f, 3.8f));
                Edge(tail, body, ear, key); Line(tail, "E58B98", 1.8f); Line(key, "D9A02B", 1.7f); Fill(body, "9AA6B5"); Fill(ear, "B9C3CF"); Fill(Keep(Oval(3.7f, 5.8f, 2, 2.2f)), "F0A9B4"); Fill(Keep(Oval(8, 1.6f, 1.2f, 1.4f)), "1D1D1F"); Fill(Keep(Oval(13, -1.6f, 1.4f, 1.3f)), "E58B98"); break;
            }
            case Plaything.feather:
            {
                float spread = sin(t * 11) * 0.06f; var l = new List<GraphicsPath>(); var turns = new[] { -0.62f - spread, 0.62f + spread, 0 };
                for (int i = 0; i < 3; i++) { float n = i == 2 ? 19 : 15; var p = Keep(new GraphicsPath()); p.AddBezier(P(0, 0), P(-6.5f, -n * 0.35f), P(-4, -n * 0.9f), P(0, -n)); p.AddBezier(P(0, -n), P(4, -n * 0.9f), P(6.5f, -n * 0.35f), P(0, 0)); p.CloseFigure(); using (var m = new Matrix()) { m.Rotate(turns[i] * 57.29578f); p.Transform(m); } l.Add(p); }
                var bead = Keep(Oval(0, 0, 2.8f, 2.8f)); Edge(l.Concat(new[] { bead }).ToArray()); var cols = new[] { "37A6A0", "F0A33A", "E0567A" }; for (int i = 0; i < 3; i++) Fill(l[i], cols[i]);
                foreach (float q in turns) { var p = Keep(new GraphicsPath()); p.AddLine(0, 0, sin(q) * 11, -cos(q) * 11); Line(p, "FFFFFF", 0.9f, 0.7f); } Fill(bead, "7A4B2E"); break;
            }
            case Plaything.laser:           // only light. The tile also shows where it comes from
            {
                float x = f == null ? 9 : 0, big = 1 + 0.08f * sin(t * 21); void Glow(string k, float r, float al) { using (var b = new SolidBrush(Color.FromArgb((int)(al * 255), Style.Rgb(k)))) g.FillEllipse(b, x - r, -x - r * 0.8f, 2 * r, 1.6f * r); }
                if (f == null)
                {
                    GraphicsPath Bar(float from, float to) { var p = Keep(new GraphicsPath()); p.AddLine(from, -from, to, -to); return p; }
                    Line(Bar(-3, x), "FF3B30", 1.5f, 0.6f); Line(Bar(-14, -5), "FAFAF7", 10.4f); Line(Bar(-7, -3.8f), "FAFAF7", 7.6f); Line(Bar(-7, -3.8f), "C3CCD6", 4.4f); Line(Bar(-14, -7), "3F4A5A", 7); Fill(Keep(Oval(-10.5f, 10.5f, 1.8f, 1.8f)), "E5483C");
                }
                Glow("FF3B30", 8 * big, 0.2f); Glow("FF3B30", 5.6f * big, 0.35f); Glow("FF2A20", 3.6f, 1); Glow("FFE4DE", 1.6f, 1); break;
            }
            case Plaything.fish:
            {
                float w = sin(t * 13) * 2; var fin = Keep(new GraphicsPath()); fin.AddLine(-8, 0, -16.5f, 6.5f + w); Bow(fin, P(-16.5f, 6.5f + w), P(-12.5f, w), P(-16.5f, -6.5f + w)); fin.CloseFigure();
                var body = Keep(new GraphicsPath()); body.AddBezier(P(14, 0), P(8, 10.5f), P(-4, 9), P(-10, 0)); body.AddBezier(P(-10, 0), P(-4, -9), P(8, -10.5f), P(14, 0)); body.CloseFigure();
                Edge(fin, body); Fill(fin, "F08A4B"); Fill(body, "4FA9D8");
                if (real) { Fill(Keep(Oval(8.2f, 1.6f, 2.1f, 2.1f)), "FFFFFF"); Fill(Keep(Oval(8.7f, 1.6f, 1.1f, 1.1f)), "1D1D1F"); Line(Keep(Arc(P(4.6f, 5), P(2.4f, 0.4f), P(4.4f, -4.4f))), "2F7FAE", 1.2f); foreach (var (x, y) in new[] { (-0.6f, 2.4f), (-0.6f, -2.2f), (-4.4f, 0.1f) }) Line(Keep(Arc(P(x + 1.2f, y + 1.7f), P(x - 1.2f, y), P(x + 1.2f, y - 1.7f))), "FFFFFF", 1, 0.7f); break; }
                foreach (float x in new[] { -4.5f, -0.5f, 3.5f }) Line(Keep(Arc(P(x, 4.6f), P(x + 2.6f, 0), P(x, -4.6f))), "FFFFFF", 1.2f, 0.75f);
                var eye = Keep(new GraphicsPath()); eye.AddLine(7.6f, 3, 10, 0.6f); eye.StartFigure(); eye.AddLine(10, 3, 7.6f, 0.6f); Line(eye, "1D1D1F", 1.1f); break;
            }
            case Plaything.bone:
            {
                var o = Keep(new GraphicsPath()); foreach (var (x, y, from) in new[] { (10.4f, 3.1f, 189), (10.4f, -3.1f, 57), (-10.4f, -3.1f, 9), (-10.4f, 3.1f, -123) }) o.AddArc(x - 3.9f, y - 3.9f, 7.8f, 7.8f, from, -246); o.CloseFigure();
                Edge(o); Fill(o, "F8E9CB"); Line(o, "A9845A", 0.9f); Line(Keep(Arc(P(-6, 0.9f), P(0, 1.8f), P(5, 1))), "FFFFFF", 1.4f, 0.8f); Line(Keep(Arc(P(9.6f, -3), P(11.6f, -4.2f), P(12.2f, -2.2f))), "D3B183", 1); Line(Keep(Arc(P(-12, 3.4f), P(-10.4f, 4.6f), P(-9.4f, 3))), "D3B183", 1); break;
            }
            case Plaything.bamboo:          // hangs down from the mouth, which is at (0, 0). It gets shorter from the top
            {
                var st = g.Save(); Munch(t, out float bite, out float left, out _); if (f == null) { g.RotateTransform(-36); g.TranslateTransform(0, 14.5f); left = 0.8f; bite = 0; }
                float foot = -9 - 26 * left; var stalk = Keep(new GraphicsPath()); stalk.AddLine(-2.7f, -0.5f, -2.7f, foot); stalk.AddLine(2.7f, foot, 2.7f, -0.5f); stalk.CloseFigure(); var leaves = new List<GraphicsPath>();
                foreach (var (y, turn, n) in new[] { (foot + 5, 1.15f, 13f), (foot + 5, -0.75f, 10f), (foot + 14, -1.25f, 12f) }) if (y < -4)
                { var p = Keep(new GraphicsPath()); p.AddBezier(P(0, 0), P(-3.4f, n * 0.3f), P(-2.6f, n * 0.75f), P(0, n)); p.AddBezier(P(0, n), P(2.6f, n * 0.75f), P(3.4f, n * 0.3f), P(0, 0)); p.CloseFigure(); using (var m = new Matrix()) { m.Translate(0, y); m.Rotate(turn * 57.29578f); m.Translate(0, 2); p.Transform(m); } leaves.Add(p); }
                Edge(leaves.Concat(new[] { stalk }).ToArray()); foreach (var p in leaves) Fill(p, "4F9A3A"); Fill(stalk, "8CC152");
                var shine = Keep(new GraphicsPath()); shine.AddLine(-1.1f, -1.6f, -1.1f, foot + 1.2f); Line(shine, "C6E590", 1.2f);
                for (float y = foot + 5; y < -2; y += 9) { var ring = Keep(new GraphicsPath()); ring.AddLine(-2.9f, y, 2.9f, y); Line(ring, "4E8230", 1.3f); }
                for (int i = 0; i < 4 && bite > 0.05f; i++) { float q = frac(t * 1.5f + i * 0.27f); using (var b = new SolidBrush(Color.FromArgb((int)(255 * bite * (1 - q)), Style.Rgb(i % 2 == 0 ? "8CC152" : "4F9A3A")))) g.FillEllipse(b, (i - 1.5f) * (2.5f + 5 * q) - 1.1f, 1 - 16 * q * q - 1.1f, 2.2f, 2.2f); }
                g.Restore(st); break;
            }
            case Plaything.ball:
            {
                var o = Keep(Oval(0, 0, 10, 10)); Edge(o); Fill(o, "FBFAF6"); var st = g.Save(); g.SetClip(o, CombineMode.Intersect); int n = 0;
                foreach (string k in new[] { "E5483C", "F6C544", "3E8EDE" }) { var p = Keep(new GraphicsPath()); p.AddPie(-24, -17, 44, 44, 120 * n++ + 14, 62); Fill(p, k); }
                Fill(Keep(Oval(-2, 5, 2.3f, 1.9f)), "FBFAF6"); Line(Keep(Arc(P(4, 8), P(8.4f, 5), P(8.6f, 0))), "FFFFFF", 1.3f, 0.55f); g.Restore(st); Line(o, "000000", 0.8f, 0.25f); break;
            }
            case Plaything.juice:
            {
                Drink(t, out _, out float level, out _); PointF tip = P(6.5f, 21), foot = P(-2.5f, -7); if (f == null) level = 0.8f; else { tip = P(f.tip.x, f.tip.y); foot = P(f.foot.x, f.foot.y); }
                // The straw goes on as a part of the animal, so that its end can be in the mouth. Only a picture has no parts.
                bool whole = f == null || f.u.p3.z == (float)Animal.picture; if (!whole) tip = P(foot.X + (tip.X - foot.X) * 23.5f / (tip.Y + 7), 16.5f);
                var glass = Keep(new GraphicsPath()); glass.AddLine(-8.4f, 12, -6.4f, -10.5f); glass.AddBezier(P(-6.4f, -10.5f), P(-6.2f, -13), P(6.2f, -13), P(6.4f, -10.5f)); glass.AddLine(6.4f, -10.5f, 8.4f, 12); glass.CloseFigure();
                float top = -9.5f + 17 * level, half = 5.3f + 1.9f * (top + 9.5f) / 21; var juice = Keep(new GraphicsPath()); juice.AddLine(-half, top, -5.3f, -9); juice.AddBezier(P(-5.3f, -9), P(-5, -10.6f), P(5, -10.6f), P(5.3f, -9)); juice.AddLine(5.3f, -9, half, top); juice.CloseFigure();
                var straw = Keep(new GraphicsPath()); straw.AddLine(foot, tip); var rim = Keep(Oval(0, 12, 8.4f, 1.9f));
                void Tube(string k, float w) { using (var n = new Pen(Style.Rgb(k), w)) g.DrawPath(n, straw); }
                Edge(glass, rim); if (whole) Line(straw, "FAFAF7", 6); Fill(glass, "D9EEF5"); Fill(rim, "EEF8FB"); Tube("3A2A22", 4.4f); Tube("FFFFFF", 2.4f); Fill(juice, "FFA928"); Fill(Keep(Oval(0, top, half, 1.5f)), "FFC861");
                Line(Keep(Arc(P(-5.6f, 8), P(-5, -1), P(-4.6f, -7.5f))), "FFFFFF", 1.5f, 0.75f); Line(glass, "3A2A22", 1.1f, 0.8f); break;
            }
            case Plaything.bored:
            {
                var bow = Keep(new GraphicsPath()); foreach (int x in new[] { 1, -1 }) { bow.StartFigure(); bow.AddBezier(P(2 * x, 5), P(7 * x, 10), P(10 * x, 14.5f), P(13.5f * x, 12)); bow.AddBezier(P(13.5f * x, 12), P(15.5f * x, 9), P(14.5f * x, 0), P(12 * x, -1)); bow.AddBezier(P(12 * x, -1), P(9 * x, -1.5f), P(5 * x, 2), P(2 * x, 3)); bow.CloseFigure(); }
                var knot = Keep(Oval(0, 4, 3.6f, 3.8f)); var lids = Keep(new GraphicsPath()); lids.AddLine(-10.5f, -6, -2, -6); lids.StartFigure(); lids.AddLine(2, -6, 10.5f, -6); Edge(bow, knot, lids); Fill(bow, "F28A22"); Fill(knot, "F28A22"); foreach (var (x, y) in new[] { (7.5f, 7f), (12f, 9.3f), (11.4f, 2.6f), (-7.5f, 7f), (-12f, 9.3f), (-11.4f, 2.6f), (0f, 4.2f) }) Fill(Keep(Oval(x, y, 1.35f, 1.35f)), "FFEDC4");
                foreach (float x in new[] { -6.2f, 6.2f }) { var e = Keep(new GraphicsPath()); e.AddArc(x - 3.7f, -9.7f, 7.4f, 7.4f, 180, 180); e.CloseFigure(); Edge(e); Fill(e, "FFFFFF"); var w = Keep(new GraphicsPath()); w.AddArc(x - 0.6f, -7.9f, 3.8f, 3.8f, 180, 180); w.CloseFigure(); Fill(w, "1D1D1F"); }
                Line(lids, "3A2A22", 1.6f); break;
            }
            default:
            {
                string k = Model.Accent; var o = Keep(Oval(0, 0, 8.5f, 8.5f)); var end = Keep(Curve(P(6, -6), P(10, -11), P(12, -1), P(17, -5)));
                Edge(o, end); Line(end, k, 1.5f); Fill(o, k); var st = g.Save(); g.SetClip(o, CombineMode.Intersect);
                foreach (var q in new[] { Arc(P(-2, -8), P(-6, -1), P(-1, 8)), Arc(P(2, -8), P(-1, -1), P(4, 7)) }) Line(Keep(q), "000000", 1, 0.25f);
                foreach (var q in new[] { Arc(P(-8, 3), P(1, 8), P(8, 1)), Arc(P(-8, -1), P(1, 4), P(8, -2)), Arc(P(-7, -5), P(1, 0), P(7, -5)) }) Line(Keep(q), "FFFFFF", 1, 0.6f);
                g.Restore(st); break;
            }
        }
        foreach (var p in all) p.Dispose();
    }
    /// The treat of a character, for the menu.
    public static Bitmap Treat(Style s, int px)
    {
        if (s.Human) return Still.Thing(Plaything.none, s, px);
        var b = new Bitmap(px, px, PixelFormat.Format32bppPArgb);
        using (var g = Graphics.FromImage(b)) { Effects.Setup(g, px, px / 36f); g.TranslateTransform(18, 18); g.RotateTransform(-38); if (Treat(s) == Plaything.fish) g.TranslateTransform(0, 3); Upright(Treat(s), g, 0); }      // a fish is longer behind than in front
        return b;
    }
    /// For the tiles in the settings. A surprise shows the first four toys that suit the character.
    public static Bitmap Picture(Plaything toy, int px, Style who)
    {
        var suits = Of(who); if (who.Human && suits.Contains(toy)) return Still.Thing(toy, who, px);
        var b = new Bitmap(px, px, PixelFormat.Format32bppPArgb);
        using (var g = Graphics.FromImage(b))
        {
            Effects.Setup(g, px, px / 38f);
            void Put(Plaything k, float x, float y, float z) { var st = g.Save(); g.TranslateTransform(x, y); g.ScaleTransform(z, z); g.TranslateTransform(k == Plaything.mouse ? 3 : 0, k == Plaything.feather ? 9 : k == Plaything.mouse ? -3 : k == Plaything.juice ? -4.5f : k == Plaything.bored ? -2 : 0); k.Paint(g, 0.1f); g.Restore(st); }
            if (toy == Plaything.any && who.Human) for (int i = 0; i < 3; i++) using (var p = Still.Thing(suits[i == 0 ? 3 : i], who, px / 2)) { var st = g.Save(); g.TranslateTransform(i == 0 ? 9.5f : i == 1 ? 0 : 19, i == 0 ? 37 : 19); g.ScaleTransform(1, -1); g.DrawImage(p, 0, 0, 19, 19); g.Restore(st); }
            else if (toy == Plaything.any) for (int i = 0; i < 4; i++) Put(suits[i], i % 2 == 0 ? 10.3f : 27.7f, i < 2 ? 28 : 9.5f, 0.52f);
            else if (toy == Plaything.none) using (var n = Round(Color.FromArgb(90, 0, 0, 0), 1.7f)) { g.DrawEllipse(n, 9.9f, 9.9f, 18.2f, 18.2f); g.DrawLine(n, 12.6f, 12.6f, 25.4f, 25.4f); }
            else Put(toy, 19, 19, toy == Plaything.juice ? 0.93f : 1.05f);
        }
        return b;
    }
    /// Test sheet: every toy, played with the real springs, a picture every 0.35 s.
    public static void Sheet(string path)
    {
        const int cw = 200, chh = 184, cols = 18;
        using (var o = new Bitmap(cw * 9, chh * 2 * Real.Length, PixelFormat.Format32bppPArgb)) using (var g = Graphics.FromImage(o))
        {
            g.Clear(Style.Rgb("F4F4F2"));
            for (int n = 0; n < Real.Length; n++)
            {
                var a = new Animator { heading = n % 2 == 0 ? -2.35f : -0.8f, toys = Real[n] }; a.play(Act.play); var s = Style.Builtins[new[] { 1, 0, 6, 5, 8, 10, 9, 7, 11, 11 }[n]];
                for (int k = 0; k < cols; k++) { for (int i = 0; i < 21; i++) a.step(1 / 60f); using (var to = new Surface(cw, chh)) { Still.Live(to, a, s, cw / 240f); Native.GdiFlush(); g.DrawImage(to.bmp, k % 9 * cw, (n * 2 + k / 9) * chh); } }
            }
            o.Save(path, ImageFormat.Png);
        }
    }
}
