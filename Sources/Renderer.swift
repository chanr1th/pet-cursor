import AppKit
import Metal
import QuartzCore

private let shaderSource = """
#include <metal_stdlib>
using namespace metal;
struct Prim { float4 a, b, sh, up, info; };
struct U { float4 view, headC, headF, headL, headU, fur, fur2, eye, pupil, outline, line, inner, acc, p1, p2, p3; };
struct V { float4 pos [[position]]; };
vertex V vs(uint i [[vertex_id]]) { float2 p = float2((i << 1) & 2, i & 2); V o; o.pos = float4(p * 2 - 1, 0, 1); return o; }

static float cross2(float2 a, float2 b) { return a.x * b.y - a.y * b.x; }
// Exact distance to a capsule whose ends have different radii.
static float cone(float2 p, float2 a, float2 b, float ra, float rb) {
    float2 ba = b - a; float l2 = dot(ba, ba), dr = ra - rb;
    if (l2 <= dr * dr + 1e-4) return min(length(p - a) - ra, length(p - b) - rb);
    float l = sqrt(l2); float2 d = ba / l, q = p - a; float2 w = float2(abs(cross2(d, q)), dot(d, q));
    float s = dr / l, c = sqrt(1 - s * s), k = dot(w, float2(-s, c));
    if (k < 0) return length(w) - ra;
    if (k > c * l) return length(w - float2(0, l)) - rb;
    return dot(w, float2(c, s)) - ra;
}
static float smin(float a, float b, float k) { if (k < .01) return min(a, b); float h = max(k - abs(a - b), 0.0) / k; return min(a, b) - h * h * k * .25; }
static float cover(float d, float aa) { return clamp(.5 - d / aa, 0.0, 1.0); }
static float hash(float2 p) { return fract(sin(dot(p, float2(41.3, 289.1))) * 43758.5); }

// The coat: the main colour, with the second one where the pattern puts it. T runs along a bone, `dorsal` is how far up the back it is,
// and f, l and uu are places on the head.
static float3 coat(constant U &u, int part, float T, float dorsal, float side, float hh, float f, float l, float uu, float aa) {
    int pat = int(u.p1.x); float3 col = u.fur.rgb; float m = 0;
    if (pat == 1) {
        float wv = .04 * sin(dorsal * 5);
        if (part == 0 || part == 1) { float b = abs(fract((T + (part == 1 ? .1 : 0.0) + wv) * 3.4) - .5) * 2; m = smoothstep(0.0, .12, b - mix(1.02, .60, clamp(dorsal * .75 + .55, 0.0, 1.0))); }
        else if (part == 9) { float b = abs(fract(T * 5.5) - .5) * 2; m = smoothstep(.0, .15, b - .5); }
        else if (part >= 3 && part <= 6) { float b = abs(fract(T * 4 + .2) - .5) * 2; m = smoothstep(.0, .15, b - .72) * step(.2, T); }
        else if (part == 2 && hh > 0) {
            float a = max(0.0, 1 - smoothstep(.35, .95, uu));
            for (int k = -1; k <= 1; k++) { float len = k == 0 ? .30 : .42; m = max(m, (1 - smoothstep(.03, .065, abs(l - k * .2))) * smoothstep(len, len + .08, uu)); }
            if (abs(l) > .72) m = max(m, 1 - smoothstep(.03, .06, min(abs(uu - .02), abs(uu + .24))));
            (void)a;
        }
    } else if (pat == 2) {
        if (part == 0) m = smoothstep(.12, .2, -dorsal - .1);
        if (part == 1) m = smoothstep(.0, .1, -dorsal - .15);
        if (part == 7) m = 1;
        if (part == 4 || part == 6) m = smoothstep(.72, .76, T);
        if (part == 9) m = smoothstep(.74, .76, T);
        if (part == 2 && hh > 0 && f > 0) m = max(smoothstep(.0, .06, .50 - length(float2(l * .95, uu + .52))), smoothstep(0.0, .03, .10 - abs(l) - max(0.0, uu) * .12) * step(uu, .7) * step(-.5, uu) * (u.p3.z == 1 ? 0.0 : 1.0));
        if (part == 12) m = step(dorsal, .25);
    } else if (pat == 3) {
        if (part == 0) m = step(.42, sin(T * 6.5 + 1.2) * .7 + dorsal * .75);
        if (part == 2 && hh > 0) m = step(.0, l * 1.1 + uu * .55 - .28 + .06 * sin(uu * 9));
        if (part == 8) m = side > 0 ? 1 : 0;
        if (part == 9) m = step(.35, T);
        if (part == 5) m = step(T, .3);
        if (u.p3.z == 4 && part == 8) m = 1;
        if (u.p3.w == 3) {                                                      // a bulldog wears a saddle: its back, its thighs, and its head around one eye. Its chest and its paws stay white
            float wave = .05 * sin(T * 17 + dorsal * 5); m = part == 5 || part == 9 ? 1 : 0;
            if (part == 0) m = step(.12 + .5 * smoothstep(.55, 1.0, T) + wave, dorsal);
            if (part == 1) m = step(.35 + wave, dorsal);
            if (part == 6) m = step(T + .07 * dorsal, .68);
            if (part == 2) m = max(step(length(float2((l - .98) / .80, (uu - .38) / .80)) + .03 * sin(uu * 11 + l * 7), 1.0), step(f + .06 * sin(uu * 9) + smoothstep(-.5, -.8, uu), -.3));
        }
    } else if (pat == 4 && u.fur2.w > 1) {                                      // a panda: dark ears, legs and shoulders, and a patch around each eye
        if (part >= 3 && part <= 8) m = 1;
        if (part == 0) m = smoothstep(.60, .63, T + .05 * dorsal + .015 * abs(fract(dorsal * 7) - .5));
        if (part == 1) m = 1 - smoothstep(.42, .50, T);
        if (part == 2 && hh > 0 && f > 0) { float2 e = float2(abs(l) - .475, uu + .065); e = float2(e.x * .79 + e.y * .61, e.y * .79 - e.x * .61); float a = atan2(e.x, e.y); m = smoothstep(.0, .07, 1 + .025 * abs(fract(a * 3) - .5) - length(e / float2(.25, .395))); }
    } else if (pat == 4) {
        if (part >= 7 && part <= 9) m = 1;
        if (part == 4 || part == 6) m = smoothstep(.45, 1.0, T);
        if (part == 2 && hh > 0) m = 1 - smoothstep(.45, .95, length(float2(l, uu + .22)) + (f < 0 ? 1.0 : 0.0));
        if (part == 12) m = 1;
    } else if (pat == 5) {
        float2 g = part == 2 ? float2(l, uu) * 2.6 + 7 : float2(T * 4 + part * 3.1, dorsal * 2.1 + 9);
        float2 c = floor(g), o = fract(g) - .5; float r = hash(c);
        m = r > .3 ? 1 - smoothstep(.2, .28, length(o - (r - .5) * .3)) : 0;
        if (part == 2 && f > .3 && uu < .25) m = 0;
        if (part == 7) m = 0;
    } else if (pat >= 6) {                                                 // hero suit
        if (part <= 1 || (part >= 3 && part <= 7)) m = 1;
        if (part == 2 && hh > 0 && f > 0) {
            float se = aa / u.headC.w;
            if (pat == 6) m = cover(max(abs(uu - .03) - .27 + .10 * abs(l) - .05 * smoothstep(.12, .0, abs(l)), abs(l) - .93), se * 1.5);   // eye mask
            else m = 1 - cover(length(float2(l * .92, uu + .62)) - .46, se * 1.5);                       // hood, open around the mouth
        } else if (part == 2 && pat == 7) m = 1;
        if (part == 2 && pat == 6 && hh > 0 && f <= 0) m = 1 - smoothstep(.08, .12, abs(uu - .03));       // the mask's band goes round
        if (part == 8 && pat == 7) m = 1;
    }
    col = mix(col, u.fur2.rgb, clamp(m, 0.0, 1.0));
    if (pat >= 6) {                                                        // boots and belt in the cape's colour
        float ac = part == 7 ? 1.0 : (part == 4 || part == 6) ? smoothstep(.70, .74, T) : part == 0 ? 1 - smoothstep(.055, .075, abs(T - .30)) : 0.0;
        col = mix(col, u.acc.rgb, ac);
    }
    return col;
}
// The loading spinner on the forehead.
static float3 spin(constant U &u, float3 col, float l, float uu, float fa) {
    float2 g = float2(l, uu - .52); float r = length(g), a = atan2(g.x, g.y) / 6.28318;
    float cell = floor(a * 8 + .5), ca = cell / 8 * 6.28318; float2 c = float2(sin(ca), cos(ca)) * .155;
    float on = fract(cell / 8 - u.p2.y);
    float3 sc = dot(u.fur.rgb, float3(.33)) > .5 ? float3(.1) : float3(1);
    return mix(col, sc, cover(length(g - c) - .036, fa) * mix(.15, 1.0, on * on) * step(r, .3));
}

// ---- Things to wear, for everybody.

static float seg(float2 p, float2 a, float2 b) { p -= a; b -= a; return length(p - b * clamp(dot(p, b) / max(dot(b, b), 1e-4), 0.0, 1.0)); }
// The edge of a lens: round, or cut off straight at the top when it is dark. k is a place on it, in its radii.
static float lensEdge(float2 k, bool dark) { return dark ? max(length(k * float2(.92, 1)) - 1, k.y - .52) : length(k) - 1; }
// Where p is on a lens (xy), and how far it is from its edge on the screen (z, below 0 on the lens). b and `up` point from its middle to its right and its top.
static float3 onLens(float2 p, float2 x, float2 y, bool dark) {
    float w = cross2(x, y), xx = dot(x, x), yy = dot(y, y), least = .14 * max(xx, yy);
    if (abs(w) < least) {                                                                                   // seen from the side it is thin, but never just a line
        float more = (w < 0 ? -least : least) - w; w += more;
        if (yy >= xx) x += float2(y.y, -y.x) * more / yy; else y += float2(-x.y, x.x) * more / xx;
    }
    float2 a = float2(y.y, -y.x) / w, b = float2(-x.y, x.x) / w, k = float2(dot(p, a), dot(p, b)); float e = lensEdge(k, dark);
    float2 n = normalize(float2(lensEdge(k + float2(.01, 0), dark) - e, lensEdge(k + float2(0, .01), dark) - e) + float2(0, 1e-5));
    float h = (xx + yy) * .5, far = length(p) - sqrt(h + sqrt(max(h * h - w * w, 0.0))) * (dark ? 1.09 : 1.0);      // the estimate is too small around a narrow lens, but nothing reaches further than its radius
    return float3(k, max(e / length(a * n.x + b * n.y), far));
}
// What a lens does to the colour behind it, and the light it throws back.
static float3 lens(float3 c, float2 k, bool dark, float on, float aa) {
    float s = k.x - k.y * .5;
    if (dark) return mix(c, mix(float3(.06, .06, .08), float3(.47, .50, .55), cover(max(abs(s + .38) - .24, max(k.y - .32, -k.y - .30)), aa)), on);
    return mix(c, float3(1, 1, 1), on * (.10 + .55 * cover(max(min(abs(s + .62) - .10, abs(s + .36) - .05), length(k) - .74), aa)));
}
// A white straw with a dark line around it. d: how far it is to its edge, and k: its size.
static float3 straw(float d, float k, float aa) { return mix(float3(.227, .165, .133), float3(1, 1, 1), cover(d + 1.0 * k, aa)); }
// The dots and the pompom of a party hat are yellow, or white if the hat is.
static float3 trim(float3 acc) { float3 y = float3(.99, .84, .43); return dot(abs(acc - y), float3(1, 1, 1)) < .6 ? float3(1, .98, .94) : y; }
// A paper hat with polka dots: `o` points out of it, T runs from its brim to its tip, and `size` is its radius there and its length.
static float3 paper(constant U &u, float3 o, float T, float2 size, float aa) {
    float row = floor(T * 3.6), m = 6 - row, a = atan2(dot(o, u.headL.xyz), dot(o, u.headF.xyz)) / 6.28318;
    float2 g = float2((fract(a * m + row * .5 + .5) - .5) / m * 6.28318 * size.x, (fract(T * 3.6) - .5) / 3.6 * size.y);
    return mix(u.acc.rgb, trim(u.acc.rgb), cover(length(g) - 1.55, aa) * step(row, 2.5));
}
// The big bow with dots. q is a place on the screen, from the middle of the head and in its radii.
static float3 ribbon(constant U &u, float2 q, float aa) {
    float2 a = u.headL.xy, b = u.headU.xy; float w = a.x * b.y - a.y * b.x; w = w < 0 ? min(w, -.3) : max(w, .3);
    float2 k = float2(abs(q.x * b.y - q.y * b.x) / w, (a.x * q.y - a.y * q.x) / w); k.x = abs(k.x);
    float d = min(min(length(k - float2(0, 1.19)), length(k - float2(.48, 1.37))), min(length(k - float2(.76, 1.17)), length(k - float2(.82, 1.62))));
    return mix(float3(.95, .53, .13), float3(1, .93, .77), cover(d - .092, aa));
}

// Short fur. Every hair along an edge rises slowly to its tip and falls back quickly, and no two are equally long; s counts the hairs.
static float hairs(float s) { float x = fract(s); return min(x / .72, (1 - x) / .28) * (.35 + .65 * hash(float2(floor(s), 7))); }
// How far the fur sticks out at p. d: how far p is from the edge of the bone. The hairs lie downwards on both sides.
static float fringe(constant Prim &q, float2 p, float d) {
    int part = int(q.info.x); float2 ba = q.b.xy - q.a.xy, o = p - q.a.xy; float t = clamp(dot(o, ba) / max(dot(ba, ba), 1e-3), 0.0, 1.0); o -= ba * t;
    float s = (atan2(abs(o.x), o.y) * mix(q.a.w, q.b.w, t) + t * length(ba)) / 3.0 + part * 5, size = part < 3 || part == 9 ? 1.15 : part == 7 ? .25 : part == 8 ? .5 : .65;
    return size * (.75 * hairs(s) + .25 * hairs(s * .37 + 9)) * smoothstep(-5.0, -2.5, d) * smoothstep(4.0, 2.0, d);
}
// Soft hairs all over the coat. o: a place on a bone, from its middle; r: how thick the bone is there. They point away from the middle, and down, and are thicker at the root.
static float combed(float2 o, float r, float aa) {
    float ink = 0; float2 home = floor(o / float2(5.6, 7.0));
    for (int k = 0; k < 9; k++) {
        float2 c = home + float2(k % 3 - 1, k / 3 - 1); float a = hash(c + 3.1), b = hash(c + 17.7);
        float2 m = (c + float2(.2 + .6 * a, .2 + .6 * b)) * float2(5.6, 7.0), way = normalize(m / r + float2(.02, -.75)) * (1.6 + 1.2 * b);
        ink = max(ink, cover(cone(o, m - way, m + way, .28, .05), aa) * (.35 + .65 * a));
    }
    return ink;
}

// Places on the muzzle of a panda. q: a place on the screen, from the middle of the head and in its radii.
static float2 spot(constant U &u, float f, float l, float up) { return u.headF.xy * f + u.headL.xy * l + u.headU.xy * up; }
// How far to the left and up q is on the front of the muzzle.
static float2 muzzle(constant U &u, float2 q) {
    float2 a = u.headL.xy, b = u.headU.xy; q -= u.headF.xy * 1.165; float w = a.x * b.y - a.y * b.x; w = w < 0 ? min(w, -.3) : max(w, .3);
    return float2(q.x * b.y - q.y * b.x, a.x * q.y - a.y * q.x) / w;
}
// How far q is from the line of the lips: down from the nose, and to both sides around the muzzle, where the corners go up. The far side is out of sight.
static float lips(constant U &u, float2 q) {
    float d = u.headF.z > -.1 ? seg(q, spot(u, 1.235, 0, -.355), spot(u, 1.225, 0, -.465)) : 1e3;
    for (int i = -1; i <= 1; i += 2) if (u.headF.z * .8 + u.headL.z * i * .6 > 0) {
        float2 a = spot(u, 1.225, 0, -.465), b = spot(u, 1.185, i * .11, -.525), c = spot(u, 1.095, i * .21, -.515), e = spot(u, 1.0, i * .29, -.445);
        d = min(d, min(seg(q, a, b), min(seg(q, b, c), seg(q, c, e))));
    }
    return d;
}

static float4 shade(float2 at, constant U &u, constant Prim *pr) {
    float s = u.view.x, aa = 1.3 / s;
    float2 p = float2(at.x, u.view.y - at.y) / s;
    int n = int(u.view.z); bool furry = u.fur2.w > 1;
    float D = 1e3, best = -1e4, nearest = 1e3, S = 1e3, dh = 1e3, headZ = -1e4, dl = 1e3, legZ = -1e4;
    float3 glass = float3(0, 0, 1e3); float2 rim = float2(0, 0); float snout = 1e3; bool dark = false; float glassZ = -1e4; float2 sip = float2(1e3, 1); float dEar = 1e3, dEar2 = 1e3, contact = 1e3; int win = 0, near = 0; float wt = 0, nt = 0; float3 nrm = float3(0, 0, 1);
    for (int i = 0; i < n; i++) {
        constant Prim &q = pr[i];
        if (q.info.x == 18) {                                                   // one side of a pair of glasses
            bool k = q.info.z > 0; float3 g = onLens(p - q.a.xy, q.b.xy - q.a.xy, q.up.xy, k); float z = q.a.z + g.x * (q.b.z - q.a.z) + g.y * q.up.z;
            D = min(D, k ? g.z : abs(g.z + q.a.w) - q.a.w); if (g.z < aa + 1 && z > glassZ) { glass = g; glassZ = z; rim = float2(q.a.w, q.info.y); dark = k; snout = q.info.w > 0 ? cone(p, q.sh.xy, q.sh.zw, q.b.w, q.info.w) : 1e3; }
            continue;
        }
        if (q.info.x == 22) { sip = float2(max(cone(p, q.a.xy, q.b.xy, q.a.w, q.b.w), dot(p - q.a.xy, q.up.xy)), q.info.y); D = min(D, sip.x); continue; }      // a straw, cut off at the lip
        float d = cone(p, q.a.xy, q.b.xy, q.a.w, q.b.w), more = 0;
        if (furry && q.info.x < 10 && d > -5 && d < 4) { more = fringe(q, p, d); d -= more; }
        D = smin(D, d, q.up.w);
        float2 ba = q.b.xy - q.a.xy; float t = clamp(dot(p - q.a.xy, ba) / max(dot(ba, ba), 1e-3), 0.0, 1.0);
        float r = mix(q.a.w, q.b.w, t) + more, z = mix(q.a.z, q.b.z, t);
        int part = int(q.info.x);
        if (d < nearest) { nearest = d; near = i; nt = t; }
        if (d < 0) {
            float2 off = p - mix(q.a.xy, q.b.xy, t); float h = sqrt(max(r * r - dot(off, off), 0.0));
            float zz = z + h;
            if (zz > best) { best = zz; win = i; wt = t; nrm = float3(off, h) / r; }
        }
        if (part == 2) { if (d < dh) { dh = d; headZ = z; } }
        if ((part == 4 || part == 6) && d > 0 && d < dl) { dl = d; legZ = z; }
        if (part == 8) { if (q.info.w > 0) dEar = min(dEar, d); else dEar2 = min(dEar2, d); }
        // The shadow lies on the ground, so it is as squashed as the ground is.
        float2 gy = float2(1, 2.1); float ds = cone(p * gy, q.sh.xy * gy, q.sh.zw * gy, q.a.w * .85, q.b.w * .85);
        S = smin(S, ds, 6); if (part == 7) contact = min(contact, ds);
    }
    if (best < -9e3) { win = near; wt = nt; }
    constant Prim &w = pr[win];
    int part = int(w.info.x), pat = int(u.p1.x);
    float T = mix(w.info.y, w.info.z, wt), dorsal = dot(nrm, w.up.xyz);
    float3 vF = u.headF.xyz, vL = u.headL.xyz, vU = u.headU.xyz;
    float2 hq = (p - u.headC.xy) / u.headC.w; float hh = 1 - dot(hq, hq);
    float3 hv = float3(hq, sqrt(max(hh, 0.0)));
    float f = dot(hv, vF), l = dot(hv, vL), uu = dot(hv, vU);
    bool isHead = part == 2 || part == 12;

    float3 col = u.fur.rgb;
    if (part <= 9 || part == 12) {
        col = coat(u, part, T, dorsal, w.info.w, hh, f, l, uu, aa);
        if (u.p3.z == 1 && part == 7 && pat < 6) col = u.inner.rgb;                       // fox socks
        if (u.p3.z == 3 && part == 12) col = u.fur2.w > 1 ? u.fur.rgb : u.fur2.rgb;                       // bear muzzle
        if (furry && part == 12) col *= mix(float3(.945, .92, .88), float3(1, 1, 1), smoothstep(.1, .75, nrm.z + .9 * nrm.y));      // a panda's is white, with a soft shade under it
        if (part == 8 && u.p3.z != 4) {                                        // inside of the ear
            float d = w.info.w > 0 ? dEar : dEar2, low = u.p3.z == 3 ? 1.0 : smoothstep(.12, .5, T);
            col = mix(col, u.inner.rgb, cover(d + 2.9, aa * 2) * smoothstep(.15, .4, vF.z) * low);
        }
    } else if (part == 10) col = u.acc.rgb * mix(.86, 1.0, clamp(nrm.y + .7, 0.0, 1.0));
    else if (part == 11) col = float3(.985, .98, .96) * mix(.9, 1.0, clamp(nrm.y + .8, 0.0, 1.0));
    else if (part > 14) col = (part == 15 ? float3(.13, .13, .15) : part == 19 ? paper(u, nrm, T, float2(mix(w.a.w, w.b.w, wt), length(w.b.xy - w.a.xy)) / u.headC.w * 19, aa / u.headC.w * 19) : part == 20 ? trim(u.acc.rgb) : ribbon(u, (p - u.headC.xy) / u.headC.w, aa / u.headC.w)) * mix(.86, 1.0, clamp(nrm.y + .7, 0.0, 1.0)) * mix(.68, 1.0, smoothstep(.15, .5, nrm.z));
    if (part == 11 && u.p2.z < 5 && u.p3.w == 1) col = float3(.95, .75, .25) * mix(.8, 1.05, clamp(nrm.y + .7, 0.0, 1.0));

    if (furry) {                                                                // its white is only white around the face. The top of the head is cream, and the tummy a little yellow
        float3 far = u.fur.rgb - u.fur2.rgb; float white = clamp(dot(col - u.fur2.rgb, far) / max(dot(far, far), 1e-3), 0.0, 1.0);
        float warm = isHead ? .60 * smoothstep(.15, .95, uu + .30 * abs(l) - .25 * f) : part < 2 ? .22 + .78 * smoothstep(.45, -.85, nrm.y) : part == 9 ? .35 : 0.0;
        if (part < 10 || part == 12) col *= mix(float3(1, 1, 1), float3(.985, .925, .79), warm * white);
    }
    if (furry && part < 10 && part != 7) {                                       // the hairs of its coat, but not right around the eyes and the nose
        float3 hair = dot(col, float3(1, 1, 1)) > 1.5 ? col * float3(.93, .91, .87) : col + .06;
        col = mix(col, hair, combed(p - mix(w.a.xy, w.b.xy, wt * .5), max(mix(w.a.w, w.b.w, wt), 4.0), aa) * (isHead ? smoothstep(.86, .66, f) : 1));
    }

    // Gently darker towards the ground, which gives light coats some volume
    col *= mix(float3(.945, .925, .90), float3(1), smoothstep(-3.0, -.6, (p.y - u.headC.y) / u.headC.w));

    // Soft crease where the head or a leg overlaps the body
    if (!isHead && part != 8 && part < 10 && headZ > best && dh > 0) col = mix(col, u.line.rgb, cover(abs(dh - .5) - .3, aa) * .85 * smoothstep(.12, .4, vF.z) * smoothstep(-.35, .75, dot(normalize(p - u.headC.xy), normalize(float2(-vF.x, -.45)))));
    if (part < 8 && !isHead && legZ + 2 > best && dl < 2) col = mix(col, u.line.rgb, cover(abs(dl - .4) - .25, aa) * .55);

    // Face
    if (isHead && hh > 0 && f > 0) {
        float es = .245 * u.p2.w, ex = .43;
        float2 e = float2(abs(l) - ex, uu - .03) / es; float fw = max(aa / u.headC.w / es * 1.1 / max(.3, abs(f)), .02);
        if (abs(l) < 1 && u.headU.w == 0) {                                      // dark glasses hide the eyes
            int mode = int(u.p1.z); float open = u.p1.w;
            if (mode == 0 && open < .25) mode = 2;
            if (mode == 0) {
                float2 g = float2(e.x, e.y / mix(.4, 1.0, open)); float r = length(g), heavy = u.eye.w, top = 1.25 - 2.2 * heavy, on = 1;
                if (heavy > .01) { on = cover(g.y - top, fw); g -= float2((l > 0 ? .34 : -.34) * u.pupil.w, .12 * heavy); }     // bored: a lid hangs over an eye that looks to the side
                col = mix(col, u.eye.rgb, cover(r - 1, fw) * on);
                col = mix(col, u.pupil.rgb, cover(max(length(g) - u.p3.y * (1 - .3 * heavy), r - 1), fw) * on);
                float gl = u.p3.y > .8 ? .24 : .15;                              // a glint, on the same side in both eyes
                col = mix(col, float3(1), cover(length(g - float2(-.24, .30) * (1 - .9 * heavy)) - gl * (1 - .5 * heavy), fw) * on);
                if (heavy > .01) col = mix(col, float3(.10, .07, .06), cover(seg(e, float2(-1.2, top), float2(1.2, top)) - .10, fw) * smoothstep(.1, .3, heavy));
            } else if (mode == 3) {
                float r = length(e), a = atan2(e.y, e.x) / 6.28318 * (l > 0 ? 1 : -1);
                float sp = abs(fract(r * 2.1 - a - u.view.w * 1.5) - .5) * 2;
                col = mix(col, u.eye.rgb, cover(r - 1.05, fw) * smoothstep(.35, .6, sp));
            } else {
                float sg = mode == 1 ? 1 : -1; float2 g = float2(e.x, (e.y * sg + .45));
                float arc = max(abs(length(g) - 1) - .17, -(g.y - .25));
                float3 ec = dot(abs(u.eye.rgb - u.fur.rgb), float3(1)) > .5 && u.p3.y < .8 ? u.eye.rgb : u.pupil.rgb;
                if (dot(abs(ec - u.fur.rgb), float3(1)) < .3) ec = u.eye.rgb;
                if (pat == 4 && u.fur2.w > 1) ec = u.fur.rgb;                    // light, on a panda's dark patches
                col = mix(col, ec, cover(arc, fw));
            }
        }
        float fa = aa / u.headC.w * 1.2;
        if (u.p2.x > .03) {                                                     // open mouth
            float k = u.p2.x; float2 g = furry ? muzzle(u, hq) + float2(0, .495) : float2(l, uu + .42);
            float top = furry ? .03 - .55 * min(abs(g.x), .11) : .12 * k, hang = furry ? .14 * k : 0;                       // a panda's opens under its upper lip
            if (furry) col = mix(col, float3(.17, .12, .12), cover(max(length(g / float2(.23, .32 * k + .03)) - 1, (g.y - top) / .2) * .2, fa));      // its lower lip
            float mth = max(length(g / float2(.20, (furry ? .32 : .30) * k)) - 1, (g.y - top) / .2) * .2;
            col = mix(col, float3(.66, .13, .18), cover(mth, fa));
            col = mix(col, float3(.95, .50, .52), cover(max(mth, (length((g + float2(0, .22 * k)) / float2(.13, .12)) - 1) * .12), fa));
            float tooth = max(abs(abs(furry ? g.x : l) - .09) - .035 * clamp((g.y + hang + .02) / (.12 * k) , 0.0, 1.0), -g.y - hang - .02);
            col = mix(col, float3(1), cover(max(tooth, mth), fa) * step(.4, k));
        }
        if (u.p2.y >= 0) {                                                      // loading spinner on the forehead
            col = spin(u, col, l, uu, fa);
        }
    }
    if (furry && isHead) col = mix(col, float3(.17, .12, .12), cover(lips(u, hq) - .026, aa / u.headC.w) * .92);
    if (glassZ > best) {                                                        // glasses: in front of the head, but behind the snout and the nose
        float worn = snout > 1e2 ? 1 : (part == 12 && u.p3.z == 3) ? 0 : 1 - cover(snout, aa);
        col = lens(col, glass.xy, dark, cover(glass.z, aa) * worn, aa / u.headC.w * 3);
        col = mix(col, u.line.rgb, cover(abs(glass.z) - .8, aa) * worn);
        col = mix(col, rim.y > 0 ? float3(.13, .13, .15) : u.acc.rgb, cover(abs(glass.z + rim.x) - rim.x, aa) * worn);
    }
    col = mix(col, straw(sip.x, sip.y, aa), cover(sip.x, aa));
    if ((u.p2.z > 0 || u.p3.z == 1 || u.p3.z == 4) && isHead && vF.z > -.25) { // nose, sits on the muzzle tip
        float reach = u.p3.z == 1 ? 1.34 : (u.p3.z == 4 ? 1.36 : (u.p3.z == 3 ? (furry ? 1.215 : 1.12) : .97));
        float2 c = u.headC.xy + (vF.xy * reach - vU.xy * (furry ? .265 : reach > 1.05 ? .24 : .26)) * u.headC.w;
        float2 g = (p - c) / u.headC.w; float3 nc = reach > 1.05 ? float3(.1, .07, .07) : float3(.93, .50, .55);
        float w2 = (reach > 1.05 ? .15 : .085) * max(.55, abs(vF.z)), h2 = reach > 1.05 ? .11 : .06;
        col = mix(col, nc, cover((length(g / float2(w2, h2)) - 1) * h2, aa / u.headC.w));
    }

    float inside = cover(D, aa), ow = u.p1.y, edge = cover(D - ow, aa);
    float shadow = u.p3.x * (.85 * smoothstep(9.0, -12.0, S) + .75 * smoothstep(8.0, -5.0, contact));
    float halo = .10 * smoothstep(ow + 3.5, ow, D);                             // keeps the white edge readable on white pages
    float4 c = float4(0, 0, 0, max(shadow, halo));
    c = c * (1 - edge) + float4(u.outline.rgb, 1) * edge;
    c = c * (1 - inside) + float4(col, 1) * inside;
    return c;
}
// ---- The pug. It is drawn the way stickers are: flat shapes painted one over the other from back to front, each with a line of ink around it.

// Distance to a round line of radius r that reaches `a` far to both sides of the top.
static float arc(float2 p, float a, float r) { p.x = abs(p.x); float2 e = float2(sin(a), cos(a)); return e.y * p.x > e.x * p.y ? length(p - e * r) : abs(length(p) - r); }
// Where the line of sight through q meets an ellipsoid that turns with the head: forward, left and up, in half-axes.
static float3 onto(constant U &u, float2 q, float3 ax) {
    float3 a = float3(dot(q, u.headF.xy), dot(q, u.headL.xy), dot(q, u.headU.xy)) / ax, b = float3(u.headF.z, u.headL.z, u.headU.z) / ax;
    float A = dot(b, b), B = dot(a, b);
    return a + b * ((sqrt(max(B * B - A * (dot(a, a) - 1), 0.0)) - B) / A);
}

// The lower lip of a bulldog, across its muzzle. k: how far the mouth is open.
static float jawline(float x, float k) { return -4 - 9.5 * k + .055 * x * x; }
// The face of a bulldog is flat: nose, lips and teeth lie in one plane and turn together. This is where the line of sight through q meets it, as a place on the muzzle when seen from the front.
static float2 plane(float2 q, float3 across, float3 up) {
    float turn = across.x * up.y - across.y * up.x; turn = turn < 0 ? min(turn, -.3) : max(turn, .3);
    float2 a = float2(q.x * up.y - q.y * up.x, (across.x * q.y - across.y * q.x) * .9856) / turn;                       // it is .17 rad down from the line of sight
    float3 b = float3((a.y - .152) * -.1692 / 5.5, a.x / 15.6, (a.y - .152) * .9856 / 10.6), v = float3(.9856 / 5.5, 0, .1692 / 10.6);
    float A = dot(v, v), B = dot(b, v); b += v * ((sqrt(max(B * B - A * (dot(b, b) - 1), 0.0)) - B) / A);
    return b.yz * float2(13.5, 11.5);
}
// One light over the whole head of a bulldog, so that its cheeks and its chin belong together.
static float3 tone(float y) { return mix(float3(.955, .91, .88), float3(1.02, 1.02, 1.02), smoothstep(-27.0, 4.0, y)); }

// How much of one part of a Santa hat is seen past another. x: how far it is to the edge, w: how near it is.
float past(float4 m, float4 other, float aa) { return 1 - cover(other.x - aa, aa) * cover(m.w - other.w, aa); }
// Bones in the same layer (info.w) are one shape. They arrive in the order they are painted in.
static float4 inked(float2 at, constant U &u, constant Prim *pr) {
    float s = u.view.x, aa = 1.3 / s, W = clamp(1.25 / s, 1.55, 2.6), hs = u.headC.w / 19, ga = aa / hs, V = u.p3.w > 2 ? max(W * .5, .8 / s) : W * .5;     // W: width of the ink, V: around drool, hs: size of the head
    float2 p = float2(at.x, u.view.y - at.y) / s, hq = (p - u.headC.xy) / u.headC.w; int n = int(u.view.z);
    float3 ink = u.fur2.rgb * .42, dim = float3(.88, .79, .69), col = ink;
    bool bull = u.p3.w > 2; float deep = 5.5 + 4.5 * smoothstep(.5, .95, abs(u.headL.z));                                           // the snout is flat in front, and rounder from the side
    float3 h = onto(u, p - u.headC.xy, (bull ? float3(19.5, 25.2, 20) : float3(19.5, 24.7, 22)) * hs) * (bull ? float3(1, 1.3263, 1.0545) : float3(1, 1.3, 1.16)), z = onto(u, p - u.headC.xy - float2(u.headF.w, u.headL.w) - u.headF.xy * (6.4 - deep) * hs, float3(deep, bull ? 15.6 : 12.2, 10.6) * hs);
    float2 g = z.yz * float2(13.5, 11.5), j = float2(abs(g.x) - 4.8, g.y + 1.8), away = float2(0, 1);       // places on the muzzle, and on the nearest jowl
    float high = g.y; if (bull) { g = plane((p - u.headC.xy - float2(u.headF.w, u.headL.w)) / hs, u.headL.xyz, u.headU.xyz); j = float2(abs(g.x) - 4.8, g.y + 1.8); }      // high: for the light, which goes around the head
    bool fore = z.x > -.3;                                                                                  // in front, where the mouth is, and not on the back of the head
    float2 spot = bull ? float2(h.y * 1.107, h.z - .211) : h.yz;                                            // a place on the coat. A bulldog's goes along with its eyes, which are higher
    float lip = max(j.y, 4.8 - length(j));                                                                  // below 0 under the jowls, where the mouth is
    float D = 1e3, wet = 1e3, S = 1e3, contact = 1e3, d = 1e3, sd = 1e3, near = 1e3, T = 0, size = 1, dorsal = 0, skull = 1e3, jaw = 1e3, ball = 1e3; int kind = 0; bool behind = true;
    float4 red = float4(1e3, 0, 0, -1e3), pom = red, roll = red;                                            // the parts of a Santa hat: how far it is to the edge, the light on it, and how near it is
    for (int i = 0; i < n; i++) {
        constant Prim &q = pr[i]; int part = int(q.info.x);
        float2 ba = q.b.xy - q.a.xy, pa = p - q.a.xy, gy = float2(1, 2.1);
        float e = cone(p, q.a.xy, q.b.xy, q.a.w, q.b.w), ds = cone(p * gy, q.sh.xy * gy, q.sh.zw * gy, q.a.w * .85, q.b.w * .85);
        d = smin(d, e, q.up.w); sd = smin(sd, cone(p + float2(0, 3.2), q.a.xy, q.b.xy, q.a.w, q.b.w), q.up.w);
        if (e < near - 1e-3) {                                                                              // where two bones meet, the first one counts
            float t = clamp(dot(pa, ba) / max(dot(ba, ba), 1e-3), 0.0, 1.0), r = mix(q.a.w, q.b.w, t); float2 off = pa - ba * t;
            near = e; kind = part; T = mix(q.info.y, q.info.z, t); away = off; size = r;
            dorsal = dot(float3(off, sqrt(max(r * r - dot(off, off), 0.0))) / r, q.up.xyz);
        }
        bool hat = (part == 10 || part == 11) && q.info.y > 0 && q.info.y < 1.5;      // 2 is the frame of glasses
        if (hat) {                                                                                          // it is round: what is nearer hides the rest
            float t = clamp(dot(pa, ba) / max(dot(ba, ba), 1e-3), 0.0, 1.0), r = mix(q.a.w, q.b.w, t); float2 off = pa - ba * t; float z = e < 2 * aa ? mix(q.a.z, q.b.z, t) + sqrt(max(r * r - dot(off, off), 0.0)) : -1e3;
            float4 m = part == 10 ? red : q.info.y > .9 ? pom : roll; m.x = min(m.x, e); if (z > m.w) { m.y = off.y / r; m.w = z; } if (part == 10) red = m; else if (q.info.y > .9) pom = m; else roll = m;
        }
        if (part < 15 || (part > 18 && part < 22)) { S = smin(S, ds, 6); if (part == 7) contact = min(contact, ds); }
        if (i + 1 < n && pr[min(i + 1, n - 1)].info.w == q.info.w) continue;                                // more of the same shape follows
        if (part == 23) part = 12;                                                                          // jowls are the ends of the lips

        if (hat) {                                                                                          // a Santa hat like everybody else's, with no shadow under it. The head inside it is a ball
            float3 snow = float3(.985, .98, .96), mid = u.headC.xyz + (u.headF.xyz * -.2 + u.headU.xyz * q.info.z) * hs; float back = smoothstep(.1, -.3, u.headF.z), r = 15.4 * hs, r2 = r + 4 * back * hs, l = length(p - mid.xy);
            float4 head = float4(l - r, 0, 0, mid.z + sqrt(max(r * r - l * l, 0.0))), more = float4(l - r2, 0, 0, mid.z + sqrt(max(r2 * r2 - l * l, 0.0)));      // from behind it hides more of the red, which would show under the brim
            col = mix(col, snow * mix(.9, 1.0, clamp(pom.y + .8, 0.0, 1.0)), cover(pom.x - aa, aa) * past(pom, head, aa));
            col = mix(col, u.acc.rgb * mix(.86, 1.0, clamp(red.y + .7, 0.0, 1.0)), cover(red.x - aa, aa) * past(red, more, aa) * past(red, pom, aa));
            col = mix(col, snow * mix(.9, 1.0, clamp(roll.y + .8, 0.0, 1.0)), cover(roll.x - aa, aa) * past(roll, head, aa) * past(roll + float4(0, 0, 0, mix(-.6, 5.0, back)), red, aa) * past(roll, pom, aa));
            D = min(D, min(red.x, min(pom.x, roll.x)) + W); d = 1e3; sd = 1e3; near = 1e3; continue;
        }
        float w = W, on = 1, bite = 0; float3 c = u.fur2.rgb, edge = ink;
        if (part == 15) col = mix(col, q.info.y > 1 ? float3(.13, .13, .15) : ink, cover(d, aa));          // just a stroke of ink, or a bar of black glasses
        else if (part == 14) {                                                                              // an eye, round from every side
            int mode = int(u.p1.z); float open = u.p1.w, r = q.a.w; if (mode == 0 && open < .25) mode = 2;
            float2 y = normalize(u.headU.xy + float2(0, 1e-4)), x = float2(y.y, -y.x), k = float2(dot(pa, x), dot(pa, y));
            if (mode == 0 || mode == 3) {
                if (bull) k.x /= mix(.66, 1.0, smoothstep(.3, .8, q.up.z));                                // a bulldog's far eye is narrower
                float lid = mode == 0 ? mix(.4, 1.0, open) : 1.0, heavy = mode == 0 ? u.eye.w : 0; float2 b = float2(k.x, k.y / lid); d = (length(b) - r) * mix(lid, 1.0, .5);
                if (heavy > .01) {                                                                          // bored: the lid hangs down, and there is a shade under the eye
                    col = mix(col, col * float3(.62, .52, .44), cover(length(k + float2(0, r * .5)) - r * .98, 1.5) * smoothstep(.1, .4, heavy) * .8); d = max(d, k.y - r * (1.25 - 2.2 * heavy));
                }
                col = mix(mix(col, ink, cover(d - W, aa)), u.eye.rgb, cover(d, aa));
                if (mode == 0) {
                    b -= float2(dot(u.headF.xy, x), dot(u.headF.xy, y)) * r * .3 + float2(u.pupil.w * .34, .12 * heavy) * r;
                    col = mix(col, u.pupil.rgb, cover(max(length(b) - r * u.p3.y * (1 - .35 * heavy), d), aa));
                    col = mix(col, float3(1, 1, 1), cover(max(length(b - float2(-.26, .30) * r * (1 - .9 * heavy)) - r * (.2 - .1 * heavy), d), aa));
                    if (heavy > .01) { float y0 = r * (1.25 - 2.2 * heavy); col = mix(col, ink, cover(seg(k, float2(-r * 1.22, y0), float2(r * 1.22, y0)) - W * .62, aa) * smoothstep(.1, .3, heavy)); }
                } else {
                    float a = atan2(k.y, k.x) / 6.28318, sp = abs(fract(length(k) / r * 1.9 - a - u.view.w * 1.5) - .5) * 2;
                    col = mix(col, ink, cover(d, aa) * smoothstep(.45, .65, sp));
                }
                D = min(D, d); ball = min(ball, d);
            } else {
                float2 b = float2(k.x / max(.55, abs(q.up.z)), (mode == 1 ? k.y : -k.y) + r * .45);         // a smile, or fast asleep
                col = mix(col, ink, cover(arc(b, 1.15, r) - W * .55, aa));
            }
        } else if (part == 18) {                                                                            // one side of a pair of glasses, on an eye
            float2 x = q.b.xy - q.a.xy; bool dark = q.info.z > 0; float3 k = onLens(pa, x, q.up.xy, dark); float rim = abs(k.z + q.a.w) - q.a.w; d = k.z;
            col = lens(col, k.xy, dark, cover(d, aa), aa / length(x));
            col = mix(col, q.info.y > 0 ? float3(.13, .13, .15) : u.acc.rgb, cover(rim, aa)); D = min(D, d + W);
        } else if (part == 22) {                                                                            // a straw, which ends under the lip
            d = max(d, dot(pa, q.up.xy)); col = mix(col, straw(d, q.info.y, aa), cover(d, aa) * cover(lip * hs + W * .4, aa)); D = min(D, d + W);
        } else if (part == 16) {                                                                            // the nose, with a shine on it
            float2 y = normalize(u.headU.xy + float2(0, 1e-4)), k = p - (q.a.xy + q.b.xy) * .5; k = float2(dot(k, float2(y.y, -y.x)), dot(k, y)) / hs;
            col = mix(col, ink * .75, cover(d, aa)); col = mix(col, float3(.45, .37, .33), cover((length((k - float2(0, 2.1)) / float2(1.9, .6)) - 1) * .6, ga * 1.5) * .6); D = min(D, d);
        } else {
            if (part == 19) {                                                                               // a paper hat ends in a gentle curve
                float2 v = normalize(ba), k = float2(dot(pa, float2(v.y, -v.x)), dot(pa, v)); float cut = -k.y - q.a.w * .28 * sqrt(max(0.0, 1 - k.x * k.x / (q.a.w * q.a.w)));
                float r = mix(q.a.w, q.b.w, T), x = clamp(k.x / r, -1.0, 1.0); d = max(d, cut); sd = max(sd, cut - 3.2); float2 e = float2(v.y, -v.x) * x;
                c = paper(u, float3(e, sqrt(1 - x * x)), T, float2(r, length(ba)) / hs, ga);
            } else if (part == 20) c = trim(u.acc.rgb); else if (part == 21) c = ribbon(u, hq, aa / u.headC.w);
            else if (part == 10) c = u.acc.rgb; else if (part == 11) c = float3(.985, .98, .96); else if (part == 13) c = float3(.89, .53, .44); else if (part == 17 || part == 25) c = float3(.80, .91, .96);
            else if (part != 8 && part != 12 && part < 23) c = coat(u, kind, T, dorsal, 1, 1, h.x, spot.x, spot.y, aa);
            if (part >= 3 && part <= 7) { if (behind) c *= float3(.94, .90, .85); else w *= part == 5 ? smoothstep(.2, .5, T) * smoothstep(-.6, -.15, dorsal) : smoothstep(.06, .36, T); }   // near legs run into the body without a line
            float dark = part >= 3 && part <= 7 ? w / W : 1;
            if (bull && part == 2) { skull = d; c *= tone(high); }
            if (part == 24) {                                                                               // a bulldog's mouth is all above its lower lip, and the upper lip is painted over it later. The chin under it is the head, so it has no line
                float q = abs(g.x) / 1.35, v = (fract(q) - .5) * 2, tall = (abs(floor(q) - 4) < .5 ? 1.9 : 1.0) * sqrt(1 - v * v), k = u.p2.x, e = abs(g.x) > 11 || !fore ? -9.0 : (g.y - jawline(g.x, k)) / length(float2(1, .11 * g.x));      // e: how far above the lower lip, which ends at the corners
                c = coat(u, 2, T, dorsal, 1, 1, h.x, spot.x, spot.y, aa) * tone(high) * mix(float3(.965, .915, .885), float3(1, 1, 1), smoothstep(.25, 1.0, length(float2(g.x / 11, (g.y - jawline(0, k)) / 9)) + max(0.0, -2 * z.x)));
                float3 in1 = mix(float3(.36, .10, .09), float3(.74, .36, .33), cover((length(float2(g.x / 5.5, (g.y - jawline(0, k) - .6) / (1.2 + 2.6 * k))) - 1) * 2, ga));      // a tongue lies in it
                in1 = mix(in1, float3(1, .98, .92), cover(max(e - .3 - tall, abs(g.x) - 8), ga));                        // small teeth stand on the lower lip
                d = max(max(d, skull), (g.y - .8) * hs); w = 0; dark = 0; jaw = d; c = mix(mix(c, in1, cover(-e, ga)), ink * .8, cover(abs(e) - W / hs * .55, ga));
            }
            if (part == 2 && !bull) w *= 1 - smoothstep(1.0, 3.0, -D) * smoothstep(.0, .3, -hq.y) * (1 - smoothstep(.25, .62, abs(hq.x)));                 // and so does the chin
            if (part == 2 && h.x > 0) {                                                                     // brows and a wrinkle
                float fa = aa / u.headC.w * 1.2; float2 b = float2(abs(spot.x), spot.y + (bull ? .05 : 0));
                float m = arc(b - float2(.56, .37), .85, .17); if (u.p2.y < 0) { b = float2(abs(h.y), spot.y + (bull ? .14 : 0)) - float2(.36, .52); m = min(m, arc(float2(dot(b, float2(.42, .91)), dot(b, float2(-.91, .42))), .42, .36)); }
                c = mix(c, c * float3(.68, .62, .52), cover(m - .024, fa) * smoothstep(.1, .3, h.x));
                if (u.p2.y >= 0) c = spin(u, c, spot.x, spot.y + (bull ? .17 : 0), fa);
            }
            if (part == 12) {
                float k = u.p2.x, l = W / hs * .46;
                if (bull) {                                                                                 // the cheeks belong to the head: they have its coat, and there is a line only where they hang over the mouth or an eye. It fades out on the way around them
                    float2 down = u.headC.xy + (u.headF.xy * 7.8 - u.headU.xy * 14) * hs - (p - away);      // from here to the chin
                    float over = max(cover(jaw - W * .4, W), cover(ball - W * .5, aa)), side = smoothstep(-.05, .6, dot(away, down) / max(length(away) * length(down), 1e-3));
                    c = coat(u, 2, T, dorsal, 1, 1, h.x, spot.x, spot.y, aa) * tone(high); w *= over * side; dark = cover(jaw, W) * side * (1 - cover(wet - V, aa));
                } else c *= mix(.88, 1.06, smoothstep(-9.0, 8.0, g.y));
                if (!bull) c = mix(c, c * float3(.84, .84, .84), cover(lip, ga) * smoothstep(1.0, -4.0, j.y));
                if (k > .03 && !bull) c = mix(c, float3(.36, .12, .10), cover(max(lip, (length((g + float2(0, 2)) / float2(8, 2 + 7 * k)) - 1) * 3), ga));
                float2 b = float2(j.x * .985 + j.y * .17, j.y * .985 - j.x * .17);
                float heavy = smoothstep(.2, .45, u.eye.w); float2 m = float2(g.x - 1.2, g.y + 6.4);        // the corners of the mouth, or a pout
                if (bull) {                                                                                 // the lips of a bulldog end where its jowls do. Small teeth hang from them into the mouth
                    float q = abs(g.x) / 1.35, v = (fract(q) - .5) * 2, big = (abs(floor(q) - 2) < .5 ? 2.2 : 1.1) * smoothstep(.1, .35, k); b = float2(0, 1e3); heavy = 0;
                    bite = cover(max((d - w) / hs - big * sqrt(1 - v * v), max(max(abs(g.x) - 7.5, g.y + 1), jawline(g.x, k) - g.y)), ga) * (fore ? smoothstep(.1, .3, k) : 0.0);
                }
                c = mix(c, ink, cover(min(arc(float2(b.x, -b.y), 1.72, 4.8), seg(g, float2(0, bull ? 5 : 4), float2(0, -1.8))) - l, ga) * (1 - heavy));
                c = mix(c, ink, cover(min(min(arc(m, 1.25, 3), arc(m - float2(3.4, 1.4), 1.5, 1.3)), seg(g, float2(0, 4), float2(.6, -1.6))) - l, ga) * heavy);
                c = mix(c, ink, cover(min(length(j - float2(.2, 3.4)), length(j - float2(2.6, 2.6))) - .5, ga) * smoothstep(.3, .5, z.x));
            }
            if (part == 13) { w *= .8; on = bull ? 1.0 : cover(lip * hs + W * .4, aa); c = mix(c, ink, cover(max(abs(g.x) - .3, (T - .5) * 5), ga)); }
            if (part == 17 || part == 25) {                                                                 // drool: a thin blue line, and a shine on the drop
                w = V; dark = 0; edge = float3(.29, .47, .58); wet = min(wet, d);
                if (bull) {                                                                                 // like glass: what is behind it shows through, paper where there is no dog, and a long shine runs down its left side
                    float2 m = away / size; c = mix(mix(u.outline.rgb, col, cover(D - W, aa)) * float3(.80, .89, .93), float3(.82, .92, .98), .85 - .3 * smoothstep(-.2, 1.0, m.x));
                    c = mix(c, float3(1, 1, 1), cover((abs(m.x + .35) - .25) * size, aa) * smoothstep(.4, 1.2, size * s));
                } else { on = cover(lip * hs + W * .4, aa); c = mix(c, float3(1, 1, 1), cover(length(p - q.b.xy - float2(-.3, .3) * q.b.w) - q.b.w * .32, aa)); }
            }
            bool worn = part == 10 || part == 11 || (part > 18 && part < 22), coated = part <= 9 || part == 12 || part == 24 || worn;
            if (worn) { c *= mix(.86, 1.0, clamp(away.y / size + .7, 0.0, 1.0)); dark = 0; }                 // what it wears has the same light on it as on everybody else, and no shadow under it
            if (bull && part == 12) w *= cover(skull + W, W); else if (coated) { w *= .42; edge = c * .8; }          // no ink around the coat and the clothes: just a thin crease where it lies on something else. The lips of a bulldog keep theirs
            col = mix(col, col * dim, cover(sd - w, 1.0) * on * dark);                      // its shadow on what is behind it
            col = mix(mix(col, float3(1, .99, .95), bite), edge, cover(d - w, aa) * smoothstep(.3, .9, w * s) * on);
            col = mix(col, c, cover(d, aa) * on);
            if (part != 17 && part != 25) D = min(D, coated ? d + W : d); if (part <= 1) behind = false;
        }
        d = 1e3; sd = 1e3; near = 1e3;
    }
    float ow = W + u.p1.y, inside = cover(min(D - W, wet - V), aa), rim = cover(min(D - ow, wet - V - u.p1.y * .5), aa);     // a narrower edge around drool
    float shadow = u.p3.x * (.85 * smoothstep(9.0, -12.0, S) + .75 * smoothstep(8.0, -5.0, contact)), halo = .10 * smoothstep(ow + 3.5, ow, D);
    float4 c = float4(0, 0, 0, max(shadow, halo));
    c = c * (1 - rim) + float4(u.outline.rgb, 1) * rim;
    return c * (1 - inside) + float4(col, 1) * inside;
}
// A coat with a pattern has hard edges, so pixels where the colour changes are drawn from four samples.
fragment float4 pug(V in [[stage_in]], constant U &u [[buffer(0)]], constant Prim *pr [[buffer(1)]]) {
    float4 c = inked(in.pos.xy, u, pr); float3 e = fwidth(c.rgb);
    if (u.p1.x < 1 || max(e.x, max(e.y, e.z)) < .06) return c;
    c = float4(0, 0, 0, 0); for (int k = 0; k < 4; k++) c += inked(in.pos.xy + float2((k < 2 ? -.125 : -1.375) + k * .5, k * .25 - .375), u, pr);
    return c * .25;
}

// ---- The pug with folds. It is as round as the cat: every part is a few bones that melt together, and whole parts lie over each other in the order of the rig, with a soft line between them.
// info.w holds the number of the part (0 body, 1 to 4 legs, 5 head, 6 and 7 ears, 8 tail, 9 snout), and behind the point its layer. On everything else it is just the layer.

static float4 folded(float2 at, constant U &u, constant Prim *pr) {
    float s = u.view.x, aa = 1.3 / s, V = clamp(1.25 / s, 1.55, 2.6) * .5, R = u.headC.w, na = aa / R; int n = int(u.view.z);
    float2 p = float2(at.x, u.view.y - at.y) / s, hq = (p - u.headC.xy) / R;
    float3 vF = u.headF.xyz, vL = u.headL.xyz, vU = u.headU.xyz, mask = u.fur2.rgb * float3(.66, .64, .67), dk = mask * .38;
    float2 m = hq - vF.xy * 1.10; float turn = vL.x * vU.y - vL.y * vU.x; turn = turn < 0 ? min(turn, -.3) : max(turn, .3); m = float2(m.x * vU.y - m.y * vU.x, vL.x * m.y - vL.y * m.x) / turn;      // a place on the front of the snout: to the left, and up
    float lip = vF.z > -.1 ? (m.y + .38 + 4 * m.x * m.x) / sqrt(1 + 64 * m.x * m.x) : 1e3;                  // below 0 under the lips, between the cheeks

    float gd[10], gz[10], gl[10], gt[10], gm[10], wt2[10]; int gw[10]; for (int a0 = 0; a0 < 10; a0++) { gd[a0] = gm[a0] = 1e3; gz[a0] = gl[a0] = -1e4; gt[a0] = 1; wt2[a0] = 0; gw[a0] = 0; }
    float D = 1e3, S = 1e3, contact = 1e3, nearest = 1e3, wt = 0, worn = -1e4, wornZ = -1e4, wornT = 0, wet = 1e3, wetL = 0, lick = 1e3, lickT = 0, lens0 = -1e4, knot = 1e3, bar = 1e3, barL = -1e4; int win = 0, wornI = -1, drop = 0;
    float3 glass = float3(0, 0, 1e3); float2 rim = float2(0, 0), sip = float2(1e3, 1); bool dark = false, plain = false;
    for (int i = 0; i < n; i++) {
        Prim q = pr[i]; int part = int(q.info.x);
        if (part == 18) {                                                       // one side of a pair of glasses
            bool k = q.info.z > 0; float3 g = onLens(p - q.a.xy, q.b.xy - q.a.xy, q.up.xy, k); D = min(D, k ? g.z : abs(g.z + q.a.w) - q.a.w);
            if (g.z < aa + 1 && q.info.w > lens0) { glass = g; lens0 = q.info.w; rim = float2(q.a.w, q.info.y); dark = k; }
            continue;
        }
        if (part == 22) { sip = float2(max(max(cone(p, q.a.xy, q.b.xy, q.a.w, q.b.w), dot(p - q.a.xy, q.up.xy)), vF.z > -.1 ? lip * R : -1e3), q.info.y); D = min(D, sip.x); continue; }      // a straw, which ends under the lip
        float2 ba = q.b.xy - q.a.xy; float d = cone(p, q.a.xy, q.b.xy, q.a.w, q.b.w), t = clamp(dot(p - q.a.xy, ba) / max(dot(ba, ba), 1e-3), 0.0, 1.0);
        if (part == 17) { wet = smin(wet, d, q.up.w); wetL = q.info.w; drop = i; continue; }
        if (part == 13) { lick = max(d, lip * R); lickT = t; D = min(D, lick); continue; }
        if (q.info.y > 1.5) { if (d < aa && q.info.w > barL || barL < -9e3 && d < bar) { bar = d; if (d < aa) barL = q.info.w; plain = part == 10; } D = min(D, d); continue; }      // the frame of glasses
        D = smin(D, d, q.up.w); float r = mix(q.a.w, q.b.w, t); float2 off = p - mix(q.a.xy, q.b.xy, t); float z = d < 0 ? mix(q.a.z, q.b.z, t) + sqrt(max(r * r - dot(off, off), 0.0)) : -1e4;
        if (d < nearest) { nearest = d; win = i; wt = t; } if (part == 21 && q.info.w > 22.5) knot = d;
        if (part < 10 || part == 12) {
            int g = int(q.info.w); gl[g] = max(gl[g], fract(q.info.w) * 64 - 20);
            if (d < 0 ? z > gz[g] : gz[g] < -9e3 && d < gm[g]) { gz[g] = z; gw[g] = i; wt2[g] = t; }
            if (d < gm[g]) { gm[g] = d; gt[g] = part == 3 || part == 5 ? smoothstep(.02, .22, mix(q.info.y, q.info.z, t)) : 1; }      // a leg runs into the body without a line
            gd[g] = smin(gd[g], d, part == 12 ? 1.2 : 2);
        } else if (d < 0 && (q.info.w > worn + .01 || q.info.w > worn - .01 && z > wornZ)) { worn = q.info.w; wornZ = z; wornI = i; wornT = t; }
        float2 gy = float2(1, 2.1); float ds = cone(p * gy, q.sh.xy * gy, q.sh.zw * gy, q.a.w * .85, q.b.w * .85); S = smin(S, ds, 6); if (part == 7) contact = min(contact, ds);      // the shadow lies on the ground
    }
    float top = -1e4; for (int g1 = 0; g1 < 10; g1++) if (gd[g1] < 0 && gl[g1] > top) { top = gl[g1]; win = gw[g1]; wt = wt2[g1]; }
    if (wornI >= 0 && worn > top && (gd[5] > 0 || wornZ > gz[5] || pr[wornI].info.x == 21)) { win = wornI; wt = wornT; top = worn; }      // a hat goes around the head, and the big bow lies on it
    Prim w = pr[win]; int part = int(w.info.x); bool fur = part < 10 || part == 12;
    float2 o2 = p - mix(w.a.xy, w.b.xy, wt); float r2 = max(mix(w.a.w, w.b.w, wt), .1), T = mix(w.info.y, w.info.z, wt); float3 nrm = float3(o2, sqrt(max(r2 * r2 - dot(o2, o2), 0.0))) / r2;
    float hh = 1 - dot(hq, hq); float3 hv = float3(hq, sqrt(max(hh, 0.0))); float f = dot(hv, vF), l = dot(hv, vL), uu = dot(hv, vU);

    float3 col;
    if (fur) col = part == 8 ? u.fur2.rgb : part == 12 ? mask : coat(u, part, T, dot(nrm, w.up.xyz), 1, hh, f, l, uu, aa);
    else col = (part == 10 ? u.acc.rgb : part == 19 ? paper(u, nrm, T, float2(r2, length(w.b.xy - w.a.xy)) / R * 19, na * 19) : part == 20 ? trim(u.acc.rgb) : part == 21 ? ribbon(u, hq, na) : float3(.985, .98, .96)) * mix(.86, 1.0, clamp(nrm.y + .7, 0.0, 1.0));
    if (part == 21) col *= 1 - .2 * cover(abs(knot - .5) - .5, aa);              // a crease around its knot
    col *= mix(float3(.945, .925, .90), float3(1, 1, 1), smoothstep(-3.0, -.6, hq.y));      // gently darker towards the ground

    float beside = 0, lined = 0; float3 crease = u.fur.rgb * .8;
    if (fur) {                                                                  // the lines where one part lies on another. An ear and the snout have darker ones
        int own = int(w.info.w); float under = 0; float3 lc = own == 6 || own == 7 || own == 9 ? u.fur2.rgb * .8 : crease;
        for (int g2 = 0; g2 < 10; g2++) if (g2 != own) {
            if (gl[g2] > gl[own]) { float v = cover(gd[g2] - 1, aa) * (g2 == 9 && vF.z < 0 ? 0 : gt[g2]); if (v > lined) { lined = v; lc = g2 == 9 || g2 == 6 || g2 == 7 ? u.fur2.rgb * .8 : crease; } if (g2 == 9) beside = v; }
            else if (gd[g2] < 0) under = 1;
        }
        lined = max(lined, under * gt[own] * clamp(1 + gd[own] / aa, 0.0, 1.0)); col = mix(col, lc, lined);
    }
    if (part == 2 && hh > 0 && f > 0) {
        if (u.p2.y < 0) {                                                       // folds on the forehead
            float2 a = float2(abs(l), uu), b = a - float2(.44, .30); b = float2(b.x * .97 + b.y * .24, b.y * .97 - b.x * .24);
            float k = min(min(min(arc(b, .85, .31), arc(b, .55, .43)), min(arc(float2(a.y - .62, .30 - a.x), .75, .225), arc(a, .75, .30))), min(min(arc(b, .36, .55), arc(a, .50, .40)), seg(a, float2(0, .52), float2(0, .74))));
            col = mix(col, crease, cover(k - .019, na * 1.3) * (1 - lined) * smoothstep(.15, .40, f));
        } else col = spin(u, col, l, uu, na * 1.2);
    }
    if (part == 2) for (int ei = -1; ei <= 1; ei += 2) {               // brown eyes without white, in a dark patch
        float seen = vF.z * .80 + vL.z * ei * .55; if (seen < .02) continue;
        float es = .225 * u.p2.w * smoothstep(0.0, .2, seen) * smoothstep(-.6, -.3, vF.z), fw = na / max(es, 1e-3) * 1.1; if (es < .01) continue; float2 y = normalize(vU.xy + float2(0, 1e-4)), x = float2(y.y, -y.x), k = (hq - spot(u, .53, ei * .60, .09)) / es;
        float2 e = float2(dot(k, x) / mix(.72, 1.0, smoothstep(.1, .8, seen)), dot(k, y)); float side = clamp(dot(vL.xy * ei, x) * 1.6, -1.0, 1.0);      // `side` points away from the nose
        float2 d1 = float2(e.x * side, -e.y), c0 = hq - spot(u, .72, ei * .30, -.50), d2 = float2(dot(c0, y) + .17, dot(c0, x) * (side < 0 ? -1 : 1)); d1 = float2(d1.x * .80 - d1.y * .60, d1.y * .80 + d1.x * .60);
        col = mix(col, crease, cover(min(min(arc(d1, .62, 1.78), arc(d1, .40, 2.12)) * es, arc(d2, .36, .50)) - .019, na * 1.3) * (1 - lined) * smoothstep(.25, .55, seen));      // folds under the eye, and down the cheek
        if (u.headU.w > 0) continue;                                            // dark glasses hide the eyes
        int mode = int(u.p1.z); float open = u.p1.w, heavy = u.eye.w; if (mode == 0 && open < .25) mode = 2;
        float2 b = (e - float2(.13 * side, -.10)) / float2(1.36, 1.30); b.y += .14 * b.x * side; col = mix(col, mask, cover(length(b) - 1, fw / 1.3));
        if (mode == 0) {
            float2 g = float2(e.x, e.y / mix(.4, 1.0, open)), h = g - float2(.30 * u.pupil.w, .12) * heavy; float lid = max(length(g) - 1, g.y - (.93 - .20 * e.x * side - 1.5 * heavy));      // a lid hangs over it when it is bored
            col = mix(col, u.pupil.rgb, cover(lid, fw)); col = mix(col, u.eye.rgb, cover(max(length(h) - .95, lid), fw)); col = mix(col, u.pupil.rgb, cover(max(length(h) - 1.05 * min(u.p3.y, .82), lid), fw));
            col = mix(col, float3(1, 1, 1), max(cover(max(length(h - float2(-.26, .30)) - .22, lid), fw), cover(max(length(h - float2(.26, -.28)) - .10, lid), fw) * .7));
        } else if (mode == 3) { float r = length(e), sp = abs(fract(r * 2.1 - atan2(e.y, e.x) / 6.28318 * ei - u.view.w * 1.5) - .5) * 2; col = mix(col, u.fur.rgb, cover(r - 1.05, fw) * smoothstep(.35, .6, sp)); }
        else col = mix(col, u.fur.rgb, cover(arc(float2(e.x, (mode == 1 ? e.y : -e.y) + .35), 1.15, .82) - .13, fw));
    }
    col = mix(col, mask * .8, beside);                                         // the snout is in front of the eyes
    if (part == 12 && vF.z > -.1) {                                             // the cheeks part under the nose and hang down on both sides of the chin
        float k = u.p2.x; if (k > .03) { float hole = max(lip, (-.38 - .40 * k + 3 * m.x * m.x - m.y) / sqrt(1 + 36 * m.x * m.x)); col = mix(mix(col, float3(.36, .12, .10), cover(hole, na)), dk, cover(abs(hole) - .015, na)); }
        float ln = seg(hq, spot(u, 1.10, 0, -.12), spot(u, 1.10, 0, -.38));
        for (int i = -1; i <= 1; i += 2) if (vF.z * .8 + vL.z * i * .6 > -.1) {
            float2 a1 = spot(u, 1.10, 0, -.38), a2 = spot(u, 1.09, i * .10, -.42), a3 = spot(u, 1.06, i * .19, -.50), a4 = spot(u, 1.02, i * .26, -.60), a5 = spot(u, .98, i * .29, -.72);
            ln = min(ln, min(min(seg(hq, a1, a2), seg(hq, a2, a3)), min(seg(hq, a3, a4), seg(hq, a4, a5))));
        }
        col = mix(col, dk, cover(ln - .022, na));
    }
    if (lens0 > top) { col = lens(col, glass.xy, dark, cover(glass.z, aa), na * 3); col = mix(col, rim.y > 0 ? float3(.13, .13, .15) : u.acc.rgb, cover(abs(glass.z + rim.x) - rim.x, aa)); }
    if (barL > top) col = mix(col, plain ? u.acc.rgb : float3(.13, .13, .15), cover(bar, aa));
    if (vF.z > -.1) col = mix(mix(col, dk, cover(lick - V, aa) * cover(lip * R, aa)), mix(float3(.89, .53, .44), float3(.72, .36, .32), cover(max(abs(m.x) * R - .35, (lickT - .5) * 5), aa)), cover(lick, aa));      // the tongue
    col = mix(col, straw(sip.x, sip.y, aa), cover(sip.x, aa));
    if (wetL > top) {                                                           // drool: a thin blue line, and a shine on the drop
        float on = vF.z > -.1 ? cover(lip * R, aa) : 1; float4 b = pr[drop].b; wet = max(wet, vF.z > -.1 ? lip * R - V : -1e3);
        col = mix(mix(col, float3(.29, .47, .58), cover(wet - V, aa) * on), mix(float3(.80, .91, .96), float3(1, 1, 1), cover(length(p - b.xy - float2(-.3, .3) * b.w) - b.w * .32, aa)), cover(wet, aa) * on);
    } else if (D < 0) wet = 1e3;
    if (fur && vF.z > -.15) {                                                   // the nose, wide at the top, with a shine on it
        float2 g = hq - spot(u, 1.10, 0, -.06); g = float2(g.x / max(.6, abs(vF.z)), g.y); float2 k = float2(g.x / (.205 + .25 * g.y), g.y / .125);
        col = mix(col, float3(.07, .055, .06), cover((length(k) - 1) * .125, na)); col = mix(col, float3(.44, .40, .40), cover((length((g - float2(-.01, .07)) / float2(.095, .020)) - 1) * .020, na) * .85);
    }

    float ow = u.p1.y, inside = cover(min(D, wet - V), aa), edge = cover(min(D - ow, wet - V - ow * .5), aa);
    float shadow = u.p3.x * (.85 * smoothstep(9.0, -12.0, S) + .75 * smoothstep(8.0, -5.0, contact)), halo = .10 * smoothstep(ow + 3.5, ow, D);
    float4 c = float4(0, 0, 0, max(shadow, halo)); c = c * (1 - edge) + float4(u.outline.rgb, 1) * edge; return c * (1 - inside) + float4(col, 1) * inside;
}
fragment float4 pugFolds(V in [[stage_in]], constant U &u [[buffer(0)]], constant Prim *pr [[buffer(1)]]) {
    float4 c = folded(in.pos.xy, u, pr); float3 e = fwidth(c.rgb);
    if (max(e.x, max(e.y, e.z)) < .06) return c;
    c = float4(0, 0, 0, 0); for (int k = 0; k < 4; k++) c += folded(in.pos.xy + float2(k * .25 - .375, (k == 0 ? .125 : k == 1 ? -.375 : k == 2 ? .375 : -.125)), u, pr);
    return c * .25;
}

// Coat markings have hard edges, so pixels where the colour changes are drawn from four samples.
fragment float4 fs(V in [[stage_in]], constant U &u [[buffer(0)]], constant Prim *pr [[buffer(1)]]) {
    float4 c = shade(in.pos.xy, u, pr); float3 e = fwidth(c.rgb);
    if (max(e.x, max(e.y, e.z)) < .06) return c;
    return (shade(in.pos.xy + float2(-.125, -.375), u, pr) + shade(in.pos.xy + float2(.375, -.125), u, pr) + shade(in.pos.xy + float2(-.375, .125), u, pr) + shade(in.pos.xy + float2(.125, .375), u, pr)) * .25;
}
"""

