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
        if (part == 0) m = u.p3.w > 2 ? step(T, .4) * step(-.1, dorsal) : step(.42, sin(T * 6.5 + 1.2) * .7 + dorsal * .75);      // a bulldog has one big patch on its rump
        if (part == 2 && hh > 0) m = step(.0, l * 1.1 + uu * .55 - .28 + .06 * sin(uu * 9));
        if (part == 8) m = side > 0 ? 1 : 0;
        if (part == 9) m = step(.35, T);
        if (part == 5) m = step(T, .3);
        if (u.p3.z == 4 && part == 8) m = 1;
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

static float4 shade(float2 at, constant U &u, constant Prim *pr) {
    float s = u.view.x, aa = 1.3 / s;
    float2 p = float2(at.x, u.view.y - at.y) / s;
    int n = int(u.view.z);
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
        float d = cone(p, q.a.xy, q.b.xy, q.a.w, q.b.w);
        D = smin(D, d, q.up.w);
        float2 ba = q.b.xy - q.a.xy; float t = clamp(dot(p - q.a.xy, ba) / max(dot(ba, ba), 1e-3), 0.0, 1.0);
        float r = mix(q.a.w, q.b.w, t), z = mix(q.a.z, q.b.z, t);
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
        if (u.p3.z == 3 && part == 12) col = u.fur2.rgb;                       // bear muzzle
        if (part == 8 && u.p3.z != 4) {                                        // inside of the ear
            float d = w.info.w > 0 ? dEar : dEar2, low = u.p3.z == 3 ? 1.0 : smoothstep(.12, .5, T);
            col = mix(col, u.inner.rgb, cover(d + 2.9, aa * 2) * smoothstep(.15, .4, vF.z) * low);
        }
    } else if (part == 10) col = u.acc.rgb * mix(.86, 1.0, clamp(nrm.y + .7, 0.0, 1.0));
    else if (part == 11) col = float3(.985, .98, .96) * mix(.9, 1.0, clamp(nrm.y + .8, 0.0, 1.0));
    else if (part > 14) col = (part == 15 ? float3(.13, .13, .15) : part == 19 ? paper(u, nrm, T, float2(mix(w.a.w, w.b.w, wt), length(w.b.xy - w.a.xy)) / u.headC.w * 19, aa / u.headC.w * 19) : part == 20 ? trim(u.acc.rgb) : ribbon(u, (p - u.headC.xy) / u.headC.w, aa / u.headC.w)) * mix(.86, 1.0, clamp(nrm.y + .7, 0.0, 1.0)) * mix(.68, 1.0, smoothstep(.15, .5, nrm.z));
    if (part == 11 && u.p2.z < 5 && u.p3.w == 1) col = float3(.95, .75, .25) * mix(.8, 1.05, clamp(nrm.y + .7, 0.0, 1.0));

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
                col = mix(col, ec, cover(arc, fw));
            }
        }
        float fa = aa / u.headC.w * 1.2;
        if (u.p2.x > .03) {                                                     // open mouth
            float k = u.p2.x; float2 g = float2(l, uu + .42);
            float mth = max(length(g / float2(.20, .30 * k)) - 1, (g.y - .12 * k) / .2) * .2;
            col = mix(col, float3(.66, .13, .18), cover(mth, fa));
            col = mix(col, float3(.95, .50, .52), cover(max(mth, (length((g + float2(0, .22 * k)) / float2(.13, .12)) - 1) * .12), fa));
            float tooth = max(abs(abs(l) - .09) - .035 * clamp((g.y + .02) / (.12 * k) , 0.0, 1.0), -g.y - .02);
            col = mix(col, float3(1), cover(max(tooth, mth), fa) * step(.4, k));
        }
        if (u.p2.y >= 0) {                                                      // loading spinner on the forehead
            col = spin(u, col, l, uu, fa);
        }
    }
    if (glassZ > best) {                                                        // glasses: in front of the head, but behind the snout and the nose
        float worn = snout > 1e2 ? 1 : (part == 12 && u.p3.z == 3) ? 0 : 1 - cover(snout, aa);
        col = lens(col, glass.xy, dark, cover(glass.z, aa) * worn, aa / u.headC.w * 3);
        col = mix(col, u.line.rgb, cover(abs(glass.z) - .8, aa) * worn);
        col = mix(col, rim.y > 0 ? float3(.13, .13, .15) : u.acc.rgb, cover(abs(glass.z + rim.x) - rim.x, aa) * worn);
    }
    col = mix(col, straw(sip.x, sip.y, aa), cover(sip.x, aa));
    if ((u.p2.z > 0 || u.p3.z == 1 || u.p3.z == 4) && isHead && vF.z > -.25) { // nose, sits on the muzzle tip
        float reach = u.p3.z == 1 ? 1.34 : (u.p3.z == 4 ? 1.36 : (u.p3.z == 3 ? 1.12 : .97));
        float2 c = u.headC.xy + (vF.xy * reach - vU.xy * (reach > 1.05 ? .24 : .26)) * u.headC.w;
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

// Bones in the same layer (info.w) are one shape. They arrive in the order they are painted in.
static float4 inked(float2 at, constant U &u, constant Prim *pr) {
    float s = u.view.x, aa = 1.3 / s, W = clamp(1.25 / s, 1.55, 2.6), hs = u.headC.w / 19, ga = aa / hs;     // W: width of the ink, hs: size of the head
    float2 p = float2(at.x, u.view.y - at.y) / s, hq = (p - u.headC.xy) / u.headC.w; int n = int(u.view.z);
    float3 ink = u.fur2.rgb * .42, dim = float3(.88, .79, .69), col = ink;
    bool bull = u.p3.w > 2; float deep = 5.5 + 4.5 * smoothstep(.5, .95, abs(u.headL.z));                                           // the snout is flat in front, and rounder from the side
    float3 h = onto(u, p - u.headC.xy, float3(19.5, 24.7, 22) * hs) * float3(1, 1.3, 1.16), z = onto(u, p - u.headC.xy - float2(u.headF.w, u.headL.w) - u.headF.xy * (6.4 - deep) * hs, float3(deep, bull ? 15.6 : 12.2, 10.6) * hs);
    float2 g = z.yz * float2(13.5, 11.5), j = float2(abs(g.x) - 4.8, g.y + 1.8);                            // places on the muzzle, and on the nearest jowl
    float lip = max(j.y, 4.8 - length(j));                                                                  // below 0 under the jowls, where the mouth is
    float D = 1e3, wet = 1e3, S = 1e3, contact = 1e3, d = 1e3, sd = 1e3, near = 1e3, T = 0, dorsal = 0; int kind = 0; bool behind = true; float4 spit = float4(0, 0, 0, 0);
    for (int i = 0; i < n; i++) {
        constant Prim &q = pr[i]; int part = int(q.info.x);
        float2 ba = q.b.xy - q.a.xy, pa = p - q.a.xy, gy = float2(1, 2.1);
        float e = cone(p, q.a.xy, q.b.xy, q.a.w, q.b.w), ds = cone(p * gy, q.sh.xy * gy, q.sh.zw * gy, q.a.w * .85, q.b.w * .85);
        d = smin(d, e, q.up.w); sd = smin(sd, cone(p + float2(0, 3.2), q.a.xy, q.b.xy, q.a.w, q.b.w), q.up.w);
        if (e < near - 1e-3) {                                                                              // where two bones meet, the first one counts
            float t = clamp(dot(pa, ba) / max(dot(ba, ba), 1e-3), 0.0, 1.0), r = mix(q.a.w, q.b.w, t); float2 off = pa - ba * t;
            near = e; kind = part; T = mix(q.info.y, q.info.z, t);
            dorsal = dot(float3(off, sqrt(max(r * r - dot(off, off), 0.0))) / r, part == 17 ? float3(-.52, .55, .65) : q.up.xyz);      // for drool, how much light it catches
        }
        if (part < 15 || (part > 18 && part < 22)) { S = smin(S, ds, 6); if (part == 7) contact = min(contact, ds); }
        if (i + 1 < n && pr[min(i + 1, n - 1)].info.w == q.info.w) continue;                                // more of the same shape follows

        float w = W, on = 1; float3 c = u.fur2.rgb, edge = ink;
        if (part == 15) col = mix(col, q.info.y > 1 ? float3(.13, .13, .15) : ink, cover(d, aa));          // just a stroke of ink, or a bar of black glasses
        else if (part == 14) {                                                                              // an eye, round from every side
            int mode = int(u.p1.z); float open = u.p1.w, r = q.a.w; if (mode == 0 && open < .25) mode = 2;
            float2 y = normalize(u.headU.xy + float2(0, 1e-4)), x = float2(y.y, -y.x), k = float2(dot(pa, x), dot(pa, y));
            if (mode == 0 || mode == 3) {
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
                D = min(D, d);
            } else {
                float2 b = float2(k.x / max(.55, abs(q.up.z)), (mode == 1 ? k.y : -k.y) + r * .45);         // a smile, or fast asleep
                col = mix(col, ink, cover(arc(b, 1.15, r) - W * .55, aa));
            }
        } else if (part == 18) {                                                                            // one side of a pair of glasses, on an eye
            float2 x = q.b.xy - q.a.xy; bool dark = q.info.z > 0; float3 k = onLens(pa, x, q.up.xy, dark); float rim = abs(k.z + q.a.w) - q.a.w; d = k.z;
            col = mix(col, col * dim, cover(onLens(pa + float2(0, 3.2), x, q.up.xy, dark).z - W, 1.0) * cover(-d, aa));
            col = lens(col, k.xy, dark, cover(d, aa), aa / length(x));
            col = mix(col, ink, cover(rim - W * .7, aa)); col = mix(col, q.info.y > 0 ? float3(.13, .13, .15) : u.acc.rgb, cover(rim, aa)); D = min(D, d);
        } else if (part == 22) {                                                                            // a straw, which ends under the lip
            d = max(d, dot(pa, q.up.xy)); col = mix(col, straw(d, q.info.y, aa), cover(d, aa) * cover(lip * hs + W * .4, aa)); D = min(D, d + W);
        } else if (part == 17 && bull) {                                                                    // a bulldog's drool is clear as water: all you see is its edge, and the light on it
            float edge = smoothstep(-W, -W * .15, d), lit = max(smoothstep(.80, .91, dorsal), .7 * smoothstep(-.15, -.5, dorsal) * smoothstep(-W * .2, -W * .6, d));
            float4 v = float4(mix(mix(float3(.80, .92, .97), float3(.27, .47, .60), edge), float3(1, 1, 1), lit), max(mix(.20, .78, edge), .95 * lit) * cover(d, aa) * cover(lip * hs + W * .4, aa));
            col = mix(col, v.rgb, v.a); spit = spit * (1 - v.a) + float4(v.rgb * v.a, v.a);
        } else if (part == 16) {                                                                            // the nose, with a shine on it
            float2 y = normalize(u.headU.xy + float2(0, 1e-4)), k = p - (q.a.xy + q.b.xy) * .5; k = float2(dot(k, float2(y.y, -y.x)), dot(k, y)) / hs;
            col = mix(col, ink * .75, cover(d, aa)); col = mix(col, float3(.45, .37, .33), cover((length((k - float2(0, 2.1)) / float2(1.9, .6)) - 1) * .6, ga * 1.5) * .6); D = min(D, d);
        } else {
            if (part == 19) {                                                                               // a paper hat ends in a gentle curve
                float2 v = normalize(ba), k = float2(dot(pa, float2(v.y, -v.x)), dot(pa, v)); float cut = -k.y - q.a.w * .28 * sqrt(max(0.0, 1 - k.x * k.x / (q.a.w * q.a.w)));
                float r = mix(q.a.w, q.b.w, T), x = clamp(k.x / r, -1.0, 1.0); d = max(d, cut); sd = max(sd, cut - 3.2); float2 e = float2(v.y, -v.x) * x;
                c = paper(u, float3(e, sqrt(1 - x * x)), T, float2(r, length(ba)) / hs, ga);
            } else if (part == 20) c = trim(u.acc.rgb); else if (part == 21) c = ribbon(u, hq, aa / u.headC.w);
            else if (part == 10) c = u.acc.rgb; else if (part == 11) c = float3(.985, .98, .96); else if (part == 13) c = float3(.89, .53, .44); else if (part == 17) c = float3(.80, .91, .96);
            else if (part != 8 && part != 12) c = coat(u, kind, T, dorsal, 1, 1, h.x, h.y, h.z, aa);
            if (part >= 3 && part <= 7) { if (behind) c *= float3(.94, .90, .85); else w *= part == 5 ? smoothstep(.2, .5, T) * smoothstep(-.6, -.15, dorsal) : smoothstep(.06, .36, T); }   // near legs run into the body without a line
            float dark = part >= 3 && part <= 7 ? w / W : 1;
            if (part == 2) w *= 1 - smoothstep(1.0, 3.0, -D) * smoothstep(.0, .3, -hq.y) * (1 - smoothstep(.25, .62, abs(hq.x)));                 // and so does the chin
            if (part == 2 && h.x > 0) {                                                                     // brows and a wrinkle
                float fa = aa / u.headC.w * 1.2; float2 b = float2(abs(h.y), h.z);
                float m = arc(b - float2(.56, .37), .85, .17); if (u.p2.y < 0) { b -= float2(.36, .52); m = min(m, arc(float2(dot(b, float2(.42, .91)), dot(b, float2(-.91, .42))), .42, .36)); }
                c = mix(c, c * float3(.68, .62, .52), cover(m - .024, fa) * smoothstep(.1, .3, h.x));
                if (u.p2.y >= 0) c = spin(u, c, h.y, h.z, fa);
            }
            if (part == 12) {
                float k = u.p2.x, l = W / hs * .46; if (bull) c = u.fur.rgb;
                c *= mix(.88, 1.06, smoothstep(-9.0, 8.0, g.y)); c = mix(c, c * (bull ? dim : float3(.84, .84, .84)), cover(lip, ga) * smoothstep(1.0, -4.0, j.y));
                if (k > .03) c = mix(c, float3(.36, .12, .10), cover(max(lip, (length((g + float2(0, 2)) / float2(8, 2 + 7 * k)) - 1) * 3), ga));
                float2 b = float2(j.x * .985 + j.y * .17, j.y * .985 - j.x * .17);
                float heavy = smoothstep(.2, .45, u.eye.w); float2 m = float2(g.x - 1.2, g.y + 6.4);        // the corners of the mouth, or a pout
                c = mix(c, ink, cover(min(arc(float2(b.x, -b.y), 1.72, 4.8), seg(g, float2(0, 4), float2(0, -1.8))) - l, ga) * (1 - heavy));
                c = mix(c, ink, cover(min(min(arc(m, 1.25, 3), arc(m - float2(3.4, 1.4), 1.5, 1.3)), seg(g, float2(0, 4), float2(.6, -1.6))) - l, ga) * heavy);
                c = mix(c, ink, cover(min(length(j - float2(.2, 3.4)), length(j - float2(2.6, 2.6))) - .5, ga) * smoothstep(.3, .5, z.x));
                if (bull) {                                                                                 // two teeth of the lower jaw stick out
                    float2 t = float2(abs(abs(g.x) - 5.2), g.y + 6.9 + 5 * k); float fang = max(t.x * .93 + t.y * .37 - 1.45, -t.y);
                    c = mix(mix(c, ink, cover(fang - l * 1.6, ga)), float3(1, 1, .97), cover(fang, ga));
                }
            }
            if (part == 13) { w *= .8; on = cover(lip * hs + W * .4, aa); c = mix(c, ink, cover(max(abs(g.x) - .3, (T - .5) * 5), ga)); }
            if (part == 17) {                                                                               // drool: a thin blue line, and a shine on the drop
                w *= .5; dark = 0; on = cover(lip * hs + W * .4, aa); edge = float3(.29, .47, .58);
                c = mix(c, float3(1, 1, 1), cover(length(p - q.b.xy - float2(-.3, .3) * q.b.w) - q.b.w * .32, aa)); wet = d;
            }
            col = mix(col, col * dim, cover(sd - w, 1.0) * on * dark);                      // its shadow on what is behind it
            col = mix(col, edge, cover(d - w, aa) * smoothstep(.3, .9, w * s) * on);
            col = mix(col, c, cover(d, aa) * on);
            if (part != 17) D = min(D, d); if (part <= 1) behind = false;
        }
        d = 1e3; sd = 1e3; near = 1e3;
    }
    float ow = W + u.p1.y, inside = cover(min(D - W, wet - W * .5), aa), rim = cover(min(D - ow, wet - W * .5 - u.p1.y * .5), aa);     // a narrower edge around drool
    float shadow = u.p3.x * (.85 * smoothstep(9.0, -12.0, S) + .75 * smoothstep(8.0, -5.0, contact)), halo = .10 * smoothstep(ow + 3.5, ow, D);
    float4 c = float4(0, 0, 0, max(shadow, halo));
    c = c * (1 - rim) + float4(u.outline.rgb, 1) * rim; c = c * (1 - spit.a) + spit;
    return c * (1 - inside) + float4(col, 1) * inside;
}
// A coat with a pattern has hard edges, so pixels where the colour changes are drawn from four samples.
fragment float4 pug(V in [[stage_in]], constant U &u [[buffer(0)]], constant Prim *pr [[buffer(1)]]) {
    float4 c = inked(in.pos.xy, u, pr); float3 e = fwidth(c.rgb);
    if (u.p1.x < 1 || max(e.x, max(e.y, e.z)) < .06) return c;
    c = float4(0, 0, 0, 0); for (int k = 0; k < 4; k++) c += inked(in.pos.xy + float2((k < 2 ? -.125 : -1.375) + k * .5, k * .25 - .375), u, pr);
    return c * .25;
}

// Coat markings have hard edges, so pixels where the colour changes are drawn from four samples.
fragment float4 fs(V in [[stage_in]], constant U &u [[buffer(0)]], constant Prim *pr [[buffer(1)]]) {
    float4 c = shade(in.pos.xy, u, pr); float3 e = fwidth(c.rgb);
    if (max(e.x, max(e.y, e.z)) < .06) return c;
    return (shade(in.pos.xy + float2(-.125, -.375), u, pr) + shade(in.pos.xy + float2(.375, -.125), u, pr) + shade(in.pos.xy + float2(-.375, .125), u, pr) + shade(in.pos.xy + float2(.125, .375), u, pr)) * .25;
}
"""

final class Renderer {
    static let shared = Renderer()
    let device: MTLDevice
    private let queue: MTLCommandQueue
    private let pipe: MTLRenderPipelineState, pug: MTLRenderPipelineState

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
        } catch { fatalError("Shader: \(error)") }
    }

    private func encode(_ f: RigFrame, to tex: MTLTexture, scale: Float, offset: V2 = V2()) -> MTLCommandBuffer? {
        guard let cb = queue.makeCommandBuffer() else { return nil }
        let rp = MTLRenderPassDescriptor()
        rp.colorAttachments[0].texture = tex; rp.colorAttachments[0].loadAction = .clear; rp.colorAttachments[0].storeAction = .store
        guard let e = cb.makeRenderCommandEncoder(descriptor: rp) else { return nil }
        var u = f.u, prims = f.prims
        u.view.x = scale; u.view.y = Float(tex.height)
        if offset != V2() {
            for i in prims.indices {
                prims[i].a.x -= offset.x; prims[i].a.y -= offset.y; prims[i].b.x -= offset.x; prims[i].b.y -= offset.y
                prims[i].sh -= SIMD4(offset.x, offset.y, offset.x, offset.y)
            }
            u.headC.x -= offset.x; u.headC.y -= offset.y
        }
        e.setRenderPipelineState(u.p3.w > 1 ? pug : pipe)
        e.setFragmentBytes(&u, length: MemoryLayout<Uniforms>.stride, index: 0)
        let buf = device.makeBuffer(bytes: prims, length: MemoryLayout<Prim>.stride * prims.count, options: .storageModeShared)
        e.setFragmentBuffer(buf, offset: 0, index: 1)
        e.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        e.endEncoding()
        return cb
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
