// The Mac shader, in HLSL.
struct Prim { float4 a, b, sh, up, info; };
struct U { float4 view, headC, headF, headL, headU, fur, fur2, eye, pupil, outline, lineC, inner, acc, p1, p2, p3; };
cbuffer C0 : register(b0) { U u; };
cbuffer C1 : register(b1) { Prim pr[100]; };
float4 vs(uint i : SV_VertexID) : SV_Position { float2 p = float2(i & 2, (i << 1) & 2); return float4(p * 2 - 1, 0, 1); }

float cross2(float2 a, float2 b) { return a.x * b.y - a.y * b.x; }
// Exact distance to a capsule whose ends have different radii.
float cone(float2 p, float2 a, float2 b, float ra, float rb) {
    float2 ba = b - a; float l2 = dot(ba, ba), dr = ra - rb;
    if (l2 <= dr * dr + 1e-4) return min(length(p - a) - ra, length(p - b) - rb);
    float l = sqrt(l2); float2 d = ba / l, q = p - a; float2 w = float2(abs(cross2(d, q)), dot(d, q));
    float s = dr / l, c = sqrt(1 - s * s), k = dot(w, float2(-s, c));
    if (k < 0) return length(w) - ra;
    if (k > c * l) return length(w - float2(0, l)) - rb;
    return dot(w, float2(c, s)) - ra;
}
float smin(float a, float b, float k) { if (k < .01) return min(a, b); float h = max(k - abs(a - b), 0.0) / k; return min(a, b) - h * h * k * .25; }
float cover(float d, float aa) { return clamp(.5 - d / aa, 0.0, 1.0); }
float hash(float2 p) { return frac(sin(dot(p, float2(41.3, 289.1))) * 43758.5); }