private let personSource = """
#include <metal_stdlib>
using namespace metal;
// People. They are drawn the way animated films do it: round shapes, soft light from the top left, and no lines around them.
// Every pixel looks for the shape that is nearest to the viewer, and then for everything that keeps the light away from there.
struct Prim { float4 a, b, sh, up, info; };
struct Look { float4 view, headC, headF, headL, headU, bodyC, bodyF, bodyL, bodyU, skin, hair, iris, vest, cloth, sash, gold, edge, eyes, lids, gaze, brows, mouth, lips, extra, ring, ringA, ringB, wheel, wheelA, wheelB, wind; };
struct V { float4 pos [[position]]; };
vertex V vs(uint i [[vertex_id]]) { float2 p = float2((i << 1) & 2, i & 2); V o; o.pos = float4(p * 2 - 1, 0, 1); return o; }

static float cross2(float2 a, float2 b) { return a.x * b.y - a.y * b.x; }
static float sq(float x) { return x * x; }
// smoothstep, but its two edges may also be the other way round.
static float ramp(float a, float b, float x) { float t = clamp((x - a) / (b - a), 0.0, 1.0); return t * t * (3 - 2 * t); }
static float cover(float d, float aa) { return clamp(.5 - d / aa, 0.0, 1.0); }
static float smin(float a, float b, float r) { if (r < .01) return min(a, b); float h = max(1 - abs(a - b) / r, 0.0); return min(a, b) - h * h * h * r / 6; }
static float hash(float2 p) { return fract(sin(dot(p, float2(41.3, 289.1))) * 43758.5); }
static float noise(float2 p) { float2 i = floor(p), f = p - i; f = f * f * (3 - 2 * f); return mix(mix(hash(i), hash(i + float2(1, 0)), f.x), mix(hash(i + float2(0, 1)), hash(i + float2(1, 1)), f.x), f.y); }
static float seg(float2 p, float2 a, float2 b) { p -= a; b -= a; return length(p - b * clamp(dot(p, b) / max(dot(b, b), 1e-4), 0.0, 1.0)); }
// Exact distance to a capsule whose ends have different radii.
static float cone(float2 p, float2 a, float2 b, float ra, float rb) {
    float2 ba = b - a; float l2 = dot(ba, ba), dr = ra - rb;
    if (l2 <= dr * dr + 1e-4) return min(length(p - a) - ra, length(p - b) - rb);
    float l = sqrt(l2); float2 d = ba / l, q = p - a; float2 w = float2(abs(cross2(d, q)), dot(d, q));
    float s = dr / l, c = sqrt(1 - s * s), t = dot(w, float2(-s, c));
    if (t < 0) return length(w) - ra;
    if (t > c * l) return length(w - float2(0, l)) - rb;
    return dot(w, float2(c, s)) - ra;
}
// The nearest place on an ellipse, as the cosine and sine of its angle.
static float2 nearestOn(float2 p, float2 ab) {
    float2 q = abs(p), t = float2(.7071, .7071); float c = ab.x * ab.x - ab.y * ab.y;
    for (int i = 0; i < 3; i++) {
        float2 e = float2(c * t.x * t.x * t.x, -c * t.y * t.y * t.y) / ab, r = ab * t - e, o = q - e;
        t = saturate((o * length(r) / max(length(o), 1e-4) + e) / ab); t /= max(length(t), 1e-4);
    }
    return float2(p.x < 0 ? -t.x : t.x, p.y < 0 ? -t.y : t.y);
}

// Three kinds of shapes: rounded cones, balls that are pressed or stretched (b.w = -1: b, up and what is square to both are half their size), and hoops (b.w = -2: b and up go from the middle to the rim).
// For a place p on the screen: how far it is from the edge (d), and there how near the surface is (z), which way it faces (m), and where it is on the shape (o). Next to a shape its surface goes on behind it, so that two of them can melt together without a step.
static float hit(Prim q, float2 p, thread float &z, thread float3 &m, thread float3 &o, constant Look &k) {
    float2 w = p - q.a.xy; float d; o = float3(0, 0, 0); z = -1e4; m = float3(0, 0, 1);
    float wide = q.b.w > -.5 ? max(q.a.w, q.b.w) : q.b.w < -1.5 ? length(q.b.xyz) + q.a.w : max(max(length(q.b.xyz), length(q.up.xyz)), q.a.w), near = k.edge.w + 5; d = (q.b.w > -.5 ? seg(p, q.a.xy, q.b.xy) : length(w)) - wide; if (d > near) return d;      // too far away to matter
    if (q.b.w > -.5) {
        d = cone(p, q.a.xy, q.b.xy, q.a.w, q.b.w); float3 ba = q.b.xyz - q.a.xyz; float ra = q.a.w, rb = q.b.w, rr = ra - rb, m1 = dot(ba.xy, w);
        if (d >= 0) { o.x = clamp(m1 / max(dot(ba.xy, ba.xy), 1e-3), 0.0, 1.0); w -= ba.xy * o.x; float h = sqrt(d * (d + 2 * mix(ra, rb, o.x))); z = q.a.z + ba.z * o.x - h; m = normalize(float3(w, -h) + float3(1e-5, 0, 0)); return d; }
        float m0 = dot(ba, ba), d2 = m0 - rr * rr, k2 = d2 - ba.z * ba.z;
        if (k2 > 1e-3) {
            float k1 = ba.z * (m1 - rr * ra), k0 = d2 * dot(w, w) - m1 * m1 + 2 * m1 * rr * ra - m0 * ra * ra, h = k1 * k1 - k0 * k2;
            if (h >= 0) { float v = (sqrt(h) + k1) / k2, y = m1 - ra * rr + v * ba.z; if (y > 0 && y < d2) { z = v; m = normalize(d2 * float3(w, v) - ba * y); o.x = y / d2; } }
        }
        if (z < -9e3) {
            float2 e = p - q.b.xy; float h1 = ra * ra - dot(w, w), h2 = rb * rb - dot(e, e);
            if (h1 > 0) { z = sqrt(h1); m = float3(w, z) / ra; }
            if (h2 > 0 && ba.z + sqrt(h2) > z) { z = ba.z + sqrt(h2); m = float3(e, z - ba.z) / rb; o.x = 1; }
        }
        z += q.a.z; return d;
    }
    if (q.b.w > -1.5) {
        float3 X = q.b.xyz, Y = q.up.xyz, Z = normalize(cross(X, Y)) * q.a.w; X /= dot(X, X); Y /= dot(Y, Y); Z /= dot(Z, Z);
        float3 a = float3(dot(w, X.xy), dot(w, Y.xy), dot(w, Z.xy)), b = float3(X.z, Y.z, Z.z); float A = dot(b, b), v = -dot(a, b) / A;
        float3 e = a + b * v; float r2 = dot(e, e), r = max(sqrt(r2), 1e-3); d = r * (r - 1) / max(length(e.x * X.xy + e.y * Y.xy + e.z * Z.xy), 1e-5);
        float h = sqrt(abs(1 - r2) / A) * (r2 < 1 ? 1.0 : -1.0); o = e + b * h; z = q.a.z + v + h; m = normalize(o.x * X + o.y * Y + o.z * Z);
        return d;
    }
    float ea = length(q.b.xy), eb = max(length(q.up.xy), .04 * ea); float2 x = q.b.xy / ea, y = float2(-x.y, x.x); if (dot(y, q.up.xy) < 0) y = -y;
    float2 c = float2(dot(w, x), dot(w, y)), t = nearestOn(c, float2(ea, eb)); c -= t * float2(ea, eb); d = length(c) - q.a.w; float h = sqrt(max(q.a.w * q.a.w - dot(c, c), 0.0));
    z = q.a.z + q.b.z * t.x + q.up.z * t.y + h; m = normalize(float3(x * c.x + y * c.y, h) + float3(0, 0, 1e-4)); o = float3(t, 0); return d;
}

// ---- The face. l: to his left, u: up, both from the middle of the head; the head is about 40 wide and 48 high.

// One eye. e: a place on it, from its middle and in its half widths; x points away from the nose, and `side` is 1 for his left eye.
static float3 eye(float3 col, float2 e, float side, float fw, thread float &clear, constant Look &k) {
    float2 o = e; e.x /= 1.08;                                                      // a flat upper lid, corners that sit high, and a round bottom
    float lid = side > 0 ? k.lids.x : k.lids.y, x2 = min(e.x * e.x, 1.0), arch = sqrt(1 - x2), high = .18 + .52 * sqrt(1 - x2 * mix(1.0, x2, .6)), deep = .18 - .98 * arch, far = length(float2(e.x * .94, (e.y - .18) / (e.y > .18 ? .70 : .98))) - 1;
    float shut = k.lids.w * (.62 * (1 - x2) - .22) - .08, top = mix(shut, high, lid) + k.gaze.w * e.x * .34 * lid, low = mix(deep, shut, max(k.lids.z, ramp(.30, .02, lid)));
    float big = ramp(1.1, 2.6, k.view.x * k.headC.w); float3 dusk = col * float3(.74, .52, .54); col = mix(col, dusk, ramp(.34, .0, far) * mix(.38, .46, big));                                // he never gets enough sleep. On a small picture that would look like glasses
    col = mix(col, col * float3(.68, .46, .52), .60 * ramp(.35, .0, lid) * clamp(k.lids.w * 5, 0.0, 1.0) * ramp(.12, -.25, far) * ramp(-.06, .06, e.y - top));      // the heavy lid of an eye that laughs
    col = mix(col, float3(.36, .20, .18), mix(.10, .72, big) * cover(far - .12 * ramp(.15, -.75, e.y), fw * 1.5) * step(.12, lid) * step(e.y, .3));
    col = mix(col, mix(dusk * mix(1.04, .86, ramp(.2, -.2, e.y - top)), dusk * float3(1.26, 1.63, 1.55), ramp(.02, -.06, e.y - low)), cover(far, fw) * step(.12, lid));      // the lids: the upper one is dark, the lower one is not
    float in1 = cover(max(max(e.y - top, low - e.y), abs(e.x) - 1), fw);
    float2 g = float2(k.gaze.x * side - k.gaze.z, k.gaze.y), c = o - g * float2(.46, .26) + float2(0, .05); float r = length(c) / (.49 * k.eyes.z), q = fw / (.49 * k.eyes.z);
    float3 white = mix(float3(.70, .68, .74), float3(.99, .98, .97), ramp(.0, .55, top - e.y)), iris = mix(k.iris.rgb * .55, k.iris.rgb * 1.55 + .05, ramp(.55, -.75, c.y / (.49 * k.eyes.z)));
    iris = mix(iris, k.iris.rgb * .28, ramp(.72, .98, r)); white = mix(white, iris, cover(r - 1, q)); white = mix(white, float3(.05, .03, .04), cover(r - .52, q));
    float2 b = float2(o.x * side, o.y) - float2(g.x * side * .46, g.y * .26 - .05); white = mix(white, float3(1, 1, 1), max(cover(length(b - float2(-.17, .21)) - .15, fw), .55 * cover(length(b - float2(.18, -.20)) - .08, fw)));
    if (k.eyes.w > .01) { float2 d = float2(o.x * side, o.y + .1); float turn = fract(length(d) * 2.1 - atan2(d.y, d.x) / 6.28318 - k.view.w * 1.4); white = mix(white, mix(float3(.99, .98, .97), float3(.13, .07, .09), cover(abs(turn - .5) - .17, fw * 2.1)), k.eyes.w); }      // a spiral that turns
    col = mix(col, white, in1); clear = max(clear, in1);
    float thick = .075 + .05 * ramp(-.6, 1.0, e.x) + .05 * ramp(.3, .0, lid), over = abs(e.y - top) / sqrt(1 + .5 * x2 * arch) - thick * ramp(1.18, .8, abs(e.x));
    col = mix(col, float3(.10, .05, .06), cover(over, fw) * ramp(1.12, .98, abs(e.x)));
    return mix(col, float3(.35, .17, .17), cover(abs(e.y - low) - .035, fw) * ramp(.95, .75, abs(e.x)) * ramp(.2, .5, lid) * .8);
}
// An eye that stares while his cheeks are full: round above, almost flat below, upright beside the nose and pointed on the other side.
float3 stare(float3 col, float2 e, float side, float fw, thread float &clear, constant Look &k) {
    float y = e.y + .42, x = abs(e.x) / .97, v = abs(y) / (y > 0 ? 1.26 : .64), p = e.x > 0 ? 2.0 : (y > 0 ? 2.5 : 3.0), q = e.x > 0 ? (y > 0 ? 1.65 : 1.8) : 2.0;
    float d = (pow(x + 1e-4, p) + pow(v + 1e-4, q) - 1) / max(length(float2(p * pow(x + 1e-4, p - 1) / .97, q * pow(v + 1e-4, q - 1) / (y > 0 ? 1.26 : .64))), .6);      // how far it is from the rim
    float lid = side > 0 ? k.lids.x : k.lids.y, shut = e.y - mix(-1.15, 1.0, lid); float3 skin = col; col = mix(col, col * float3(.84, .62, .60), .50 * ramp(.32, .0, d));
    float2 g = float2(k.gaze.x * side - k.gaze.z, k.gaze.y) * float2(.46, .26) - float2(0, .05), c = e - g; float s = .49 * k.eyes.z, n = length(c) / s;
    float3 white = mix(float3(.99, .98, .97), float3(.84, .81, .85), ramp(-.30, .0, d) * ramp(-.5, .7, e.y)), iris = mix(mix(k.iris.rgb * .55, k.iris.rgb * 1.6 + .05, ramp(.55, -.75, c.y / s)), k.iris.rgb * .28, ramp(.74, 1.0, n));
    white = mix(white, iris, cover(n - 1, fw / s)); white = mix(white, float3(.05, .03, .04), cover(n - .52, fw / s)); white = mix(white, float3(1, 1, 1), cover(length(float2(c.x * side, c.y) - float2(.17, .07)) - .075, fw));
    float in1 = cover(max(d, shut), fw); col = mix(col, skin * float3(.97, .87, .83), cover(d, fw)); col = mix(col, white, in1); clear = max(clear, in1);
    col = mix(col, float3(.34, .15, .18), cover(abs(shut) - .05, fw) * cover(d, fw) * ramp(.95, .7, lid));
    return mix(col, float3(.34, .15, .18), cover(abs(d) - mix(.022, .058, ramp(-.8, .1, e.y)), fw) * .92 * (y > 0 ? mix(.25, 1.0, lid) : 1.0));
}
// `clear`: where it isn't skin, so that white stays white in the shade.
static float3 face(float3 col, float l, float u, float aa, thread float &clear, constant Look &k) {
    clear = 0;
    float side = l > 0 ? 1 : -1, x = abs(l), full = ramp(.5, 1.0, k.lips.z), pop = max(ramp(.56, .64, k.lips.z), ramp(.45, .55, k.headF.w));      // full: his cheeks are full of air. Then he stares, and his mouth is small and pinched
    col = mix(col, float3(.96, .42, .34), .62 * k.extra.x * ramp(1.0, .05, length(float2(x - 12.8 + 1.6 * full, u + 14.2 + 2.6 * full) / float2(6.4 + .4 * full, 4.8))));      // rosy cheeks
    col = mix(col, float3(.93, .40, .33), .46 * ramp(1.0, .0, length(float2(l, u + 11.8) / float2(3.6, 2.8))));                        // and a rosy nose
    col = mix(col, col * float3(.55, .32, .30), .5 * cover(length(float2(x - 1.15, (u + 13.2) * 1.5)) - .36, aa * 1.6));
    float size = 6.1 * (side > 0 ? k.eyes.x : k.eyes.y), seen = ramp(-.16, .10, k.headF.z * .906 + k.headL.z * .423 * side); if (seen > .01) { float2 e = float2(x - 8.7 - .3 * full, u + 7.2) / size; float3 skin = col; float rest = clear; if (pop < .99) col = eye(skin, e, side, aa / size, clear, k); if (pop > .01) col = mix(col, stare(skin, e, side, aa / size, rest, k), pop); col = mix(skin, col, seen); clear = mix(clear, rest, pop) * seen; }      // an eye on the far side doesn't peek around the head

    // Brows
    float t = clamp((x - 8.6) / 5.8, -1.0, 1.0), high = 1.9 + (side > 0 ? k.brows.x : k.brows.y), way = side > 0 ? k.brows.z : k.brows.w, y = high + way * 1.7 * t - 1.15 * t * t;
    float2 b = float2(max(abs(x - 8.6) - 5.8, 0.0), (u - y) / sqrt(1 + sq((way * 1.7 - 2.3 * t) / 5.8))); col = mix(col, float3(.13, .08, .08), .94 * seen * cover(length(b) - mix(.74, .12, ramp(-.3, 1.1, t)) * ramp(-1.3, -.6, t), aa));

    // The mark on his forehead
    float mark = cone(float2(l, u), float2(0, 1.2), float2(.25, 3.9), 1.0, .12); col = mix(col, float3(.80, .08, .07), cover(mark, aa)); col = mix(col, float3(1, .62, .40), cover(abs(length(float2(l - .05, u - 1.3)) - .42) - .13, aa));

    // The mouth: a line, or everything between two lips
    float w = k.mouth.x, grin = clamp(k.lips.x - 2, 0.0, 1.0), m = (l - k.mouth.w * 3) / w, m2 = min(m * m, 1.0), o = k.mouth.z, arc = sqrt(1 - m2 * mix(1.0, m2 * m2, grin)), base = -16.4 - 1.8 * full + 1.5 * grin + k.mouth.y * 1.5 * (m2 - .4) + k.lips.w * 1.5 * m, up = base + .9 * o * arc, down = base - 7.6 * o * arc;
    float in1 = max(max(u - up, down - u), (abs(m) - 1) * w), steep = sqrt(1 + sq(k.mouth.y * 3 * m / w));
    if (k.lips.x > 3.5 && o > .02) {                                                // a friendly smile: round teeth, big in the middle and smaller to the sides, in a dark mouth with pointed corners
        float tall = 7.6 * o * pow(max(1 - m2, 0.0), .8), lack = .38 * ramp(.5, .42, o), v = abs(m), e = 2.6 * v + 1.4 * v * v; up = base; down = base - tall; if (m > 0 && e > 1) e = max(e - lack, 1.0);      // and when he says hello, one is missing
        float n = floor(e), r = (fract(e) - .5) * 2, n2 = floor((l - k.mouth.w * 3) / 2.4 + .5), r2 = (l - k.mouth.w * 3) / 1.2 - n2 * 2, tooth = min(2.3, 4.9 * o) * (1 - .16 * n) * sqrt(max(1 - pow(abs(r), 2.6), 0.0)), low = min(1.35, 2.2 * o) * (1 - .22 * abs(n2)) * sqrt(max(1 - r2 * r2, 0.0));
        float in2 = max(max(u - up, down - u) / sqrt(1 + sq((k.mouth.y * 3 * m + 5 * o * m) / w)), (v - 1) * w), teeth = max(cover(up - u - tooth, aa) * step(.02, tooth) * step(e, 3.9) * step(v, .93), cover(u - down - low, aa) * step(abs(n2), lack > .01 ? 1.0 : 2.0));
        col = mix(col, col * float3(.93, .62, .60), .85 * ramp(.95, .1, abs(u - down + .45)) * ramp(.98, .7, v)); float3 deep = mix(float3(.13, .035, .045), float3(.97, .955, .93) * mix(.78, 1.0, ramp(.0, 1.1, up - u)), teeth);
        col = mix(col, deep, cover(in2, aa)); col = mix(col, float3(.45, .16, .14), .75 * cover(abs(u - up) - .14, aa) * ramp(1.03, .97, v)); clear = max(clear, cover(in2, aa) * teeth);
    } else if (o > .02) {
        float wide = grin * ramp(.55, .85, o);                                      // laughing out loud: short round pegs with gaps, and a big soft tongue
        float3 deep = mix(float3(.30, .05, .06), mix(float3(.52, .12, .12), float3(.38, .08, .09), wide), ramp(-2.0, -7.0, u - up)); deep = mix(deep, mix(mix(float3(.90, .42, .42), float3(.80, .20, .20), grin), float3(.97, .52, .52), wide), cover(length(float2(l - k.mouth.w * 3, (u - down) * 1.3 + .4 - 2.6 * grin + .8 * wide) / float2(w * mix(.62, .42, grin), 3.2 * o + .4 + 1.0 * wide)) * 2 - 2, aa));
        float n = (l - k.mouth.w * 3) / 2.7 + .5, v = abs(fract(n) - .5) * 2, len = k.lips.x > 1.5 ? .5 * (up - down) - .10 : min(2.3, .42 * (up - down) + .3), sharp = mix(mix(4.0, 1.7, grin), 2.8, wide), cut = mix(mix(.22, .5, grin), .62, wide), gap = mix(.95, .84, wide), edge = 1 - cut * pow(v, sharp); len = mix(len, min(len, mix(1.9, 1.35, wide) * arc + .1), grin);      // one tooth beside the other. In his widest grin they are small and pointed
        float teeth = min(1.0, k.lips.x) * cover(max(up - u - len * edge, (v - gap) * 1.35), aa); float v2 = abs(fract(n + .5) - .5) * 2;
        teeth = max(teeth, clamp(k.lips.x - 1, 0.0, 1.0) * cover(max(u - down - len * mix(1.0, .62, wide) * (1 - cut * pow(v2, sharp)), (v2 - gap) * 1.35), aa));
        deep = mix(deep, float3(1, .985, .95) * mix(.80, 1.0, ramp(.0, 1.2, up - u)), teeth); col = mix(col, deep, cover(in1, aa));
        clear = max(clear, cover(in1, aa) * teeth); col = mix(col, float3(.55, .18, .16), cover(abs(in1) - .22, aa) * mix(.9, .6, wide));
    } else col = mix(col, mix(float3(.45, .15, .14), float3(.60, .22, .20), full), cover(max(abs(u - base) / steep - mix(.30, .13, full) * ramp(1.02, .75, abs(m)) - .06, (abs(m) - 1) * w), aa));
    if (full > .01) col = mix(col, col * float3(.80, .56, .52), full * max(.55 * ramp(1.0, .1, length(float2(abs(l - k.mouth.w * 3) - w - .2, u - base + .1) / float2(.9, 1.3))), .24 * ramp(2.8, .0, abs(x - 5.4 - .06 * (u + 17) * (u + 17))) * ramp(4.2, 1.0, abs(u + 17.2))));      // a dimple at each end of it, and the folds where the cheeks begin
    if (k.lips.y > .02) {                                                           // the tongue hangs out
        float2 g = float2(l - k.mouth.w * 3 - .6, u - down); float len = 4.4 * k.lips.y, t = seg(g, float2(0, .8), float2(.3, -len + 2.2)) - 2.5; float3 red = mix(float3(.96, .50, .50), float3(.80, .28, .32), .7 * cover(abs(g.x - .15) - .12, aa) * step(-len + 1.2, g.y));
        col = mix(col, mix(red * .72, red, ramp(.1, -.9, t)), cover(max(t, u - up + .2), aa));
    }
    if (k.extra.y > .02) {                                                          // tears: they stand in his eyes, and big drops run down his cheeks, one after the other
        float wet = k.extra.y, rim = length(float2((x - 8.7) / 1.08, (u + 7.2 - .18 * size) / .98)) / size, d = max(abs(rim - 1) * size - 1.0 * wet, u + 9.6), glint = 9; float2 at = float2(x, u);
        for (int j = 0; j < 2; j++) {
            float go = fract(k.view.w * .75 + j * .5 + side * .13), fat = wet * ramp(1.0, .86, go), run = 1.5 + 9 * go * go; float2 from = float2(9.0 + 3.6 * j, -11.8 + 1.2 * j), to = from + float2(.16 * run, -run);
            d = min(d, cone(at, from, to, .75 * fat, 1.75 * fat) + 1.2 * (1 - fat)); glint = min(glint, length((at - to - float2(-.5, .5)) * float2(1, .7)) - .5 * fat);
        }
        float3 water = mix(float3(.52, .90, .95), float3(.16, .62, .74), ramp(-.75, -.1, d)); water = mix(water, float3(1, 1, 1), cover(glint, aa)); float on = cover(d, aa) * ramp(.02, .3, wet); col = mix(col, water, .88 * on); clear = max(clear, on);
    }
    float2 lip = float2(l - k.mouth.w * 3, u - (down - 1.9)); return mix(col, col * float3(.88, .74, .72), .55 * ramp(1.0, .2, length(lip / float2(w * .55, .8))));      // the shade under his lower lip
}

// ---- What the shapes are made of

constant float3 Key = float3(-.46, .60, .655);
static float3 onHead(float3 at, constant Look &k) { at -= k.headC.xyz; return float3(dot(at, k.headF.xyz), dot(at, k.headL.xyz), dot(at, k.headU.xyz)) / k.headC.w; }
static float3 onBody(float3 at, constant Look &k) { at -= k.bodyC.xyz; return float3(dot(at, k.bodyF.xyz), dot(at, k.bodyL.xyz), dot(at, k.bodyU.xyz)); }
// Below 0 where something is, above 0 where it was cut away: hair is open in front of the face, and the vest in front of the tummy.
static float cut(int part, float3 at, constant Look &k) {
    if (part == 1) {                                                                // hair, cut straight above the eyes
        float3 h = onHead(at, k); float l = abs(h.y), bangs = 4.3 + .004 * l * l + .8 * abs(fract(h.y * .29 + .1) - .5) * hash(float2(floor(h.y * .29 + .1), 5)), side = mix(9.0, -3.5, ramp(.0, -8.0, h.z));
        return smin(bangs - h.z, h.x - side, 6);
    }
    float3 h = onBody(at, k); float open = h.x > 0 ? 2.5 + 9 * (k.bodyC.w - 1) + .020 * (h.z - 13) * (h.z - 13) - abs(h.y) : -1e2;       // the vest: open in front, and wider when his stomach is full, with a round neck and a straight hem
    return max(max(open, -h.z), h.z - 15.5);
}
static float lotus(float2 q, float r, float aa) { float a = atan2(q.x, q.y + r * .45), l = length(q + float2(0, r * .45)); return cover(max(l - r * (.62 + .75 * abs(cos(a * 2.6))) * mix(1.0, .62, ramp(.9, 1.9, abs(a))), .24 * r - l), aa) * step(abs(a), 2.1); }

// One of the two burning wheels: flames all around a glowing rim. k.wind points along the flames, which stay behind when he flies. ring.z: 0 = the wheel stands upright under a foot, 1 = it lies flat, and the flames rise from it like a crown.
// front: 1 = the half in front of him, -1 = the half behind him, with the glow inside. hole: 1 inside the wheel. A white edge there would fill it.
static float4 burn(float2 p, float front, float aa, float4 ring, float4 ringA, float4 ringB, thread float &hole, constant Look &k) {
    hole = 0;
    float2 w = p - ring.xy; float ea = length(ringA.xy), eb = max(length(ringB.xy), .05 * ea), time = k.view.w, tall = mix(11.0, 15.0, ring.z) * ring.w; if (ring.w < .02 || abs(w.x) > ea + 24 || abs(w.y) > ea + 24) return float4(0, 0, 0, 0);
    float2 ax = ringA.xy / ea, ay = ringB.xy / max(length(ringB.xy), 1e-3), q = float2(dot(w, ax), dot(w, ay)), a = q / float2(ea, eb), b = tall * float2(dot(k.wind.xy, ax), dot(k.wind.xy, ay)) / float2(ea, eb);
    float flare = mix(.62 * min(ring.w, 1.5), .22, ring.z), A = dot(b, b) - flare * flare, B = dot(a, b) + flare, C = dot(a, a) - 1; A = A < 0 ? min(A, -.05) : max(A, .05); float root = B * B - A * C, heat = 0;
    if (root > 0) for (int i = -1; i <= 1; i += 2) {                       // a line of sight goes through these flames twice
        float up = (B + sqrt(root) * i) / A; if (up < 0 || up > 1.05) continue; float2 e = (a - b * up) / (1 + flare * up); if ((ringA.z * e.x + ringB.z * e.y) * front < 0) continue;
        float turn = atan2(e.y, e.x) / 6.28318 + ringA.w, most = 0;
        for (int j = 0; j < 3; j++) {                                      // three rows of tongues, each at its own pace
            float m = 7 + 3 * j, x = fract(turn + 2 + sin(up * 5 - time * (8 + j) + j * 2.1) * .010 * up) * m, c = floor(x), v = abs(x - c - .5) * 2, beat = time * (1.9 + .6 * j) + hash(float2(c, j)) * 7;
            most = max(most, (.30 + .70 * hash(float2(c, floor(beat) + j * 31))) * sin(fract(beat) * 3.14159) * (1 - v * v));
        }
        most = (front > 0 ? .55 : 1) * max(most, .18); if (k.extra.z >= 0) most *= mix(.35, 1.5, pow(1 - fract(k.extra.z - turn + ringA.w), 2.5)); heat = max(heat, 1 - up / most);
    }
    float2 n = nearestOn(q, float2(ea, eb)); float rim = length(q - n * float2(ea, eb)), r = length(a); if ((n.x * ringA.z + n.y * ringB.z) * front >= 0) heat = max(heat, 1.15 * ramp(1.9, .3, rim)); hole = ramp(1.02, .90, r);
    float3 c = mix(float3(.89, .17, .03), float3(1, .48, .05), ramp(.06, .30, heat)); c = mix(c, float3(1, .83, .20), ramp(.30, .62, heat)); c = mix(c, float3(1, .98, .80), ramp(.75, 1.2, heat));
    float al = ramp(.0, .12, heat);
    if (front < 0 && r < 1) { float s = noise(float2(atan2(a.y, a.x) * 1.9099 + r * 5 + time * 3, r * 4 - time * 1.5)), g = ramp(.15, 1.0, r) * (.35 + .5 * s); float3 d = mix(float3(1, .42, .05), float3(1, .80, .25), s * r); c = mix(d, c, al); al = al + (1 - al) * g * mix(.5, 1.0, ring.z); }
    return float4(c * al, al);
}
static float4 fire(float2 p, float front, float aa, thread float &hole, constant Look &k) {
    float h1, h2; float4 a = burn(p, front, aa, k.ring, k.ringA, k.ringB, h1, k), b = burn(p, front, aa, k.wheel, k.wheelA, k.wheelB, h2, k); hole = max(h1, h2); return a * (1 - b.a) + b;
}

// reach: the middle of each shape (x, y), and how far away it still matters, squared (z)
static float4 shade(float2 at, constant Look &k, constant Prim *pr, constant float4 *reach) {
    float s = k.view.x, aa = 1.3 / s; float2 p = float2(at.x, k.view.y - at.y) / s; int n = int(k.view.z);
    float D = 1e3, rim0 = 1e3, thin = 0, best = -1e4, gd = 1e3, gz = -1e4, group = -1; float3 N = float3(0, 0, 1), O = float3(0, 0, 0), gn = N, go = O; int win = -1, gi = 0;
    for (int i = 0; i <= n; i++) {
        float4 r = reach[min(i, n - 1)]; float2 w = p - r.xy; if (i < n && dot(w, w) > r.z) continue;       // most shapes are far away from here
        Prim q = pr[min(i, n - 1)];
        if (i == n || q.info.w != group) {                                          // the shape before this one is complete
            D = min(D, gd); rim0 = min(rim0, gd + thin); if (gd < aa * .5 && gz > best) { best = gz; N = gn; O = go; win = gi; }
            if (i == n) break;
            group = q.info.w; gd = 1e3; gz = -1e4; thin = q.info.x == 6 && q.info.y == 12 ? .6 * k.edge.w : 0;      // the thin Huntian Ling has a thin white edge
        }
        float z; float3 m, o; float d = hit(q, p, z, m, o, k), soft = q.up.w; if (d > k.edge.w + 5) continue;
        if (q.info.z > .5) { float3 e = float3(p - m.xy * max(d, 0.0), z); d = max(d, q.info.z > 1.5 ? dot(e - q.b.xyz, normalize(q.b.xyz - q.a.xyz)) : cut(int(q.info.x), e, k)); if (d > aa) { gd = min(gd, d); continue; } }
        gd = smin(gd, d, soft);
        if (gz < -9e3) { gz = z; gn = m; go = o; gi = i; continue; }
        float h = soft < .01 ? 0 : max(1 - abs(z - gz) / soft, 0.0), part = z > gz ? 1 - h * h * .5 : h * h * .5;      // the nearer one, but close to each other they share
        if (z > gz) { gi = i; go = o; }
        gn = mix(gn, m, part); gz = max(gz, z) + h * h * h * soft / 6;
    }

    float3 col = float3(1, 1, 1);
    if (win >= 0) {
        Prim q = pr[win]; int part = int(q.info.x); float kind = q.info.y; float3 P = float3(p, best); if (kind == 3 || kind == 12) N = N * float3(.32, .32, 1) + float3(-.10, .10, 0); N = normalize(float3(N.xy, max(N.z, 0.0)) + float3(0, 0, 1e-3)); float3 h = onHead(P, k), b = onBody(P, k);
        // What keeps the light away: everything that is near, and what stands between here and the lamp
        float open = 1, lit = 1;
        for (int i = 0; i < n; i++) {
            Prim c = pr[i]; if (c.info.w == q.info.w || c.b.w < -1.5) continue;
            float3 v = c.a.xyz - P; float r = c.a.w;
            if (c.b.w > -.5) { float3 ba = c.b.xyz - c.a.xyz; float t = clamp(-dot(v, ba) / max(dot(ba, ba), 1e-3), 0.0, 1.0); v += ba * t; r = mix(c.a.w, c.b.w, t); } else r = c.sh.x;
            float l2 = max(dot(v, v), 1e-3), l = sqrt(l2), f = dot(v, N) / l, e = dot(v, Key), side = sqrt(max(l2 - e * e, 0.0));
            open *= 1 - .7 * clamp(f * .75 + .25, 0.0, 1.0) * min(r * r / l2, 1.0);
            if (e > 0) lit = min(lit, mix(1.0, ramp(r * .5, r * 1.6, side), ramp(0.0, 3.0, e - r * .4) * ramp(60.0, 20.0, e) * ramp(-.5, .1, f)));
        }
        float wrap = clamp((dot(N, Key) + .5) / 1.5, 0.0, 1.0), sun = wrap * mix(.64, 1.0, lit), rim = pow(max(1 - N.z, 0.0), 3.0), light = clamp(.54 * sqrt(open) + .68 * sun, 0.0, 1.15);
        float3 R = reflect(float3(0, 0, -1), N); float shine = max(dot(R, Key), 0.0); float3 dark = float3(.50, .42, .50), glow = float3(0, 0, 0);

        if (part == 0 || part == 7) {                                                // skin: warm where the light ends
            col = k.skin.rgb; float clear = 0; if (part == 7 && h.x > 0) col = face(col, h.y, h.z, aa / k.headC.w, clear, k); else if (kind == 1) col = mix(mix(col, float3(.95, .52, .44), .22), float3(.82, .40, .34), .60 * ramp(.70, .42, length(float2(O.y + .10, O.z * .9))) * step(0.0, O.x)); else if (kind == 2) col = mix(col, float3(.72, .34, .28), .7 * ramp(.62, .80, O.x) * step(.05, O.z) * cover(abs(fract(O.y * 2.4 + .5) - .5) / 2.4 * 3 - .16, aa));
            dark = mix(float3(.78, .54, .48), float3(.80, .78, .86), clear); glow = float3(1, .98, .94) * .10 * pow(shine, 14.0) + float3(.10, .02, .0) * ramp(.0, .5, light) * ramp(1.0, .5, light);
        } else if (part == 1) {                                                      // hair: fine strands, and a band of light across them
            float strand = h.x > 2 ? h.y * 1.5 : atan2(h.y, h.x) * 22, fine = ramp(1.2, 3.5, s * k.headC.w), n1 = mix(.5, noise(float2(strand * 1.3, h.z * .12)), fine);
            float3 T = normalize(k.headU.xyz - N * dot(N, k.headU.xyz) + N * (n1 - .5) * .20), mid = normalize(float3(-.28, .55, 1.1)); float th = dot(T, mid);
            col = k.hair.rgb * mix(.88, 1.22, n1); dark = float3(.62, .60, .70); glow = float3(.34, .36, .44) * pow(max(1 - th * th, 0.0), 14.0) * ramp(.45, .98, dot(N, mid)) * mix(.78, 1.0, n1) * open;
        } else if (part == 2) {                                                      // the vest: red silk with golden trimming and a white lotus
            float e = cut(2, P, k), hem = cover(-e - 1.05, aa); col = mix(k.vest.rgb, k.sash.rgb * float3(1, .97, .85), hem); col = mix(col, float3(.99, .93, .86), b.x > 0 ? lotus(float2(abs(b.y) - 6.1, b.z - 6.6), 1.9, aa) : lotus(float2(b.y, b.z - 7.4), 3.4, aa)); dark = mix(float3(.55, .34, .42), float3(.74, .52, .40), hem); glow = float3(1, .75, .65) * .16 * pow(shine, 9.0);
        } else if (part == 3) {                                                      // trousers, with flames at the lower legs
            float a = atan2(dot(N, k.bodyL.xyz), dot(N, k.bodyF.xyz)), f = abs(fract(a * 1.25 + .2) - .5) * 2, t = kind == 1 ? O.x + .12 * sin(a * 5 + 1) - .52 + .50 * f * f : -1; col = mix(k.cloth.rgb, mix(float3(.95, .42, .10), float3(.80, .12, .08), ramp(.0, .28, t)), cover(-t * 9, aa)); dark = float3(.50, .38, .45); glow = float3(1, .8, .7) * .05 * pow(shine, 5.0);
        } else if (part == 4) { col = k.sash.rgb; dark = float3(.72, .46, .32); glow = float3(1, .95, .7) * .12 * pow(shine, 8.0); }
        else if (part == 5) { col = k.gold.rgb; dark = float3(.48, .30, .16); glow = float3(1, .92, .62) * (.75 * pow(shine, 26.0) + .18 * ramp(.2, .7, R.y)); }
        else if (part == 6) {
            col = float3(.84, .10, .09); dark = float3(.50, .28, .38); glow = float3(1, .7, .6) * .16 * pow(shine, 10.0);
            if (kind == 12) {                                                        // the Huntian Ling: flat cloth. q.up.x and q.up.y say how much of its bright side we see at both ends
                float2 along = normalize(q.b.xy - q.a.xy + float2(1e-4, 0)); float v = clamp(cross2(along, p - q.a.xy) / max(mix(q.a.w, q.b.w, O.x), .3), -1.0, 1.0), turn = mix(q.up.x, q.up.y, O.x);
                col = mix(float3(.38, .02, .05), float3(.93, .15, .14), clamp(turn + .16 * v, 0.0, 1.0)); glow = float3(1, .62, .55) * .22 * ramp(.72, 1.05, turn + .30 * v);
            }
        }
        else {                                                                       // everything that has a colour of its own
            col = q.sh.yzw; dark = float3(.56, .48, .56); if (kind == 0 || kind == 3) glow = float3(1, 1, 1) * .08 * pow(shine, 8.0);
            else if (kind == 1) { dark = float3(.40, .30, .40); glow = float3(1, 1, 1) * (.70 * pow(shine, 40.0) + .16 * ramp(.45, .9, R.y) + .10 * pow(shine, 5.0)); }      // shiny, like candy
            else if (kind == 2) {                                                    // a glass, filled up to q.up.x
                float full = cover((O.x - q.up.x) * 14, .3) * ramp(.02, .07, O.x); col = mix(float3(.84, .92, .96), mix(col * float3(1, .82, .7), col, ramp(.0, .8, O.x)), full); col = mix(col, float3(1, .84, .50), .8 * cover(abs(O.x - q.up.x) * 14 - .35, .3) * step(.1, q.up.x));
                dark = float3(.72, .66, .70); glow = float3(1, 1, 1) * (.55 * ramp(.10, .02, abs(N.x + .55)) + .25 * ramp(.05, .01, abs(N.x - .62)) + .3 * pow(shine, 30.0));
            } else if (kind == 4) { float2 e = O.xy; col = mix(col, col * .62, .7 * cover(abs(e.y) - .07, .08) + .35 * cover(abs(fract((e.x + abs(e.y) * .6) * 3.2) - .5) - .10, .2)); col = mix(col, float3(1, 1, 1), .35 * ramp(.2, 1.0, e.x)); }      // a feather
            else if (kind == 5) col = mix(col, float3(.98, .96, .90), cover(abs(fract(O.x * 2.6 + atan2(dot(N, k.headF.xyz), dot(N, k.headL.xyz)) / 6.28318) - .5) - .13, .06));      // a party hat with a stripe around it
            else if (kind == 6) { col = col * mix(.88, 1.04, noise(P.xy * 1.1 + 40)); dark = float3(.74, .74, .84); }      // fluff
            else if (kind == 7) { dark = float3(.9, .8, .7); glow = float3(1, 1, .9) * .12; }
            else if (kind == 8) { float a = atan2(O.y, O.x) / 6.28318, l = length(O.xy); col = mix(mix(col, float3(1, .93, .72), cover(l - .86, .1)), mix(col, float3(1, .80, .35), .4), cover(l - .74, .08) * cover(.10 - abs(fract(a * 8) - .5) * l, .10)); dark = float3(.8, .66, .5); }      // a slice of orange
            else if (kind == 9) col = mix(col, float3(.90, .16, .14), cover(abs(fract(O.x * 5) - .5) - .25, .08));      // a straw with stripes
            else if (kind == 10) {                                                   // wood: dark lines that wind around it
                float3 along = normalize(q.b.w > -.5 ? q.b.xyz - q.a.xyz : float3(0, 1, 0)), s1 = normalize(cross(along, float3(.1, .2, 1))); float turn = atan2(dot(N, s1), dot(N, cross(along, s1))) / 6.28318, len = dot(P - q.a.xyz, along), v = abs(fract(turn * 9 + len * .05 + .22 * sin(len * .33 + turn * 19)) - .5) * 2;
                col *= mix(.52, 1.16, ramp(.02, .5, v)); dark = float3(.46, .36, .36); glow = float3(1, .9, .7) * .05 * pow(shine, 6.0);
            } else if (kind == 11) {                                                 // rope, and cloth that is wound around something
                float v = abs(fract(q.b.w > -.5 ? O.x * 7 + N.x * .22 : atan2(O.y, O.x) * 3.5 + N.z * .5) - .5) * 2; col *= mix(.60, 1.08, ramp(.0, .55, v)); dark = float3(.54, .44, .42);
            }
        }
        col = col * mix(dark, float3(1.06, 1.04, 1.01), ramp(.08, .98, light)) + glow + rim * .09 * open + float3(1, .42, .08) * .11 * min(k.ring.w, 1.5) * clamp(.35 - N.y, 0.0, 1.0) * ramp(52.0, 4.0, p.y - k.ring.y);
    }

    float hole; float4 f = fire(p, -1, aa, hole, k); float ow = k.edge.w, inside = win < 0 ? 0 : cover(D, aa), edge = cover(rim0 - ow, aa) * (1 - hole);
    float4 c = float4(0, 0, 0, max(k.extra.w * ramp(1.15, .35, length((p - k.wind.zw) / float2(22, 9.5))), .10 * ramp(ow + 3.5, ow, rim0) * (1 - hole)));
    c = c * (1 - edge) + float4(k.edge.rgb, 1) * edge; c = c * (1 - f.a) + f;
    c = c * (1 - inside) + float4(saturate(col), 1) * inside; f = fire(p, 1, aa, hole, k); if (win >= 0 && !(int(pr[win].info.x) == 5 && pr[win].info.y == 1)) f *= 1 - inside;       // a colour brighter than white would turn into another one at a soft edge
    return c * (1 - f.a) + f;
}
fragment float4 fs(V in [[stage_in]], constant Look &k [[buffer(0)]], constant Prim *pr [[buffer(1)]], constant float4 *reach [[buffer(2)]]) {
    float4 c = shade(in.pos.xy, k, pr, reach); float3 e = fwidth(c.rgb);
    if (max(e.x, max(e.y, e.z)) < .06) return c;
    return (shade(in.pos.xy + float2(-.125, -.375), k, pr, reach) + shade(in.pos.xy + float2(.375, -.125), k, pr, reach) + shade(in.pos.xy + float2(-.375, .125), k, pr, reach) + shade(in.pos.xy + float2(.125, .375), k, pr, reach)) * .25;
}
"""