// The coat: the main colour, with the second one where the pattern puts it. T runs along a bone, `dorsal` is how far up the back it is,
// and f, l and uu are places on the head.
float3 coat(int part, float T, float dorsal, float side, float hh, float f, float l, float uu) {
    int pat = int(u.p1.x); float3 col = u.fur.rgb; float m = 0;
    if (pat == 1) {
        float wv = .04 * sin(dorsal * 5);
        if (part == 0 || part == 1) { float b = abs(frac((T + (part == 1 ? .1 : 0.0) + wv) * 3.4) - .5) * 2; m = smoothstep(0.0, .12, b - lerp(1.02, .60, clamp(dorsal * .75 + .55, 0.0, 1.0))); }
        else if (part == 9) { float b = abs(frac(T * 5.5) - .5) * 2; m = smoothstep(.0, .15, b - .5); }
        else if (part >= 3 && part <= 6) { float b = abs(frac(T * 4 + .2) - .5) * 2; m = smoothstep(.0, .15, b - .72) * step(.2, T); }
        else if (part == 2 && hh > 0) {
            float a = max(0.0, 1 - smoothstep(.35, .95, uu));
            [unroll] for (int k = -1; k <= 1; k++) { float len = k == 0 ? .30 : .42; m = max(m, (1 - smoothstep(.03, .065, abs(l - k * .2))) * smoothstep(len, len + .08, uu)); }
            if (abs(l) > .72) m = max(m, 1 - smoothstep(.03, .06, min(abs(uu - .02), abs(uu + .24))));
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
        if (part == 0) m = smoothstep(.60, .63, T + .05 * dorsal + .015 * abs(frac(dorsal * 7) - .5));
        if (part == 1) m = 1 - smoothstep(.42, .50, T);
        if (part == 2 && hh > 0 && f > 0) { float2 e = float2(abs(l) - .475, uu + .065); e = float2(e.x * .79 + e.y * .61, e.y * .79 - e.x * .61); float a = atan2(e.x, e.y); m = smoothstep(.0, .07, 1 + .025 * abs(frac(a * 3) - .5) - length(e / float2(.25, .395))); }
    } else if (pat == 4) {
        if (part >= 7 && part <= 9) m = 1;
        if (part == 4 || part == 6) m = smoothstep(.45, 1.0, T);
        if (part == 2 && hh > 0) m = 1 - smoothstep(.45, .95, length(float2(l, uu + .22)) + (f < 0 ? 1.0 : 0.0));
        if (part == 12) m = 1;
    } else if (pat == 5) {
        float2 g = part == 2 ? float2(l, uu) * 2.6 + 7 : float2(T * 4 + part * 3.1, dorsal * 2.1 + 9);
        float2 c = floor(g), o = frac(g) - .5; float r = hash(c);
        m = r > .3 ? 1 - smoothstep(.2, .28, length(o - (r - .5) * .3)) : 0;
        if (part == 2 && f > .3 && uu < .25) m = 0;
        if (part == 7) m = 0;
    }
    col = lerp(col, u.fur2.rgb, clamp(m, 0.0, 1.0));
    return col;
}
// The loading spinner on the forehead.
float3 spin(float3 col, float l, float uu, float fa) {
    float2 g = float2(l, uu - .52); float r = length(g), a = atan2(g.x, g.y) / 6.28318;
    float cell = floor(a * 8 + .5), ca = cell / 8 * 6.28318; float2 c = float2(sin(ca), cos(ca)) * .155;
    float on = frac(cell / 8 - u.p2.y);
    float3 sc = dot(u.fur.rgb, ((float3)(.33))) > .5 ? ((float3)(.1)) : ((float3)(1));
    return lerp(col, sc, cover(length(g - c) - .036, fa) * lerp(.15, 1.0, on * on) * step(r, .3));
}

// ---- Things to wear, for everybody.

float seg(float2 p, float2 a, float2 b) { p -= a; b -= a; return length(p - b * clamp(dot(p, b) / max(dot(b, b), 1e-4), 0.0, 1.0)); }
// The edge of a lens: round, or cut off straight at the top when it is dark. k is a place on it, in its radii.
float lensEdge(float2 k, bool dark) { return dark ? max(length(k * float2(.92, 1)) - 1, k.y - .52) : length(k) - 1; }
// Where p is on a lens (xy), and how far it is from its edge on the screen (z, below 0 on the lens). b and `up` point from its middle to its right and its top.
float3 onLens(float2 p, float2 x, float2 y, bool dark) {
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
float3 lens(float3 c, float2 k, bool dark, float on, float aa) {
    float s = k.x - k.y * .5;
    if (dark) return lerp(c, lerp(float3(.06, .06, .08), float3(.47, .50, .55), cover(max(abs(s + .38) - .24, max(k.y - .32, -k.y - .30)), aa)), on);
    return lerp(c, float3(1, 1, 1), on * (.10 + .55 * cover(max(min(abs(s + .62) - .10, abs(s + .36) - .05), length(k) - .74), aa)));
}
// A white straw with a dark line around it. d: how far it is to its edge, and k: its size.
float3 straw(float d, float k, float aa) { return lerp(float3(.227, .165, .133), float3(1, 1, 1), cover(d + 1.0 * k, aa)); }
// The dots and the pompom of a party hat are yellow, or white if the hat is.
float3 trim(float3 acc) { float3 y = float3(.99, .84, .43); return dot(abs(acc - y), float3(1, 1, 1)) < .6 ? float3(1, .98, .94) : y; }
// A paper hat with polka dots: `o` points out of it, T runs from its brim to its tip, and `size` is its radius there and its length.
float3 paper(float3 o, float T, float2 size, float aa) {
    float row = floor(T * 3.6), m = 6 - row, a = atan2(dot(o, u.headL.xyz), dot(o, u.headF.xyz)) / 6.28318;
    float2 g = float2((frac(a * m + row * .5 + .5) - .5) / m * 6.28318 * size.x, (frac(T * 3.6) - .5) / 3.6 * size.y);
    return lerp(u.acc.rgb, trim(u.acc.rgb), cover(length(g) - 1.55, aa) * step(row, 2.5));
}
// The big bow with dots. q is a place on the screen, from the middle of the head and in its radii.
float3 ribbon(float2 q, float aa) {
    float2 a = u.headL.xy, b = u.headU.xy; float w = a.x * b.y - a.y * b.x; w = w < 0 ? min(w, -.3) : max(w, .3);
    float2 k = float2(abs(q.x * b.y - q.y * b.x) / w, (a.x * q.y - a.y * q.x) / w); k.x = abs(k.x);
    float d = min(min(length(k - float2(0, 1.19)), length(k - float2(.48, 1.37))), min(length(k - float2(.76, 1.17)), length(k - float2(.82, 1.62))));
    return lerp(float3(.95, .53, .13), float3(1, .93, .77), cover(d - .092, aa));
}

// Short fur. Every hair along an edge rises slowly to its tip and falls back quickly, and no two are equally long; s counts the hairs.
float hairs(float s) { float x = frac(s); return min(x / .72, (1 - x) / .28) * (.35 + .65 * hash(float2(floor(s), 7))); }
// How far the fur sticks out at p. d: how far p is from the edge of the bone. The hairs lie downwards on both sides.
float fringe(Prim q, float2 p, float d) {
    int part = int(q.info.x); float2 ba = q.b.xy - q.a.xy, o = p - q.a.xy; float t = clamp(dot(o, ba) / max(dot(ba, ba), 1e-3), 0.0, 1.0); o -= ba * t;
    float s = (atan2(abs(o.x), o.y) * lerp(q.a.w, q.b.w, t) + t * length(ba)) / 3.0 + part * 5, size = part < 3 || part == 9 ? 1.15 : part == 7 ? .25 : part == 8 ? .5 : .65;
    return size * (.75 * hairs(s) + .25 * hairs(s * .37 + 9)) * smoothstep(-5.0, -2.5, d) * smoothstep(4.0, 2.0, d);
}
// Soft hairs all over the coat. o: a place on a bone, from its middle; r: how thick the bone is there. They point away from the middle, and down, and are thicker at the root.
float combed(float2 o, float r, float aa) {
    float ink = 0; float2 home = floor(o / float2(5.6, 7.0));
    [unroll] for (int k = 0; k < 9; k++) {
        float2 c = home + float2(k % 3 - 1, k / 3 - 1); float a = hash(c + 3.1), b = hash(c + 17.7);
        float2 m = (c + float2(.2 + .6 * a, .2 + .6 * b)) * float2(5.6, 7.0), way = normalize(m / r + float2(.02, -.75)) * (1.6 + 1.2 * b);
        ink = max(ink, cover(cone(o, m - way, m + way, .28, .05), aa) * (.35 + .65 * a));
    }
    return ink;
}

// Places on the muzzle of a panda. q: a place on the screen, from the middle of the head and in its radii.
float2 spot(float f, float l, float up) { return u.headF.xy * f + u.headL.xy * l + u.headU.xy * up; }
// How far to the left and up q is on the front of the muzzle.
float2 muzzle(float2 q) {
    float2 a = u.headL.xy, b = u.headU.xy; q -= u.headF.xy * 1.165; float w = a.x * b.y - a.y * b.x; w = w < 0 ? min(w, -.3) : max(w, .3);
    return float2(q.x * b.y - q.y * b.x, a.x * q.y - a.y * q.x) / w;
}
// How far q is from the line of the lips: down from the nose, and to both sides around the muzzle, where the corners go up. The far side is out of sight.
float lips(float2 q) {
    float d = u.headF.z > -.1 ? seg(q, spot(1.235, 0, -.355), spot(1.225, 0, -.465)) : 1e3;
    [unroll] for (int i = -1; i <= 1; i += 2) if (u.headF.z * .8 + u.headL.z * i * .6 > 0) {
        float2 a = spot(1.225, 0, -.465), b = spot(1.185, i * .11, -.525), c = spot(1.095, i * .21, -.515), e = spot(1.0, i * .29, -.445);
        d = min(d, min(seg(q, a, b), min(seg(q, b, c), seg(q, c, e))));
    }
    return d;
}

float4 shade(float2 at) {
    float s = u.view.x, aa = 1.3 / s;
    float2 p = float2(at.x, u.view.y - at.y) / s;
    int n = int(u.view.z); bool furry = u.fur2.w > 1;
    float D = 1e3, best = -1e4, nearest = 1e3, S = 1e3, dh = 1e3, headZ = -1e4, dl = 1e3, legZ = -1e4;
    float3 glass = float3(0, 0, 1e3); float2 rim = float2(0, 0); float snout = 1e3; bool dark = false; float glassZ = -1e4; float2 sip = float2(1e3, 1); float dEar = 1e3, dEar2 = 1e3, contact = 1e3; int win = 0, near = 0; float wt = 0, nt = 0; float3 nrm = float3(0, 0, 1);
    [loop] for (int i = 0; i < n; i++) {
        Prim q = pr[i];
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
        float r = lerp(q.a.w, q.b.w, t) + more, z = lerp(q.a.z, q.b.z, t);
        int part = int(q.info.x);
        if (d < nearest) { nearest = d; near = i; nt = t; }
        if (d < 0) {
            float2 off = p - lerp(q.a.xy, q.b.xy, t); float h = sqrt(max(r * r - dot(off, off), 0.0));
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
    Prim w = pr[win];
    int part = int(w.info.x), pat = int(u.p1.x);
    float T = lerp(w.info.y, w.info.z, wt), dorsal = dot(nrm, w.up.xyz);
    float3 vF = u.headF.xyz, vL = u.headL.xyz, vU = u.headU.xyz;
    float2 hq = (p - u.headC.xy) / u.headC.w; float hh = 1 - dot(hq, hq);
    float3 hv = float3(hq, sqrt(max(hh, 0.0)));
    float f = dot(hv, vF), l = dot(hv, vL), uu = dot(hv, vU);
    bool isHead = part == 2 || part == 12;

    float3 col = u.fur.rgb;
    if (part <= 9 || part == 12) {
        col = coat(part, T, dorsal, w.info.w, hh, f, l, uu);
        if (u.p3.z == 1 && part == 7) col = u.inner.rgb;                       // fox socks
        if (u.p3.z == 3 && part == 12) col = u.fur2.w > 1 ? u.fur.rgb : u.fur2.rgb;                       // bear muzzle
        if (furry && part == 12) col *= lerp(float3(.945, .92, .88), float3(1, 1, 1), smoothstep(.1, .75, nrm.z + .9 * nrm.y));      // a panda's is white, with a soft shade under it
        if (part == 8 && u.p3.z != 4) {                                        // inside of the ear
            float d = w.info.w > 0 ? dEar : dEar2, low = u.p3.z == 3 ? 1.0 : smoothstep(.12, .5, T);
            col = lerp(col, u.inner.rgb, cover(d + 2.9, aa * 2) * smoothstep(.15, .4, vF.z) * low);
        }
    } else if (part == 10) col = u.acc.rgb * lerp(.86, 1.0, clamp(nrm.y + .7, 0.0, 1.0));
    else if (part == 11) col = float3(.985, .98, .96) * lerp(.9, 1.0, clamp(nrm.y + .8, 0.0, 1.0));
    else if (part > 14) col = (part == 15 ? float3(.13, .13, .15) : part == 19 ? paper(nrm, T, float2(lerp(w.a.w, w.b.w, wt), length(w.b.xy - w.a.xy)) / u.headC.w * 19, aa / u.headC.w * 19) : part == 20 ? trim(u.acc.rgb) : ribbon((p - u.headC.xy) / u.headC.w, aa / u.headC.w)) * lerp(.86, 1.0, clamp(nrm.y + .7, 0.0, 1.0)) * lerp(.68, 1.0, smoothstep(.15, .5, nrm.z));
    if (part == 11 && u.p2.z < 5 && u.p3.w == 1) col = float3(.95, .75, .25) * lerp(.8, 1.05, clamp(nrm.y + .7, 0.0, 1.0));

    if (furry) {                                                                // its white is only white around the face. The top of the head is cream, and the tummy a little yellow
        float3 far = u.fur.rgb - u.fur2.rgb; float white = clamp(dot(col - u.fur2.rgb, far) / max(dot(far, far), 1e-3), 0.0, 1.0);
        float warm = isHead ? .60 * smoothstep(.15, .95, uu + .30 * abs(l) - .25 * f) : part < 2 ? .22 + .78 * smoothstep(.45, -.85, nrm.y) : part == 9 ? .35 : 0.0;
        if (part < 10 || part == 12) col *= lerp(float3(1, 1, 1), float3(.985, .925, .79), warm * white);
    }
    if (furry && part < 10 && part != 7) {                                       // the hairs of its coat, but not right around the eyes and the nose
        float3 hair = dot(col, float3(1, 1, 1)) > 1.5 ? col * float3(.93, .91, .87) : col + .06;
        col = lerp(col, hair, combed(p - lerp(w.a.xy, w.b.xy, wt * .5), max(lerp(w.a.w, w.b.w, wt), 4), aa) * (isHead ? smoothstep(.86, .66, f) : 1));
    }

    // Gently darker towards the ground, which gives light coats some volume
    col *= lerp(float3(.945, .925, .90), ((float3)(1)), smoothstep(-3.0, -.6, (p.y - u.headC.y) / u.headC.w));

    // Soft crease where the head or a leg overlaps the body
    if (!isHead && part != 8 && part < 10 && headZ > best && dh > 0) col = lerp(col, u.lineC.rgb, cover(abs(dh - .5) - .3, aa) * .85 * smoothstep(.12, .4, vF.z) * smoothstep(-.35, .75, dot(normalize(p - u.headC.xy), normalize(float2(-vF.x, -.45)))));
    if (part < 8 && !isHead && legZ + 2 > best && dl < 2) col = lerp(col, u.lineC.rgb, cover(abs(dl - .4) - .25, aa) * .55);

    // Face
    if (isHead && hh > 0 && f > 0) {
        float es = .245 * u.p2.w, ex = .43;
        float2 e = float2(abs(l) - ex, uu - .03) / es; float fw = max(aa / u.headC.w / es * 1.1 / max(.3, abs(f)), .02);
        if (abs(l) < 1 && u.headU.w == 0) {                                      // dark glasses hide the eyes
            int mode = int(u.p1.z); float open = u.p1.w;
            if (mode == 0 && open < .25) mode = 2;
            if (mode == 0) {
                float2 g = float2(e.x, e.y / lerp(.4, 1.0, open)); float r = length(g), heavy = u.eye.w, top = 1.25 - 2.2 * heavy, on = 1;
                if (heavy > .01) { on = cover(g.y - top, fw); g -= float2((l > 0 ? .34 : -.34) * u.pupil.w, .12 * heavy); }     // bored: a lid hangs over an eye that looks to the side
                col = lerp(col, u.eye.rgb, cover(r - 1, fw) * on);
                col = lerp(col, u.pupil.rgb, cover(max(length(g) - u.p3.y * (1 - .3 * heavy), r - 1), fw) * on);
                float gl = u.p3.y > .8 ? .24 : .15;                              // a glint, on the same side in both eyes
                col = lerp(col, ((float3)(1)), cover(length(g - float2(-.24, .30) * (1 - .9 * heavy)) - gl * (1 - .5 * heavy), fw) * on);
                if (heavy > .01) col = lerp(col, float3(.10, .07, .06), cover(seg(e, float2(-1.2, top), float2(1.2, top)) - .10, fw) * smoothstep(.1, .3, heavy));
            } else if (mode == 3) {
                float r = length(e), a = atan2(e.y, e.x) / 6.28318 * (l > 0 ? 1 : -1);
                float sp = abs(frac(r * 2.1 - a - u.view.w * 1.5) - .5) * 2;
                col = lerp(col, u.eye.rgb, cover(r - 1.05, fw) * smoothstep(.35, .6, sp));
            } else {
                float sg = mode == 1 ? 1 : -1; float2 g = float2(e.x, (e.y * sg + .45));
                float arc = max(abs(length(g) - 1) - .17, -(g.y - .25));
                float3 ec = dot(abs(u.eye.rgb - u.fur.rgb), ((float3)(1))) > .5 && u.p3.y < .8 ? u.eye.rgb : u.pupil.rgb;
                if (dot(abs(ec - u.fur.rgb), ((float3)(1))) < .3) ec = u.eye.rgb;
                if (pat == 4 && u.fur2.w > 1) ec = u.fur.rgb;                    // light, on a panda's dark patches
                col = lerp(col, ec, cover(arc, fw));
            }
        }
        float fa = aa / u.headC.w * 1.2;
        if (u.p2.x > .03) {                                                     // open mouth
            float k = u.p2.x; float2 g = furry ? muzzle(hq) + float2(0, .495) : float2(l, uu + .42);
            float top = furry ? .03 - .55 * min(abs(g.x), .11) : .12 * k, hang = furry ? .14 * k : 0;                       // a panda's opens under its upper lip
            if (furry) col = lerp(col, float3(.17, .12, .12), cover(max(length(g / float2(.23, .32 * k + .03)) - 1, (g.y - top) / .2) * .2, fa));      // its lower lip
            float mth = max(length(g / float2(.20, (furry ? .32 : .30) * k)) - 1, (g.y - top) / .2) * .2;
            col = lerp(col, float3(.66, .13, .18), cover(mth, fa));
            col = lerp(col, float3(.95, .50, .52), cover(max(mth, (length((g + float2(0, .22 * k)) / float2(.13, .12)) - 1) * .12), fa));
            float tooth = max(abs(abs(furry ? g.x : l) - .09) - .035 * clamp((g.y + hang + .02) / (.12 * k) , 0.0, 1.0), -g.y - hang - .02);
            col = lerp(col, ((float3)(1)), cover(max(tooth, mth), fa) * step(.4, k));
        }
        if (u.p2.y >= 0) {                                                      // loading spinner on the forehead
            col = spin(col, l, uu, fa);
        }
    }
    if (furry && isHead) col = lerp(col, float3(.17, .12, .12), cover(lips(hq) - .026, aa / u.headC.w) * .92);
    if (glassZ > best) {                                                        // glasses: in front of the head, but behind the snout and the nose
        float worn = snout > 1e2 ? 1 : (part == 12 && u.p3.z == 3) ? 0 : 1 - cover(snout, aa);
        col = lens(col, glass.xy, dark, cover(glass.z, aa) * worn, aa / u.headC.w * 3);
        col = lerp(col, u.lineC.rgb, cover(abs(glass.z) - .8, aa) * worn);
        col = lerp(col, rim.y > 0 ? float3(.13, .13, .15) : u.acc.rgb, cover(abs(glass.z + rim.x) - rim.x, aa) * worn);
    }
    col = lerp(col, straw(sip.x, sip.y, aa), cover(sip.x, aa));
    if ((u.p2.z > 0 || u.p3.z == 1 || u.p3.z == 4) && isHead && vF.z > -.25) { // nose, sits on the muzzle tip
        float reach = u.p3.z == 1 ? 1.34 : (u.p3.z == 4 ? 1.36 : (u.p3.z == 3 ? (furry ? 1.215 : 1.12) : .97));
        float2 c = u.headC.xy + (vF.xy * reach - vU.xy * (furry ? .265 : reach > 1.05 ? .24 : .26)) * u.headC.w;
        float2 g = (p - c) / u.headC.w; float3 nc = reach > 1.05 ? float3(.1, .07, .07) : float3(.93, .50, .55);
        float w2 = (reach > 1.05 ? .15 : .085) * max(.55, abs(vF.z)), h2 = reach > 1.05 ? .11 : .06;
        col = lerp(col, nc, cover((length(g / float2(w2, h2)) - 1) * h2, aa / u.headC.w));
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
float arc(float2 p, float a, float r) { p.x = abs(p.x); float2 e = float2(sin(a), cos(a)); return e.y * p.x > e.x * p.y ? length(p - e * r) : abs(length(p) - r); }
// Where the line of sight through q meets an ellipsoid that turns with the head: forward, left and up, in half-axes.
float3 onto(float2 q, float3 ax) {
    float3 a = float3(dot(q, u.headF.xy), dot(q, u.headL.xy), dot(q, u.headU.xy)) / ax, b = float3(u.headF.z, u.headL.z, u.headU.z) / ax;
    float A = dot(b, b), B = dot(a, b);
    return a + b * ((sqrt(max(B * B - A * (dot(a, a) - 1), 0.0)) - B) / A);
}

// The lower lip of a bulldog, across its muzzle. k: how far the mouth is open.
float jawline(float x, float k) { return -4 - 9.5 * k + .055 * x * x; }
// The face of a bulldog is flat: nose, lips and teeth lie in one plane and turn together. This is where the line of sight through q meets it, as a place on the muzzle when seen from the front.
float2 plane(float2 q, float3 across, float3 up) {
    float turn = across.x * up.y - across.y * up.x; turn = turn < 0 ? min(turn, -.3) : max(turn, .3);
    float2 a = float2(q.x * up.y - q.y * up.x, (across.x * q.y - across.y * q.x) * .9856) / turn;                       // it is .17 rad down from the line of sight
    float3 b = float3((a.y - .152) * -.1692 / 5.5, a.x / 15.6, (a.y - .152) * .9856 / 10.6), v = float3(.9856 / 5.5, 0, .1692 / 10.6);
    float A = dot(v, v), B = dot(b, v); b += v * ((sqrt(max(B * B - A * (dot(b, b) - 1), 0.0)) - B) / A);
    return b.yz * float2(13.5, 11.5);
}
// One light over the whole head of a bulldog, so that its cheeks and its chin belong together.
float3 tone(float y) { return lerp(float3(.955, .91, .88), float3(1.02, 1.02, 1.02), smoothstep(-27.0, 4.0, y)); }

// How much of one part of a Santa hat is seen past another. x: how far it is to the edge, w: how near it is.
float past(float4 m, float4 other, float aa) { return 1 - cover(other.x - aa, aa) * cover(m.w - other.w, aa); }
// Bones in the same layer (info.w) are one shape. They arrive in the order they are painted in.
float4 inked(float2 at) {
    float s = u.view.x, aa = 1.3 / s, W = clamp(1.25 / s, 1.55, 2.6), hs = u.headC.w / 19, ga = aa / hs, V = u.p3.w > 2 ? max(W * .5, .8 / s) : W * .5;     // W: width of the ink, V: around drool, hs: size of the head
    float2 p = float2(at.x, u.view.y - at.y) / s, hq = (p - u.headC.xy) / u.headC.w; int n = int(u.view.z);
    float3 ink = u.fur2.rgb * .42, dim = float3(.88, .79, .69), col = ink;
    bool bull = u.p3.w > 2; float deep = 5.5 + 4.5 * smoothstep(.5, .95, abs(u.headL.z));                                           // the snout is flat in front, and rounder from the side
    float3 h = onto(p - u.headC.xy, (bull ? float3(19.5, 25.2, 20) : float3(19.5, 24.7, 22)) * hs) * (bull ? float3(1, 1.3263, 1.0545) : float3(1, 1.3, 1.16)), z = onto(p - u.headC.xy - float2(u.headF.w, u.headL.w) - u.headF.xy * (6.4 - deep) * hs, float3(deep, bull ? 15.6 : 12.2, 10.6) * hs);
    float2 g = z.yz * float2(13.5, 11.5), j = float2(abs(g.x) - 4.8, g.y + 1.8), away = float2(0, 1);       // places on the muzzle, and on the nearest jowl
    float high = g.y; if (bull) { g = plane((p - u.headC.xy - float2(u.headF.w, u.headL.w)) / hs, u.headL.xyz, u.headU.xyz); j = float2(abs(g.x) - 4.8, g.y + 1.8); }      // high: for the light, which goes around the head
    bool fore = z.x > -.3;                                                                                  // in front, where the mouth is, and not on the back of the head
    float2 spot = bull ? float2(h.y * 1.107, h.z - .211) : h.yz;                                            // a place on the coat. A bulldog's goes along with its eyes, which are higher
    float lip = max(j.y, 4.8 - length(j));                                                                  // below 0 under the jowls, where the mouth is
    float D = 1e3, wet = 1e3, S = 1e3, contact = 1e3, d = 1e3, sd = 1e3, near = 1e3, T = 0, size = 1, dorsal = 0, skull = 1e3, jaw = 1e3, ball = 1e3; int kind = 0; bool behind = true;
    float4 red = float4(1e3, 0, 0, -1e3), pom = red, roll = red;                                            // the parts of a Santa hat: how far it is to the edge, the light on it, and how near it is
    [loop] for (int i = 0; i < n; i++) {
        Prim q = pr[i]; int part = int(q.info.x);
        float2 ba = q.b.xy - q.a.xy, pa = p - q.a.xy, gy = float2(1, 2.1);
        float e = cone(p, q.a.xy, q.b.xy, q.a.w, q.b.w), ds = cone(p * gy, q.sh.xy * gy, q.sh.zw * gy, q.a.w * .85, q.b.w * .85);
        d = smin(d, e, q.up.w); sd = smin(sd, cone(p + float2(0, 3.2), q.a.xy, q.b.xy, q.a.w, q.b.w), q.up.w);
        if (e < near - 1e-3) {                                                                              // where two bones meet, the first one counts
            float t = clamp(dot(pa, ba) / max(dot(ba, ba), 1e-3), 0.0, 1.0), r = lerp(q.a.w, q.b.w, t); float2 off = pa - ba * t;
            near = e; kind = part; T = lerp(q.info.y, q.info.z, t); away = off; size = r;
            dorsal = dot(float3(off, sqrt(max(r * r - dot(off, off), 0.0))) / r, q.up.xyz);
        }
        bool hat = (part == 10 || part == 11) && q.info.y > 0 && q.info.y < 1.5;      // 2 is the frame of glasses
        if (hat) {                                                                                          // it is round: what is nearer hides the rest
            float t = clamp(dot(pa, ba) / max(dot(ba, ba), 1e-3), 0.0, 1.0), r = lerp(q.a.w, q.b.w, t); float2 off = pa - ba * t; float z = e < 2 * aa ? lerp(q.a.z, q.b.z, t) + sqrt(max(r * r - dot(off, off), 0.0)) : -1e3;
            float4 m = part == 10 ? red : q.info.y > .9 ? pom : roll; m.x = min(m.x, e); if (z > m.w) { m.y = off.y / r; m.w = z; } if (part == 10) red = m; else if (q.info.y > .9) pom = m; else roll = m;
        }
        if (part < 15 || (part > 18 && part < 22)) { S = smin(S, ds, 6); if (part == 7) contact = min(contact, ds); }
        if (i + 1 < n && pr[min(i + 1, n - 1)].info.w == q.info.w) continue;                                // more of the same shape follows
        if (part == 23) part = 12;                                                                          // jowls are the ends of the lips

        if (hat) {                                                                                          // a Santa hat like everybody else's, with no shadow under it. The head inside it is a ball
            float3 snow = float3(.985, .98, .96), mid = u.headC.xyz + (u.headF.xyz * -.2 + u.headU.xyz * q.info.z) * hs; float back = smoothstep(.1, -.3, u.headF.z), r = 15.4 * hs, r2 = r + 4 * back * hs, l = length(p - mid.xy);
            float4 head = float4(l - r, 0, 0, mid.z + sqrt(max(r * r - l * l, 0.0))), more = float4(l - r2, 0, 0, mid.z + sqrt(max(r2 * r2 - l * l, 0.0)));      // from behind it hides more of the red, which would show under the brim
            col = lerp(col, snow * lerp(.9, 1.0, clamp(pom.y + .8, 0.0, 1.0)), cover(pom.x - aa, aa) * past(pom, head, aa));
            col = lerp(col, u.acc.rgb * lerp(.86, 1.0, clamp(red.y + .7, 0.0, 1.0)), cover(red.x - aa, aa) * past(red, more, aa) * past(red, pom, aa));
            col = lerp(col, snow * lerp(.9, 1.0, clamp(roll.y + .8, 0.0, 1.0)), cover(roll.x - aa, aa) * past(roll, head, aa) * past(roll + float4(0, 0, 0, lerp(-.6, 5.0, back)), red, aa) * past(roll, pom, aa));
            D = min(D, min(red.x, min(pom.x, roll.x)) + W); d = 1e3; sd = 1e3; near = 1e3; continue;
        }
        float w = W, on = 1, bite = 0; float3 c = u.fur2.rgb, edge = ink;
        if (part == 15) col = lerp(col, q.info.y > 1 ? float3(.13, .13, .15) : ink, cover(d, aa));          // just a stroke of ink, or a bar of black glasses
        else if (part == 14) {                                                                              // an eye, round from every side
            int mode = int(u.p1.z); float open = u.p1.w, r = q.a.w; if (mode == 0 && open < .25) mode = 2;
            float2 y = normalize(u.headU.xy + float2(0, 1e-4)), x = float2(y.y, -y.x), k = float2(dot(pa, x), dot(pa, y));
            if (mode == 0 || mode == 3) {
                if (bull) k.x /= lerp(.66, 1.0, smoothstep(.3, .8, q.up.z));                                // a bulldog's far eye is narrower
                float lid = mode == 0 ? lerp(.4, 1.0, open) : 1.0, heavy = mode == 0 ? u.eye.w : 0; float2 b = float2(k.x, k.y / lid); d = (length(b) - r) * lerp(lid, 1.0, .5);
                if (heavy > .01) {                                                                          // bored: the lid hangs down, and there is a shade under the eye
                    col = lerp(col, col * float3(.62, .52, .44), cover(length(k + float2(0, r * .5)) - r * .98, 1.5) * smoothstep(.1, .4, heavy) * .8); d = max(d, k.y - r * (1.25 - 2.2 * heavy));
                }
                col = lerp(lerp(col, ink, cover(d - W, aa)), u.eye.rgb, cover(d, aa));
                if (mode == 0) {
                    b -= float2(dot(u.headF.xy, x), dot(u.headF.xy, y)) * r * .3 + float2(u.pupil.w * .34, .12 * heavy) * r;
                    col = lerp(col, u.pupil.rgb, cover(max(length(b) - r * u.p3.y * (1 - .35 * heavy), d), aa));
                    col = lerp(col, float3(1, 1, 1), cover(max(length(b - float2(-.26, .30) * r * (1 - .9 * heavy)) - r * (.2 - .1 * heavy), d), aa));
                    if (heavy > .01) { float y0 = r * (1.25 - 2.2 * heavy); col = lerp(col, ink, cover(seg(k, float2(-r * 1.22, y0), float2(r * 1.22, y0)) - W * .62, aa) * smoothstep(.1, .3, heavy)); }
                } else {
                    float a = atan2(k.y, k.x) / 6.28318, sp = abs(frac(length(k) / r * 1.9 - a - u.view.w * 1.5) - .5) * 2;
                    col = lerp(col, ink, cover(d, aa) * smoothstep(.45, .65, sp));
                }
                D = min(D, d); ball = min(ball, d);
            } else {
                float2 b = float2(k.x / max(.55, abs(q.up.z)), (mode == 1 ? k.y : -k.y) + r * .45);         // a smile, or fast asleep
                col = lerp(col, ink, cover(arc(b, 1.15, r) - W * .55, aa));
            }
        } else if (part == 18) {                                                                            // one side of a pair of glasses, on an eye
            float2 x = q.b.xy - q.a.xy; bool dark = q.info.z > 0; float3 k = onLens(pa, x, q.up.xy, dark); float rim = abs(k.z + q.a.w) - q.a.w; d = k.z;
            col = lens(col, k.xy, dark, cover(d, aa), aa / length(x));
            col = lerp(col, q.info.y > 0 ? float3(.13, .13, .15) : u.acc.rgb, cover(rim, aa)); D = min(D, d + W);
        } else if (part == 22) {                                                                            // a straw, which ends under the lip
            d = max(d, dot(pa, q.up.xy)); col = lerp(col, straw(d, q.info.y, aa), cover(d, aa) * cover(lip * hs + W * .4, aa)); D = min(D, d + W);
        } else if (part == 16) {                                                                            // the nose, with a shine on it
            float2 y = normalize(u.headU.xy + float2(0, 1e-4)), k = p - (q.a.xy + q.b.xy) * .5; k = float2(dot(k, float2(y.y, -y.x)), dot(k, y)) / hs;
            col = lerp(col, ink * .75, cover(d, aa)); col = lerp(col, float3(.45, .37, .33), cover((length((k - float2(0, 2.1)) / float2(1.9, .6)) - 1) * .6, ga * 1.5) * .6); D = min(D, d);
        } else {
            if (part == 19) {                                                                               // a paper hat ends in a gentle curve
                float2 v = normalize(ba), k = float2(dot(pa, float2(v.y, -v.x)), dot(pa, v)); float cut = -k.y - q.a.w * .28 * sqrt(max(0.0, 1 - k.x * k.x / (q.a.w * q.a.w)));
                float r = lerp(q.a.w, q.b.w, T), x = clamp(k.x / r, -1.0, 1.0); d = max(d, cut); sd = max(sd, cut - 3.2); float2 e = float2(v.y, -v.x) * x;
                c = paper(float3(e, sqrt(1 - x * x)), T, float2(r, length(ba)) / hs, ga);
            } else if (part == 20) c = trim(u.acc.rgb); else if (part == 21) c = ribbon(hq, aa / u.headC.w);
            else if (part == 10) c = u.acc.rgb; else if (part == 11) c = float3(.985, .98, .96); else if (part == 13) c = float3(.89, .53, .44); else if (part == 17 || part == 25) c = float3(.80, .91, .96);
            else if (part != 8 && part != 12 && part < 23) c = coat(kind, T, dorsal, 1, 1, h.x, spot.x, spot.y);
            if (part >= 3 && part <= 7) { if (behind) c *= float3(.94, .90, .85); else w *= part == 5 ? smoothstep(.2, .5, T) * smoothstep(-.6, -.15, dorsal) : smoothstep(.06, .36, T); }   // near legs run into the body without a line
            float dark = part >= 3 && part <= 7 ? w / W : 1;
            if (bull && part == 2) { skull = d; c *= tone(high); }
            if (part == 24) {                                                                               // a bulldog's mouth is all above its lower lip, and the upper lip is painted over it later. The chin under it is the head, so it has no line
                float q = abs(g.x) / 1.35, v = (frac(q) - .5) * 2, tall = (abs(floor(q) - 4) < .5 ? 1.9 : 1.0) * sqrt(1 - v * v), k = u.p2.x, e = abs(g.x) > 11 || !fore ? -9.0 : (g.y - jawline(g.x, k)) / length(float2(1, .11 * g.x));      // e: how far above the lower lip, which ends at the corners
                c = coat(2, T, dorsal, 1, 1, h.x, spot.x, spot.y) * tone(high) * lerp(float3(.965, .915, .885), float3(1, 1, 1), smoothstep(.25, 1.0, length(float2(g.x / 11, (g.y - jawline(0, k)) / 9)) + max(0.0, -2 * z.x)));
                float3 in1 = lerp(float3(.36, .10, .09), float3(.74, .36, .33), cover((length(float2(g.x / 5.5, (g.y - jawline(0, k) - .6) / (1.2 + 2.6 * k))) - 1) * 2, ga));      // a tongue lies in it
                in1 = lerp(in1, float3(1, .98, .92), cover(max(e - .3 - tall, abs(g.x) - 8), ga));                        // small teeth stand on the lower lip
                d = max(max(d, skull), (g.y - .8) * hs); w = 0; dark = 0; jaw = d; c = lerp(lerp(c, in1, cover(-e, ga)), ink * .8, cover(abs(e) - W / hs * .55, ga));
            }
            if (part == 2 && !bull) w *= 1 - smoothstep(1.0, 3.0, -D) * smoothstep(.0, .3, -hq.y) * (1 - smoothstep(.25, .62, abs(hq.x)));                 // and so does the chin
            if (part == 2 && h.x > 0) {                                                                     // brows and a wrinkle
                float fa = aa / u.headC.w * 1.2; float2 b = float2(abs(spot.x), spot.y + (bull ? .05 : 0));
                float m = arc(b - float2(.56, .37), .85, .17); if (u.p2.y < 0) { b = float2(abs(h.y), spot.y + (bull ? .14 : 0)) - float2(.36, .52); m = min(m, arc(float2(dot(b, float2(.42, .91)), dot(b, float2(-.91, .42))), .42, .36)); }
                c = lerp(c, c * float3(.68, .62, .52), cover(m - .024, fa) * smoothstep(.1, .3, h.x));
                if (u.p2.y >= 0) c = spin(c, spot.x, spot.y + (bull ? .17 : 0), fa);
            }
            if (part == 12) {
                float k = u.p2.x, l = W / hs * .46;
                if (bull) {                                                                                 // the cheeks belong to the head: they have its coat, and there is a line only where they hang over the mouth or an eye. It fades out on the way around them
                    float2 down = u.headC.xy + (u.headF.xy * 7.8 - u.headU.xy * 14) * hs - (p - away);      // from here to the chin
                    float over = max(cover(jaw - W * .4, W), cover(ball - W * .5, aa)), side = smoothstep(-.05, .6, dot(away, down) / max(length(away) * length(down), 1e-3));
                    c = coat(2, T, dorsal, 1, 1, h.x, spot.x, spot.y) * tone(high); w *= over * side; dark = cover(jaw, W) * side * (1 - cover(wet - V, aa));
                } else c *= lerp(.88, 1.06, smoothstep(-9.0, 8.0, g.y));
                if (!bull) c = lerp(c, c * float3(.84, .84, .84), cover(lip, ga) * smoothstep(1.0, -4.0, j.y));
                if (k > .03 && !bull) c = lerp(c, float3(.36, .12, .10), cover(max(lip, (length((g + float2(0, 2)) / float2(8, 2 + 7 * k)) - 1) * 3), ga));
                float2 b = float2(j.x * .985 + j.y * .17, j.y * .985 - j.x * .17);
                float heavy = smoothstep(.2, .45, u.eye.w); float2 m = float2(g.x - 1.2, g.y + 6.4);        // the corners of the mouth, or a pout
                if (bull) {                                                                                 // the lips of a bulldog end where its jowls do. Small teeth hang from them into the mouth
                    float q = abs(g.x) / 1.35, v = (frac(q) - .5) * 2, big = (abs(floor(q) - 2) < .5 ? 2.2 : 1.1) * smoothstep(.1, .35, k); b = float2(0, 1e3); heavy = 0;
                    bite = cover(max((d - w) / hs - big * sqrt(1 - v * v), max(max(abs(g.x) - 7.5, g.y + 1), jawline(g.x, k) - g.y)), ga) * (fore ? smoothstep(.1, .3, k) : 0.0);
                }
                c = lerp(c, ink, cover(min(arc(float2(b.x, -b.y), 1.72, 4.8), seg(g, float2(0, bull ? 5 : 4), float2(0, -1.8))) - l, ga) * (1 - heavy));
                c = lerp(c, ink, cover(min(min(arc(m, 1.25, 3), arc(m - float2(3.4, 1.4), 1.5, 1.3)), seg(g, float2(0, 4), float2(.6, -1.6))) - l, ga) * heavy);
                c = lerp(c, ink, cover(min(length(j - float2(.2, 3.4)), length(j - float2(2.6, 2.6))) - .5, ga) * smoothstep(.3, .5, z.x));
            }
            if (part == 13) { w *= .8; on = bull ? 1.0 : cover(lip * hs + W * .4, aa); c = lerp(c, ink, cover(max(abs(g.x) - .3, (T - .5) * 5), ga)); }
            if (part == 17 || part == 25) {                                                                 // drool: a thin blue line, and a shine on the drop
                w = V; dark = 0; edge = float3(.29, .47, .58); wet = min(wet, d);
                if (bull) {                                                                                 // like glass: what is behind it shows through, paper where there is no dog, and a long shine runs down its left side
                    float2 m = away / size; c = lerp(lerp(u.outline.rgb, col, cover(D - W, aa)) * float3(.80, .89, .93), float3(.82, .92, .98), .85 - .3 * smoothstep(-.2, 1.0, m.x));
                    c = lerp(c, float3(1, 1, 1), cover((abs(m.x + .35) - .25) * size, aa) * smoothstep(.4, 1.2, size * s));
                } else { on = cover(lip * hs + W * .4, aa); c = lerp(c, float3(1, 1, 1), cover(length(p - q.b.xy - float2(-.3, .3) * q.b.w) - q.b.w * .32, aa)); }
            }
            bool worn = part == 10 || part == 11 || (part > 18 && part < 22), coated = part <= 9 || part == 12 || part == 24 || worn;
            if (worn) { c *= lerp(.86, 1.0, clamp(away.y / size + .7, 0.0, 1.0)); dark = 0; }                 // what it wears has the same light on it as on everybody else, and no shadow under it
            if (bull && part == 12) w *= cover(skull + W, W); else if (coated) { w *= .42; edge = c * .8; }          // no ink around the coat and the clothes: just a thin crease where it lies on something else. The lips of a bulldog keep theirs
            col = lerp(col, col * dim, cover(sd - w, 1.0) * on * dark);                      // its shadow on what is behind it
            col = lerp(lerp(col, float3(1, .99, .95), bite), edge, cover(d - w, aa) * smoothstep(.3, .9, w * s) * on);
            col = lerp(col, c, cover(d, aa) * on);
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
float4 pug(float4 pos : SV_Position) : SV_Target {
    float4 c = inked(pos.xy); float3 e = fwidth(c.rgb);
    if (u.p1.x < 1 || max(e.x, max(e.y, e.z)) < .06) return c;
    c = float4(0, 0, 0, 0); [loop] for (int k = 0; k < 4; k++) c += inked(pos.xy + float2((k < 2 ? -.125 : -1.375) + k * .5, k * .25 - .375));
    return c * .25;
}

// ---- The pug with folds. It is as round as the cat: every part is a few bones that melt together, and whole parts lie over each other in the order of the rig, with a soft line between them.
// info.w holds the number of the part (0 body, 1 to 4 legs, 5 head, 6 and 7 ears, 8 tail, 9 snout), and behind the point its layer. On everything else it is just the layer.

float4 folded(float2 at) {
    float s = u.view.x, aa = 1.3 / s, V = clamp(1.25 / s, 1.55, 2.6) * .5, R = u.headC.w, na = aa / R; int n = int(u.view.z);
    float2 p = float2(at.x, u.view.y - at.y) / s, hq = (p - u.headC.xy) / R;
    float3 vF = u.headF.xyz, vL = u.headL.xyz, vU = u.headU.xyz, mask = u.fur2.rgb * float3(.66, .64, .67), dk = mask * .38;
    float2 m = hq - vF.xy * 1.10; float turn = vL.x * vU.y - vL.y * vU.x; turn = turn < 0 ? min(turn, -.3) : max(turn, .3); m = float2(m.x * vU.y - m.y * vU.x, vL.x * m.y - vL.y * m.x) / turn;      // a place on the front of the snout: to the left, and up
    float lip = vF.z > -.1 ? (m.y + .38 + 4 * m.x * m.x) / sqrt(1 + 64 * m.x * m.x) : 1e3;                  // below 0 under the lips, between the cheeks

    float gd[10], gz[10], gl[10], gt[10], gm[10], wt2[10]; int gw[10]; [unroll] for (int a0 = 0; a0 < 10; a0++) { gd[a0] = gm[a0] = 1e3; gz[a0] = gl[a0] = -1e4; gt[a0] = 1; wt2[a0] = 0; gw[a0] = 0; }
    float D = 1e3, S = 1e3, contact = 1e3, nearest = 1e3, wt = 0, worn = -1e4, wornZ = -1e4, wornT = 0, wet = 1e3, wetL = 0, lick = 1e3, lickT = 0, lens0 = -1e4, knot = 1e3, bar = 1e3, barL = -1e4; int win = 0, wornI = -1, drop = 0;
    float3 glass = float3(0, 0, 1e3); float2 rim = float2(0, 0), sip = float2(1e3, 1); bool dark = false, plain = false;
    [loop] for (int i = 0; i < n; i++) {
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
        D = smin(D, d, q.up.w); float r = lerp(q.a.w, q.b.w, t); float2 off = p - lerp(q.a.xy, q.b.xy, t); float z = d < 0 ? lerp(q.a.z, q.b.z, t) + sqrt(max(r * r - dot(off, off), 0.0)) : -1e4;
        if (d < nearest) { nearest = d; win = i; wt = t; } if (part == 21 && q.info.w > 22.5) knot = d;
        if (part < 10 || part == 12) {
            int g = int(q.info.w); gl[g] = max(gl[g], frac(q.info.w) * 64 - 20);
            if (d < 0 ? z > gz[g] : gz[g] < -9e3 && d < gm[g]) { gz[g] = z; gw[g] = i; wt2[g] = t; }
            if (d < gm[g]) { gm[g] = d; gt[g] = part == 3 || part == 5 ? smoothstep(.02, .22, lerp(q.info.y, q.info.z, t)) : 1; }      // a leg runs into the body without a line
            gd[g] = smin(gd[g], d, part == 12 ? 1.2 : 2);
        } else if (d < 0 && (q.info.w > worn + .01 || q.info.w > worn - .01 && z > wornZ)) { worn = q.info.w; wornZ = z; wornI = i; wornT = t; }
        float2 gy = float2(1, 2.1); float ds = cone(p * gy, q.sh.xy * gy, q.sh.zw * gy, q.a.w * .85, q.b.w * .85); S = smin(S, ds, 6); if (part == 7) contact = min(contact, ds);      // the shadow lies on the ground
    }
    float top = -1e4; [loop] for (int g1 = 0; g1 < 10; g1++) if (gd[g1] < 0 && gl[g1] > top) { top = gl[g1]; win = gw[g1]; wt = wt2[g1]; }
    if (wornI >= 0 && worn > top && (gd[5] > 0 || wornZ > gz[5] || pr[wornI].info.x == 21)) { win = wornI; wt = wornT; top = worn; }      // a hat goes around the head, and the big bow lies on it
    Prim w = pr[win]; int part = int(w.info.x); bool fur = part < 10 || part == 12;
    float2 o2 = p - lerp(w.a.xy, w.b.xy, wt); float r2 = max(lerp(w.a.w, w.b.w, wt), .1), T = lerp(w.info.y, w.info.z, wt); float3 nrm = float3(o2, sqrt(max(r2 * r2 - dot(o2, o2), 0.0))) / r2;
    float hh = 1 - dot(hq, hq); float3 hv = float3(hq, sqrt(max(hh, 0.0))); float f = dot(hv, vF), l = dot(hv, vL), uu = dot(hv, vU);

    float3 col;
    if (fur) col = part == 8 ? u.fur2.rgb : part == 12 ? mask : coat(part, T, dot(nrm, w.up.xyz), 1, hh, f, l, uu);
    else col = (part == 10 ? u.acc.rgb : part == 19 ? paper(nrm, T, float2(r2, length(w.b.xy - w.a.xy)) / R * 19, na * 19) : part == 20 ? trim(u.acc.rgb) : part == 21 ? ribbon(hq, na) : float3(.985, .98, .96)) * lerp(.86, 1.0, clamp(nrm.y + .7, 0.0, 1.0));
    if (part == 21) col *= 1 - .2 * cover(abs(knot - .5) - .5, aa);              // a crease around its knot
    col *= lerp(float3(.945, .925, .90), float3(1, 1, 1), smoothstep(-3.0, -.6, hq.y));      // gently darker towards the ground

    float beside = 0, lined = 0; float3 crease = u.fur.rgb * .8;
    if (fur) {                                                                  // the lines where one part lies on another. An ear and the snout have darker ones
        int own = int(w.info.w); float under = 0; float3 lc = own == 6 || own == 7 || own == 9 ? u.fur2.rgb * .8 : crease;
        [loop] for (int g2 = 0; g2 < 10; g2++) if (g2 != own) {
            if (gl[g2] > gl[own]) { float v = cover(gd[g2] - 1, aa) * (g2 == 9 && vF.z < 0 ? 0 : gt[g2]); if (v > lined) { lined = v; lc = g2 == 9 || g2 == 6 || g2 == 7 ? u.fur2.rgb * .8 : crease; } if (g2 == 9) beside = v; }
            else if (gd[g2] < 0) under = 1;
        }
        lined = max(lined, under * gt[own] * clamp(1 + gd[own] / aa, 0.0, 1.0)); col = lerp(col, lc, lined);
    }
    if (part == 2 && hh > 0 && f > 0) {
        if (u.p2.y < 0) {                                                       // folds on the forehead
            float2 a = float2(abs(l), uu), b = a - float2(.44, .30); b = float2(b.x * .97 + b.y * .24, b.y * .97 - b.x * .24);
            float k = min(min(min(arc(b, .85, .31), arc(b, .55, .43)), min(arc(float2(a.y - .62, .30 - a.x), .75, .225), arc(a, .75, .30))), min(min(arc(b, .36, .55), arc(a, .50, .40)), seg(a, float2(0, .52), float2(0, .74))));
            col = lerp(col, crease, cover(k - .019, na * 1.3) * (1 - lined) * smoothstep(.15, .40, f));
        } else col = spin(col, l, uu, na * 1.2);
    }
    if (part == 2) [unroll] for (int ei = -1; ei <= 1; ei += 2) {               // brown eyes without white, in a dark patch
        float seen = vF.z * .80 + vL.z * ei * .55; if (seen < .02) continue;
        float es = .225 * u.p2.w * smoothstep(0.0, .2, seen) * smoothstep(-.6, -.3, vF.z), fw = na / max(es, 1e-3) * 1.1; if (es < .01) continue; float2 y = normalize(vU.xy + float2(0, 1e-4)), x = float2(y.y, -y.x), k = (hq - spot(.53, ei * .60, .09)) / es;
        float2 e = float2(dot(k, x) / lerp(.72, 1.0, smoothstep(.1, .8, seen)), dot(k, y)); float side = clamp(dot(vL.xy * ei, x) * 1.6, -1.0, 1.0);      // `side` points away from the nose
        float2 d1 = float2(e.x * side, -e.y), c0 = hq - spot(.72, ei * .30, -.50), d2 = float2(dot(c0, y) + .17, dot(c0, x) * (side < 0 ? -1 : 1)); d1 = float2(d1.x * .80 - d1.y * .60, d1.y * .80 + d1.x * .60);
        col = lerp(col, crease, cover(min(min(arc(d1, .62, 1.78), arc(d1, .40, 2.12)) * es, arc(d2, .36, .50)) - .019, na * 1.3) * (1 - lined) * smoothstep(.25, .55, seen));      // folds under the eye, and down the cheek
        if (u.headU.w > 0) continue;                                            // dark glasses hide the eyes
        int mode = int(u.p1.z); float open = u.p1.w, heavy = u.eye.w; if (mode == 0 && open < .25) mode = 2;
        float2 b = (e - float2(.13 * side, -.10)) / float2(1.36, 1.30); b.y += .14 * b.x * side; col = lerp(col, mask, cover(length(b) - 1, fw / 1.3));
        if (mode == 0) {
            float2 g = float2(e.x, e.y / lerp(.4, 1.0, open)), h = g - float2(.30 * u.pupil.w, .12) * heavy; float lid = max(length(g) - 1, g.y - (.93 - .20 * e.x * side - 1.5 * heavy));      // a lid hangs over it when it is bored
            col = lerp(col, u.pupil.rgb, cover(lid, fw)); col = lerp(col, u.eye.rgb, cover(max(length(h) - .95, lid), fw)); col = lerp(col, u.pupil.rgb, cover(max(length(h) - 1.05 * min(u.p3.y, .82), lid), fw));
            col = lerp(col, float3(1, 1, 1), max(cover(max(length(h - float2(-.26, .30)) - .22, lid), fw), cover(max(length(h - float2(.26, -.28)) - .10, lid), fw) * .7));
        } else if (mode == 3) { float r = length(e), sp = abs(frac(r * 2.1 - atan2(e.y, e.x) / 6.28318 * ei - u.view.w * 1.5) - .5) * 2; col = lerp(col, u.fur.rgb, cover(r - 1.05, fw) * smoothstep(.35, .6, sp)); }
        else col = lerp(col, u.fur.rgb, cover(arc(float2(e.x, (mode == 1 ? e.y : -e.y) + .35), 1.15, .82) - .13, fw));
    }
    col = lerp(col, mask * .8, beside);                                         // the snout is in front of the eyes
    if (part == 12 && vF.z > -.1) {                                             // the cheeks part under the nose and hang down on both sides of the chin
        float k = u.p2.x; if (k > .03) { float hole = max(lip, (-.38 - .40 * k + 3 * m.x * m.x - m.y) / sqrt(1 + 36 * m.x * m.x)); col = lerp(lerp(col, float3(.36, .12, .10), cover(hole, na)), dk, cover(abs(hole) - .015, na)); }
        float ln = seg(hq, spot(1.10, 0, -.12), spot(1.10, 0, -.38));
        [unroll] for (int i = -1; i <= 1; i += 2) if (vF.z * .8 + vL.z * i * .6 > -.1) {
            float2 a1 = spot(1.10, 0, -.38), a2 = spot(1.09, i * .10, -.42), a3 = spot(1.06, i * .19, -.50), a4 = spot(1.02, i * .26, -.60), a5 = spot(.98, i * .29, -.72);
            ln = min(ln, min(min(seg(hq, a1, a2), seg(hq, a2, a3)), min(seg(hq, a3, a4), seg(hq, a4, a5))));
        }
        col = lerp(col, dk, cover(ln - .022, na));
    }
    if (lens0 > top) { col = lens(col, glass.xy, dark, cover(glass.z, aa), na * 3); col = lerp(col, rim.y > 0 ? float3(.13, .13, .15) : u.acc.rgb, cover(abs(glass.z + rim.x) - rim.x, aa)); }
    if (barL > top) col = lerp(col, plain ? u.acc.rgb : float3(.13, .13, .15), cover(bar, aa));
    if (vF.z > -.1) col = lerp(lerp(col, dk, cover(lick - V, aa) * cover(lip * R, aa)), lerp(float3(.89, .53, .44), float3(.72, .36, .32), cover(max(abs(m.x) * R - .35, (lickT - .5) * 5), aa)), cover(lick, aa));      // the tongue
    col = lerp(col, straw(sip.x, sip.y, aa), cover(sip.x, aa));
    if (wetL > top) {                                                           // drool: a thin blue line, and a shine on the drop
        float on = vF.z > -.1 ? cover(lip * R, aa) : 1; float4 b = pr[drop].b; wet = max(wet, vF.z > -.1 ? lip * R - V : -1e3);
        col = lerp(lerp(col, float3(.29, .47, .58), cover(wet - V, aa) * on), lerp(float3(.80, .91, .96), float3(1, 1, 1), cover(length(p - b.xy - float2(-.3, .3) * b.w) - b.w * .32, aa)), cover(wet, aa) * on);
    } else if (D < 0) wet = 1e3;
    if (fur && vF.z > -.15) {                                                   // the nose, wide at the top, with a shine on it
        float2 g = hq - spot(1.10, 0, -.06); g = float2(g.x / max(.6, abs(vF.z)), g.y); float2 k = float2(g.x / (.205 + .25 * g.y), g.y / .125);
        col = lerp(col, float3(.07, .055, .06), cover((length(k) - 1) * .125, na)); col = lerp(col, float3(.44, .40, .40), cover((length((g - float2(-.01, .07)) / float2(.095, .020)) - 1) * .020, na) * .85);
    }

    float ow = u.p1.y, inside = cover(min(D, wet - V), aa), edge = cover(min(D - ow, wet - V - ow * .5), aa);
    float shadow = u.p3.x * (.85 * smoothstep(9.0, -12.0, S) + .75 * smoothstep(8.0, -5.0, contact)), halo = .10 * smoothstep(ow + 3.5, ow, D);
    float4 c = float4(0, 0, 0, max(shadow, halo)); c = c * (1 - edge) + float4(u.outline.rgb, 1) * edge; return c * (1 - inside) + float4(col, 1) * inside;
}
float4 pugFolds(float4 pos : SV_Position) : SV_Target {
    float4 c = folded(pos.xy); float3 e = fwidth(c.rgb);
    if (max(e.x, max(e.y, e.z)) < .06) return c;
    c = float4(0, 0, 0, 0); [loop] for (int k = 0; k < 4; k++) c += folded(pos.xy + float2(k * .25 - .375, (k == 0 ? .125 : k == 1 ? -.375 : k == 2 ? .375 : -.125)));
    return c * .25;
}

// Coat markings have hard edges, so pixels where the colour changes are drawn from four samples.
float4 fs(float4 pos : SV_Position) : SV_Target {
    float4 c = shade(pos.xy); float3 e = fwidth(c.rgb);
    if (max(e.x, max(e.y, e.z)) < .06) return c;
    return (shade(pos.xy + float2(-.125, -.375)) + shade(pos.xy + float2(.375, -.125)) + shade(pos.xy + float2(-.375, .125)) + shade(pos.xy + float2(.125, .375))) * .25;
}