final class Renderer {
    static let shared = Renderer()
    let device: MTLDevice
    private let queue: MTLCommandQueue
    private let pipe: MTLRenderPipelineState, pug: MTLRenderPipelineState, folds: MTLRenderPipelineState, person: MTLRenderPipelineState

    private init() {
        guard let d = MTLCreateSystemDefaultDevice(), let q = d.makeCommandQueue() else { fatalError("Metal is not available on this Mac") }
        device = d; queue = q
        do {
            let lib = try d.makeLibrary(source: shaderSource, options: nil)
            let pd = MTLRenderPipelineDescriptor()
            pd.vertexFunction = lib.makeFunction(name: "vs"); pd.fragmentFunction = lib.makeFunction(name: "fs")
            pd.colorAttachments[0].pixelFormat = .bgra8Unorm
            pipe = try d.makeRenderPipelineState(descriptor: pd)
            pd.fragmentFunction = lib.makeFunction(name: "pug")
            pug = try d.makeRenderPipelineState(descriptor: pd)
            pd.fragmentFunction = lib.makeFunction(name: "pugFolds")
            folds = try d.makeRenderPipelineState(descriptor: pd)
            let people = try d.makeLibrary(source: personSource, options: nil)
            pd.vertexFunction = people.makeFunction(name: "vs"); pd.fragmentFunction = people.makeFunction(name: "fs")
            person = try d.makeRenderPipelineState(descriptor: pd)
        } catch { fatalError("Shader: \(error)") }
    }

    private func encode(_ f: RigFrame, to tex: MTLTexture, scale: Float, offset: V2 = V2()) -> MTLCommandBuffer? {
        guard let cb = queue.makeCommandBuffer() else { return nil }
        let rp = MTLRenderPassDescriptor()
        rp.colorAttachments[0].texture = tex; rp.colorAttachments[0].loadAction = .clear; rp.colorAttachments[0].storeAction = .store
        guard let e = cb.makeRenderCommandEncoder(descriptor: rp) else { return nil }
        if f.person { dress(e, f, scale, Float(tex.height), offset); e.endEncoding(); return cb }
        var u = f.u, prims = f.prims
        u.view.x = scale; u.view.y = Float(tex.height)
        if offset != V2() {
            for i in prims.indices {
                prims[i].a.x -= offset.x; prims[i].a.y -= offset.y; prims[i].b.x -= offset.x; prims[i].b.y -= offset.y
                prims[i].sh -= SIMD4(offset.x, offset.y, offset.x, offset.y)
            }
            u.headC.x -= offset.x; u.headC.y -= offset.y
        }
        e.setRenderPipelineState(u.p3.w > 3 ? folds : u.p3.w > 1 ? pug : pipe)
        e.setFragmentBytes(&u, length: MemoryLayout<Uniforms>.stride, index: 0)
        fill(e, prims)
        e.endEncoding()
        return cb
    }
    /// As many shapes as a person can have, together with a flying pig.
    static let most = 230
    /// Where a shape of a person is in the picture, and the square of how far away it still matters. With this the shader passes over most shapes at once, which makes people a third quicker to draw.
    static func reach(_ q: Prim, _ more: Float) -> SIMD4<Float> {
        let cone = q.b.w > -0.5, mid: SIMD4<Float> = cone ? (q.a + q.b) * 0.5 : q.a, b: Float = simd_length(V3(q.b.x, q.b.y, q.b.z)), up: Float = simd_length(V3(q.up.x, q.up.y, q.up.z))
        let wide: Float = cone ? simd_length(V2(q.b.x - mid.x, q.b.y - mid.y)) + max(q.a.w, q.b.w) : q.b.w < -1.5 ? b + q.a.w : max(b, up, q.a.w)
        return SIMD4(mid.x, mid.y, (wide + more) * (wide + more), 0)
    }
    /// The same for people, who have a drawing program of their own.
    private func dress(_ e: MTLRenderCommandEncoder, _ f: RigFrame, _ scale: Float, _ height: Float, _ offset: V2) {
        var k = f.look, prims = f.prims
        let by = SIMD4<Float>(offset.x, offset.y, 0, 0)
        k.view.x = scale; k.view.y = height; k.view.z = Float(prims.count)
        k.headC -= by; k.bodyC -= by; k.ring -= by; k.wheel -= by; k.wind -= SIMD4(0, 0, offset.x, offset.y)
        for i in prims.indices { prims[i].a -= by; if prims[i].b.w >= 0 { prims[i].b -= by } }      // the second place of a ball or a hoop is a direction
        e.setRenderPipelineState(person)
        e.setFragmentBytes(&k, length: MemoryLayout<Figure>.stride, index: 0)
        let near = prims.map { Renderer.reach($0, k.edge.w + 5) }; e.setFragmentBytes(near, length: MemoryLayout<SIMD4<Float>>.stride * near.count, index: 2)
        fill(e, prims)
    }
    private func fill(_ e: MTLRenderCommandEncoder, _ prims: [Prim]) {
        let buf = device.makeBuffer(bytes: prims, length: MemoryLayout<Prim>.stride * prims.count, options: .storageModeShared)
        e.setFragmentBuffer(buf, offset: 0, index: 1)
        e.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
    }

    func draw(_ f: RigFrame, in layer: CAMetalLayer) {
        guard layer.drawableSize.width > 1, let dr = layer.nextDrawable(),
              let cb = encode(f, to: dr.texture, scale: Float(layer.drawableSize.width) / canvasW) else { return }
        cb.present(dr); cb.commit()
    }

    /// Still picture. `crop` is in canvas units (origin bottom left).
    func image(_ f: RigFrame, crop: CGRect, scale: CGFloat) -> CGImage? {
        let w = Int(crop.width * scale), h = Int(crop.height * scale)
        let td = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: w, height: h, mipmapped: false)
        td.usage = [.renderTarget, .shaderRead]
        td.storageMode = device.hasUnifiedMemory ? .shared : .managed
        guard let tex = device.makeTexture(descriptor: td), let cb = encode(f, to: tex, scale: Float(scale), offset: V2(Float(crop.minX), Float(crop.minY))) else { return nil }
        if td.storageMode == .managed, let b = cb.makeBlitCommandEncoder() { b.synchronize(resource: tex); b.endEncoding() }
        cb.commit(); cb.waitUntilCompleted()
        var data = [UInt8](repeating: 0, count: w * h * 4)
        tex.getBytes(&data, bytesPerRow: w * 4, from: MTLRegionMake2D(0, 0, w, h), mipmapLevel: 0)
        guard let p = CGDataProvider(data: Data(data) as CFData) else { return nil }
        return CGImage(width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: w * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                       bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue), provider: p, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
    }
}
