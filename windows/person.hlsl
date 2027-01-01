// People. They are drawn the way animated films do it: round shapes, soft light from the top left, and no lines around them.
// Every pixel looks for the shape that is nearest to the viewer, and then for everything that keeps the light away from there.
struct Prim { float4 a, b, sh, up, info; };
struct Look { float4 view, headC, headF, headL, headU, bodyC, bodyF, bodyL, bodyU, skin, hair, iris, vest, cloth, sash, gold, edge, eyes, lids, gaze, brows, mouth, lips, extra, ring, ringA, ringB, wheel, wheelA, wheelB, wind; };
cbuffer C0 : register(b0) { Look k; };
cbuffer C1 : register(b1) { Prim pr[230]; };
cbuffer C2 : register(b2) { float4 reach[230]; };      // x, y: the middle of each shape; z: how far away it still matters, squared

float cross2(float2 a, float2 b) { return a.x * b.y - a.y * b.x; }
float cover(float d, float aa) { return clamp(.5 - d / aa, 0.0, 1.0); }
float smin(float a, float b, float r) { if (r < .01) return min(a, b); float h = max(1 - abs(a - b) / r, 0.0); return min(a, b) - h * h * h * r / 6; }
float hash(float2 p) { return frac(sin(dot(p, float2(41.3, 289.1))) * 43758.5); }
float noise(float2 p) { float2 i = floor(p), f = p - i; f = f * f * (3 - 2 * f); return lerp(lerp(hash(i), hash(i + float2(1, 0)), f.x), lerp(hash(i + float2(0, 1)), hash(i + float2(1, 1)), f.x), f.y); }
float seg(float2 p, float2 a, float2 b) { p -= a; b -= a; return length(p - b * clamp(dot(p, b) / max(dot(b, b), 1e-4), 0.0, 1.0)); }
// Exact distance to a capsule whose ends have different radii.
float cone(float2 p, float2 a, float2 b, float ra, float rb) {
    float2 ba = b - a; float l2 = dot(ba, ba), dr = ra - rb;
    if (l2 <= dr * dr + 1e-4) return min(length(p - a) - ra, length(p - b) - rb);
    float l = sqrt(l2); float2 d = ba / l, q = p - a; float2 w = float2(abs(cross2(d, q)), dot(d, q));
    float s = dr / l, c = sqrt(1 - s * s), t = dot(w, float2(-s, c));
    if (t < 0) return length(w) - ra;
    if (t > c * l) return length(w - float2(0, l)) - rb;
    return dot(w, float2(c, s)) - ra;
}
// The nearest place on an ellipse, as the cosine and sine of its angle.
float2 nearest(float2 p, float2 ab) {
    float2 q = abs(p), t = float2(.7071, .7071); float c = ab.x * ab.x - ab.y * ab.y;
    [unroll] for (int i = 0; i < 3; i++) {
        float2 e = float2(c * t.x * t.x * t.x, -c * t.y * t.y * t.y) / ab, r = ab * t - e, o = q - e;
        t = clamp((o * length(r) / max(length(o), 1e-4) + e) / ab, 0.0, 1.0); t /= max(length(t), 1e-4);
    }
    return float2(p.x < 0 ? -t.x : t.x, p.y < 0 ? -t.y : t.y);
}

// Three kinds of shapes: rounded cones, balls that are pressed or stretched (b.w = -1: b, up and what is square to both are half their size), and hoops (b.w = -2: b and up go from the middle to the rim).
// For a place p on the screen: how far it is from the edge (d), and there how near the surface is (z), which way it faces (m), and where it is on the shape (o). Next to a shape its surface goes on behind it, so that two of them can melt together without a step.
float hit(Prim q, float2 p, out float z, out float3 m, out float3 o) {
    float2 w = p - q.a.xy; float d; o = float3(0, 0, 0); z = -1e4; m = float3(0, 0, 1);
    float wide = q.b.w > -.5 ? max(q.a.w, q.b.w) : q.b.w < -1.5 ? length(q.b.xyz) + q.a.w : max(max(length(q.b.xyz), length(q.up.xyz)), q.a.w), near = k.edge.w + 5; d = (q.b.w > -.5 ? seg(p, q.a.xy, q.b.xy) : length(w)) - wide; if (d > near) return d;      // too far away to matter
    if (q.b.w > -.5) {
        d = cone(p, q.a.xy, q.b.xy, q.a.w, q.b.w); float3 ba = q.b.xyz - q.a.xyz; float ra = q.a.w, rb = q.b.w, rr = ra - rb, m1 = dot(ba.xy, w);
        if (d >= 0) { o.x = clamp(m1 / max(dot(ba.xy, ba.xy), 1e-3), 0.0, 1.0); w -= ba.xy * o.x; float h = sqrt(d * (d + 2 * lerp(ra, rb, o.x))); z = q.a.z + ba.z * o.x - h; m = normalize(float3(w, -h) + float3(1e-5, 0, 0)); return d; }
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
    float2 c = float2(dot(w, x), dot(w, y)), t = nearest(c, float2(ea, eb)); c -= t * float2(ea, eb); d = length(c) - q.a.w; float h = sqrt(max(q.a.w * q.a.w - dot(c, c), 0.0));
    z = q.a.z + q.b.z * t.x + q.up.z * t.y + h; m = normalize(float3(x * c.x + y * c.y, h) + float3(0, 0, 1e-4)); o = float3(t, 0); return d;
}

// ---- The face. l: to his left, u: up, both from the middle of the head; the head is about 40 wide and 48 high.

// One eye. e: a place on it, from its middle and in its half widths; x points away from the nose, and `side` is 1 for his left eye.
float3 eye(float3 col, float2 e, float side, float fw, inout float clear) {
    float2 o = e; e.x /= 1.08;                                                      // a flat upper lid, corners that sit high, and a round bottom
    float lid = side > 0 ? k.lids.x : k.lids.y, x2 = min(e.x * e.x, 1.0), round = sqrt(1 - x2), high = .18 + .52 * sqrt(1 - x2 * lerp(1.0, x2, .6)), deep = .18 - .98 * round, far = length(float2(e.x * .94, (e.y - .18) / (e.y > .18 ? .70 : .98))) - 1;
    float shut = k.lids.w * (.62 * (1 - x2) - .22) - .08, top = lerp(shut, high, lid) + k.gaze.w * e.x * .34 * lid, low = lerp(deep, shut, max(k.lids.z, smoothstep(.30, .02, lid)));
    float big = smoothstep(1.1, 2.6, k.view.x * k.headC.w); float3 dusk = col * float3(.74, .52, .54); col = lerp(col, dusk, smoothstep(.34, .0, far) * lerp(.38, .46, big));                                // he never gets enough sleep. On a small picture that would look like glasses
    col = lerp(col, col * float3(.68, .46, .52), .60 * smoothstep(.35, .0, lid) * clamp(k.lids.w * 5, 0.0, 1.0) * smoothstep(.12, -.25, far) * smoothstep(-.06, .06, e.y - top));      // the heavy lid of an eye that laughs
    col = lerp(col, float3(.36, .20, .18), lerp(.10, .72, big) * cover(far - .12 * smoothstep(.15, -.75, e.y), fw * 1.5) * step(.12, lid) * step(e.y, .3));
    col = lerp(col, lerp(dusk * lerp(1.04, .86, smoothstep(.2, -.2, e.y - top)), dusk * float3(1.26, 1.63, 1.55), smoothstep(.02, -.06, e.y - low)), cover(far, fw) * step(.12, lid));      // the lids: the upper one is dark, the lower one is not
    float in1 = cover(max(max(e.y - top, low - e.y), abs(e.x) - 1), fw);
    float2 g = float2(k.gaze.x * side - k.gaze.z, k.gaze.y), c = o - g * float2(.46, .26) + float2(0, .05); float r = length(c) / (.49 * k.eyes.z), q = fw / (.49 * k.eyes.z);
    float3 white = lerp(float3(.70, .68, .74), float3(.99, .98, .97), smoothstep(.0, .55, top - e.y)), iris = lerp(k.iris.rgb * .55, k.iris.rgb * 1.55 + .05, smoothstep(.55, -.75, c.y / (.49 * k.eyes.z)));
    iris = lerp(iris, k.iris.rgb * .28, smoothstep(.72, .98, r)); white = lerp(white, iris, cover(r - 1, q)); white = lerp(white, float3(.05, .03, .04), cover(r - .52, q));
    float2 b = float2(o.x * side, o.y) - float2(g.x * side * .46, g.y * .26 - .05); white = lerp(white, float3(1, 1, 1), max(cover(length(b - float2(-.17, .21)) - .15, fw), .55 * cover(length(b - float2(.18, -.20)) - .08, fw)));
    if (k.eyes.w > .01) { float2 d = float2(o.x * side, o.y + .1); float turn = frac(length(d) * 2.1 - atan2(d.y, d.x) / 6.28318 - k.view.w * 1.4); white = lerp(white, lerp(float3(.99, .98, .97), float3(.13, .07, .09), cover(abs(turn - .5) - .17, fw * 2.1)), k.eyes.w); }      // a spiral that turns
    col = lerp(col, white, in1); clear = max(clear, in1);
    float thick = .075 + .05 * smoothstep(-.6, 1.0, e.x) + .05 * smoothstep(.3, .0, lid), over = abs(e.y - top) / sqrt(1 + .5 * x2 * round) - thick * smoothstep(1.18, .8, abs(e.x));
    col = lerp(col, float3(.10, .05, .06), cover(over, fw) * smoothstep(1.12, .98, abs(e.x)));
    return lerp(col, float3(.35, .17, .17), cover(abs(e.y - low) - .035, fw) * smoothstep(.95, .75, abs(e.x)) * smoothstep(.2, .5, lid) * .8);
}
// An eye that stares while his cheeks are full: round above, almost flat below, upright beside the nose and pointed on the other side.
float3 stare(float3 col, float2 e, float side, float fw, inout float clear) {
    float y = e.y + .42, x = abs(e.x) / .97, v = abs(y) / (y > 0 ? 1.26 : .64), p = e.x > 0 ? 2.0 : (y > 0 ? 2.5 : 3.0), q = e.x > 0 ? (y > 0 ? 1.65 : 1.8) : 2.0;
    float d = (pow(x + 1e-4, p) + pow(v + 1e-4, q) - 1) / max(length(float2(p * pow(x + 1e-4, p - 1) / .97, q * pow(v + 1e-4, q - 1) / (y > 0 ? 1.26 : .64))), .6);      // how far it is from the rim
    float lid = side > 0 ? k.lids.x : k.lids.y, shut = e.y - lerp(-1.15, 1.0, lid); float3 skin = col; col = lerp(col, col * float3(.84, .62, .60), .50 * smoothstep(.32, .0, d));
    float2 g = float2(k.gaze.x * side - k.gaze.z, k.gaze.y) * float2(.46, .26) - float2(0, .05), c = e - g; float s = .49 * k.eyes.z, n = length(c) / s;
    float3 white = lerp(float3(.99, .98, .97), float3(.84, .81, .85), smoothstep(-.30, .0, d) * smoothstep(-.5, .7, e.y)), iris = lerp(lerp(k.iris.rgb * .55, k.iris.rgb * 1.6 + .05, smoothstep(.55, -.75, c.y / s)), k.iris.rgb * .28, smoothstep(.74, 1.0, n));
    white = lerp(white, iris, cover(n - 1, fw / s)); white = lerp(white, float3(.05, .03, .04), cover(n - .52, fw / s)); white = lerp(white, float3(1, 1, 1), cover(length(float2(c.x * side, c.y) - float2(.17, .07)) - .075, fw));
    float in1 = cover(max(d, shut), fw); col = lerp(col, skin * float3(.97, .87, .83), cover(d, fw)); col = lerp(col, white, in1); clear = max(clear, in1);
    col = lerp(col, float3(.34, .15, .18), cover(abs(shut) - .05, fw) * cover(d, fw) * smoothstep(.95, .7, lid));
    return lerp(col, float3(.34, .15, .18), cover(abs(d) - lerp(.022, .058, smoothstep(-.8, .1, e.y)), fw) * .92 * (y > 0 ? lerp(.25, 1.0, lid) : 1.0));
}
// `clear`: where it isn't skin, so that white stays white in the shade.
float3 face(float3 col, float l, float u, float aa, out float clear) {
    clear = 0;
    float side = l > 0 ? 1 : -1, x = abs(l), full = smoothstep(.5, 1.0, k.lips.z), pop = max(smoothstep(.56, .64, k.lips.z), smoothstep(.45, .55, k.headF.w));      // full: his cheeks are full of air. Then he stares, and his mouth is small and pinched
    col = lerp(col, float3(.96, .42, .34), .62 * k.extra.x * smoothstep(1.0, .05, length(float2(x - 12.8 + 1.6 * full, u + 14.2 + 2.6 * full) / float2(6.4 + .4 * full, 4.8))));      // rosy cheeks
    col = lerp(col, float3(.93, .40, .33), .46 * smoothstep(1.0, .0, length(float2(l, u + 11.8) / float2(3.6, 2.8))));                        // and a rosy nose
    col = lerp(col, col * float3(.55, .32, .30), .5 * cover(length(float2(x - 1.15, (u + 13.2) * 1.5)) - .36, aa * 1.6));
    float size = 6.1 * (side > 0 ? k.eyes.x : k.eyes.y), seen = smoothstep(-.16, .10, k.headF.z * .906 + k.headL.z * .423 * side); if (seen > .01) { float2 e = float2(x - 8.7 - .3 * full, u + 7.2) / size; float3 skin = col; float rest = clear; if (pop < .99) col = eye(skin, e, side, aa / size, clear); if (pop > .01) col = lerp(col, stare(skin, e, side, aa / size, rest), pop); col = lerp(skin, col, seen); clear = lerp(clear, rest, pop) * seen; }      // an eye on the far side doesn't peek around the head

    // Brows
    float t = clamp((x - 8.6) / 5.8, -1.0, 1.0), high = 1.9 + (side > 0 ? k.brows.x : k.brows.y), way = side > 0 ? k.brows.z : k.brows.w, y = high + way * 1.7 * t - 1.15 * t * t;
    float2 b = float2(max(abs(x - 8.6) - 5.8, 0.0), (u - y) / sqrt(1 + pow((way * 1.7 - 2.3 * t) / 5.8, 2))); col = lerp(col, float3(.13, .08, .08), .94 * seen * cover(length(b) - lerp(.74, .12, smoothstep(-.3, 1.1, t)) * smoothstep(-1.3, -.6, t), aa));

    // The mark on his forehead
    float mark = cone(float2(l, u), float2(0, 1.2), float2(.25, 3.9), 1.0, .12); col = lerp(col, float3(.80, .08, .07), cover(mark, aa)); col = lerp(col, float3(1, .62, .40), cover(abs(length(float2(l - .05, u - 1.3)) - .42) - .13, aa));

    // The mouth: a line, or everything between two lips
    float w = k.mouth.x, grin = clamp(k.lips.x - 2, 0.0, 1.0), m = (l - k.mouth.w * 3) / w, m2 = min(m * m, 1.0), o = k.mouth.z, arc = sqrt(1 - m2 * lerp(1.0, m2 * m2, grin)), base = -16.4 - 1.8 * full + 1.5 * grin + k.mouth.y * 1.5 * (m2 - .4) + k.lips.w * 1.5 * m, up = base + .9 * o * arc, down = base - 7.6 * o * arc;
    float in1 = max(max(u - up, down - u), (abs(m) - 1) * w), steep = sqrt(1 + pow(k.mouth.y * 3 * m / w, 2));
    if (k.lips.x > 3.5 && o > .02) {                                                // a friendly smile: round teeth, big in the middle and smaller to the sides, in a dark mouth with pointed corners
        float tall = 7.6 * o * pow(max(1 - m2, 0.0), .8), lack = .38 * smoothstep(.5, .42, o), v = abs(m), e = 2.6 * v + 1.4 * v * v; up = base; down = base - tall; if (m > 0 && e > 1) e = max(e - lack, 1.0);      // and when he says hello, one is missing
        float n = floor(e), r = (frac(e) - .5) * 2, n2 = floor((l - k.mouth.w * 3) / 2.4 + .5), r2 = (l - k.mouth.w * 3) / 1.2 - n2 * 2, long = min(2.3, 4.9 * o) * (1 - .16 * n) * sqrt(max(1 - pow(abs(r), 2.6), 0.0)), low = min(1.35, 2.2 * o) * (1 - .22 * abs(n2)) * sqrt(max(1 - r2 * r2, 0.0));
        float in2 = max(max(u - up, down - u) / sqrt(1 + pow((k.mouth.y * 3 * m + 5 * o * m) / w, 2)), (v - 1) * w), teeth = max(cover(up - u - long, aa) * step(.02, long) * step(e, 3.9) * step(v, .93), cover(u - down - low, aa) * step(abs(n2), lack > .01 ? 1.0 : 2.0));
        col = lerp(col, col * float3(.93, .62, .60), .85 * smoothstep(.95, .1, abs(u - down + .45)) * smoothstep(.98, .7, v)); float3 deep = lerp(float3(.13, .035, .045), float3(.97, .955, .93) * lerp(.78, 1.0, smoothstep(.0, 1.1, up - u)), teeth);
        col = lerp(col, deep, cover(in2, aa)); col = lerp(col, float3(.45, .16, .14), .75 * cover(abs(u - up) - .14, aa) * smoothstep(1.03, .97, v)); clear = max(clear, cover(in2, aa) * teeth);
    } else if (o > .02) {
        float wide = grin * smoothstep(.55, .85, o);                                      // laughing out loud: short round pegs with gaps, and a big soft tongue
        float3 deep = lerp(float3(.30, .05, .06), lerp(float3(.52, .12, .12), float3(.38, .08, .09), wide), smoothstep(-2.0, -7.0, u - up)); deep = lerp(deep, lerp(lerp(float3(.90, .42, .42), float3(.80, .20, .20), grin), float3(.97, .52, .52), wide), cover(length(float2(l - k.mouth.w * 3, (u - down) * 1.3 + .4 - 2.6 * grin + .8 * wide) / float2(w * lerp(.62, .42, grin), 3.2 * o + .4 + 1.0 * wide)) * 2 - 2, aa));
        float n = (l - k.mouth.w * 3) / 2.7 + .5, v = abs(frac(n) - .5) * 2, long = k.lips.x > 1.5 ? .5 * (up - down) - .10 : min(2.3, .42 * (up - down) + .3), sharp = lerp(lerp(4.0, 1.7, grin), 2.8, wide), cut = lerp(lerp(.22, .5, grin), .62, wide), gap = lerp(.95, .84, wide), edge = 1 - cut * pow(v, sharp); long = lerp(long, min(long, lerp(1.9, 1.35, wide) * arc + .1), grin);      // one tooth beside the other. In his widest grin they are small and pointed
        float teeth = min(1.0, k.lips.x) * cover(max(up - u - long * edge, (v - gap) * 1.35), aa); float v2 = abs(frac(n + .5) - .5) * 2;
        teeth = max(teeth, clamp(k.lips.x - 1, 0.0, 1.0) * cover(max(u - down - long * lerp(1.0, .62, wide) * (1 - cut * pow(v2, sharp)), (v2 - gap) * 1.35), aa));
        deep = lerp(deep, float3(1, .985, .95) * lerp(.80, 1.0, smoothstep(.0, 1.2, up - u)), teeth); col = lerp(col, deep, cover(in1, aa));
        clear = max(clear, cover(in1, aa) * teeth); col = lerp(col, float3(.55, .18, .16), cover(abs(in1) - .22, aa) * lerp(.9, .6, wide));
    } else col = lerp(col, lerp(float3(.45, .15, .14), float3(.60, .22, .20), full), cover(max(abs(u - base) / steep - lerp(.30, .13, full) * smoothstep(1.02, .75, abs(m)) - .06, (abs(m) - 1) * w), aa));
    if (full > .01) col = lerp(col, col * float3(.80, .56, .52), full * max(.55 * smoothstep(1.0, .1, length(float2(abs(l - k.mouth.w * 3) - w - .2, u - base + .1) / float2(.9, 1.3))), .24 * smoothstep(2.8, .0, abs(x - 5.4 - .06 * (u + 17) * (u + 17))) * smoothstep(4.2, 1.0, abs(u + 17.2))));      // a dimple at each end of it, and the folds where the cheeks begin
    if (k.lips.y > .02) {                                                           // the tongue hangs out
        float2 g = float2(l - k.mouth.w * 3 - .6, u - down); float long = 4.4 * k.lips.y, t = seg(g, float2(0, .8), float2(.3, -long + 2.2)) - 2.5; float3 red = lerp(float3(.96, .50, .50), float3(.80, .28, .32), .7 * cover(abs(g.x - .15) - .12, aa) * step(-long + 1.2, g.y));
        col = lerp(col, lerp(red * .72, red, smoothstep(.1, -.9, t)), cover(max(t, u - up + .2), aa));
    }
    if (k.extra.y > .02) {                                                          // tears: they stand in his eyes, and big drops run down his cheeks, one after the other
        float wet = k.extra.y, rim = length(float2((x - 8.7) / 1.08, (u + 7.2 - .18 * size) / .98)) / size, d = max(abs(rim - 1) * size - 1.0 * wet, u + 9.6), glint = 9; float2 at = float2(x, u);
        [unroll] for (int j = 0; j < 2; j++) {
            float go = frac(k.view.w * .75 + j * .5 + side * .13), fat = wet * smoothstep(1.0, .86, go), run = 1.5 + 9 * go * go; float2 from = float2(9.0 + 3.6 * j, -11.8 + 1.2 * j), to = from + float2(.16 * run, -run);
            d = min(d, cone(at, from, to, .75 * fat, 1.75 * fat) + 1.2 * (1 - fat)); glint = min(glint, length((at - to - float2(-.5, .5)) * float2(1, .7)) - .5 * fat);
        }
        float3 water = lerp(float3(.52, .90, .95), float3(.16, .62, .74), smoothstep(-.75, -.1, d)); water = lerp(water, float3(1, 1, 1), cover(glint, aa)); float on = cover(d, aa) * smoothstep(.02, .3, wet); col = lerp(col, water, .88 * on); clear = max(clear, on);
    }
    float2 lip = float2(l - k.mouth.w * 3, u - (down - 1.9)); return lerp(col, col * float3(.88, .74, .72), .55 * smoothstep(1.0, .2, length(lip / float2(w * .55, .8))));      // the shade under his lower lip
}

// ---- What the shapes are made of

static const float3 Key = float3(-.46, .60, .655);
float3 onHead(float3 at) { at -= k.headC.xyz; return float3(dot(at, k.headF.xyz), dot(at, k.headL.xyz), dot(at, k.headU.xyz)) / k.headC.w; }
float3 onBody(float3 at) { at -= k.bodyC.xyz; return float3(dot(at, k.bodyF.xyz), dot(at, k.bodyL.xyz), dot(at, k.bodyU.xyz)); }
// Below 0 where something is, above 0 where it was cut away: hair is open in front of the face, and the vest in front of the tummy.
float cut(int part, float3 at) {
    if (part == 1) {                                                                // hair, cut straight above the eyes
        float3 h = onHead(at); float l = abs(h.y), bangs = 4.3 + .004 * l * l + .8 * abs(frac(h.y * .29 + .1) - .5) * hash(float2(floor(h.y * .29 + .1), 5)), side = lerp(9.0, -3.5, smoothstep(.0, -8.0, h.z));
        return smin(bangs - h.z, h.x - side, 6);
    }
    float3 h = onBody(at); float open = h.x > 0 ? 2.5 + 9 * (k.bodyC.w - 1) + .020 * (h.z - 13) * (h.z - 13) - abs(h.y) : -1e2;       // the vest: open in front, and wider when his stomach is full, with a round neck and a straight hem
    return max(max(open, -h.z), h.z - 15.5);
}
float lotus(float2 q, float r, float aa) { float a = atan2(q.x, q.y + r * .45), l = length(q + float2(0, r * .45)); return cover(max(l - r * (.62 + .75 * abs(cos(a * 2.6))) * lerp(1.0, .62, smoothstep(.9, 1.9, abs(a))), .24 * r - l), aa) * step(abs(a), 2.1); }

// One of the two burning wheels: flames all around a glowing rim. k.wind points along the flames, which stay behind when he flies. ring.z: 0 = the wheel stands upright under a foot, 1 = it lies flat, and the flames rise from it like a crown.
// front: 1 = the half in front of him, -1 = the half behind him, with the glow inside. hole: 1 inside the wheel. A white edge there would fill it.
float4 burn(float2 p, float front, float aa, float4 ring, float4 ringA, float4 ringB, out float hole) {
    hole = 0;
    float2 w = p - ring.xy; float ea = length(ringA.xy), eb = max(length(ringB.xy), .05 * ea), time = k.view.w, tall = lerp(11, 15, ring.z) * ring.w; if (ring.w < .02 || abs(w.x) > ea + 24 || abs(w.y) > ea + 24) return float4(0, 0, 0, 0);
    float2 ax = ringA.xy / ea, ay = ringB.xy / max(length(ringB.xy), 1e-3), q = float2(dot(w, ax), dot(w, ay)), a = q / float2(ea, eb), b = tall * float2(dot(k.wind.xy, ax), dot(k.wind.xy, ay)) / float2(ea, eb);
    float flare = lerp(.62 * min(ring.w, 1.5), .22, ring.z), A = dot(b, b) - flare * flare, B = dot(a, b) + flare, C = dot(a, a) - 1; A = A < 0 ? min(A, -.05) : max(A, .05); float root = B * B - A * C, heat = 0;
    if (root > 0) [unroll] for (int i = -1; i <= 1; i += 2) {                       // a line of sight goes through these flames twice
        float up = (B + sqrt(root) * i) / A; if (up < 0 || up > 1.05) continue; float2 e = (a - b * up) / (1 + flare * up); if ((ringA.z * e.x + ringB.z * e.y) * front < 0) continue;
        float turn = atan2(e.y, e.x) / 6.28318 + ringA.w, most = 0;
        [unroll] for (int j = 0; j < 3; j++) {                                      // three rows of tongues, each at its own pace
            float m = 7 + 3 * j, x = frac(turn + 2 + sin(up * 5 - time * (8 + j) + j * 2.1) * .010 * up) * m, c = floor(x), v = abs(x - c - .5) * 2, beat = time * (1.9 + .6 * j) + hash(float2(c, j)) * 7;
            most = max(most, (.30 + .70 * hash(float2(c, floor(beat) + j * 31))) * sin(frac(beat) * 3.14159) * (1 - v * v));
        }
        most = (front > 0 ? .55 : 1) * max(most, .18); if (k.extra.z >= 0) most *= lerp(.35, 1.5, pow(1 - frac(k.extra.z - turn + ringA.w), 2.5)); heat = max(heat, 1 - up / most);
    }
    float2 n = nearest(q, float2(ea, eb)); float rim = length(q - n * float2(ea, eb)), r = length(a); if ((n.x * ringA.z + n.y * ringB.z) * front >= 0) heat = max(heat, 1.15 * smoothstep(1.9, .3, rim)); hole = smoothstep(1.02, .90, r);
    float3 c = lerp(float3(.89, .17, .03), float3(1, .48, .05), smoothstep(.06, .30, heat)); c = lerp(c, float3(1, .83, .20), smoothstep(.30, .62, heat)); c = lerp(c, float3(1, .98, .80), smoothstep(.75, 1.2, heat));
    float al = smoothstep(.0, .12, heat);
    if (front < 0 && r < 1) { float s = noise(float2(atan2(a.y, a.x) * 1.9099 + r * 5 + time * 3, r * 4 - time * 1.5)), g = smoothstep(.15, 1.0, r) * (.35 + .5 * s); float3 d = lerp(float3(1, .42, .05), float3(1, .80, .25), s * r); c = lerp(d, c, al); al = al + (1 - al) * g * lerp(.5, 1.0, ring.z); }
    return float4(c * al, al);
}
float4 fire(float2 p, float front, float aa, out float hole) {
    float h1, h2; float4 a = burn(p, front, aa, k.ring, k.ringA, k.ringB, h1), b = burn(p, front, aa, k.wheel, k.wheelA, k.wheelB, h2); hole = max(h1, h2); return a * (1 - b.a) + b;
}

float4 shade(float2 at) {
    float s = k.view.x, aa = 1.3 / s; float2 p = float2(at.x, k.view.y - at.y) / s; int n = int(k.view.z);
    float D = 1e3, rim0 = 1e3, thin = 0, best = -1e4, gd = 1e3, gz = -1e4, group = -1; float3 N = float3(0, 0, 1), O = float3(0, 0, 0), gn = N, go = O; int win = -1, gi = 0;
    [loop] for (int i = 0; i <= n; i++) {
        float4 r = reach[min(i, n - 1)]; float2 w = p - r.xy; if (i < n && dot(w, w) > r.z) continue;       // most shapes are far away from here
        Prim q = pr[min(i, n - 1)];
        if (i == n || q.info.w != group) {                                          // the shape before this one is complete
            D = min(D, gd); rim0 = min(rim0, gd + thin); if (gd < aa * .5 && gz > best) { best = gz; N = gn; O = go; win = gi; }
            if (i == n) break;
            group = q.info.w; gd = 1e3; gz = -1e4; thin = q.info.x == 6 && q.info.y == 12 ? .6 * k.edge.w : 0;      // the thin Huntian Ling has a thin white edge
        }
        float z; float3 m, o; float d = hit(q, p, z, m, o), soft = q.up.w; if (d > k.edge.w + 5) continue;
        if (q.info.z > .5) { float3 e = float3(p - m.xy * max(d, 0.0), z); d = max(d, q.info.z > 1.5 ? dot(e - q.b.xyz, normalize(q.b.xyz - q.a.xyz)) : cut(int(q.info.x), e)); if (d > aa) { gd = min(gd, d); continue; } }
        gd = smin(gd, d, soft);
        if (gz < -9e3) { gz = z; gn = m; go = o; gi = i; continue; }
        float h = soft < .01 ? 0 : max(1 - abs(z - gz) / soft, 0.0), part = z > gz ? 1 - h * h * .5 : h * h * .5;      // the nearer one, but close to each other they share
        if (z > gz) { gi = i; go = o; }
        gn = lerp(gn, m, part); gz = max(gz, z) + h * h * h * soft / 6;
    }

    float3 col = float3(1, 1, 1);
    if (win >= 0) {
        Prim q = pr[win]; int part = int(q.info.x); float kind = q.info.y; float3 P = float3(p, best); if (kind == 3 || kind == 12) N = N * float3(.32, .32, 1) + float3(-.10, .10, 0); N = normalize(float3(N.xy, max(N.z, 0.0)) + float3(0, 0, 1e-3)); float3 h = onHead(P), b = onBody(P);
        // What keeps the light away: everything that is near, and what stands between here and the lamp
        float open = 1, lit = 1;
        [loop] for (int i = 0; i < n; i++) {
            Prim c = pr[i]; if (c.info.w == q.info.w || c.b.w < -1.5) continue;
            float3 v = c.a.xyz - P; float r = c.a.w;
            if (c.b.w > -.5) { float3 ba = c.b.xyz - c.a.xyz; float t = clamp(-dot(v, ba) / max(dot(ba, ba), 1e-3), 0.0, 1.0); v += ba * t; r = lerp(c.a.w, c.b.w, t); } else r = c.sh.x;
            float l2 = max(dot(v, v), 1e-3), l = sqrt(l2), f = dot(v, N) / l, e = dot(v, Key), side = sqrt(max(l2 - e * e, 0.0));
            open *= 1 - .7 * clamp(f * .75 + .25, 0.0, 1.0) * min(r * r / l2, 1.0);
            if (e > 0) lit = min(lit, lerp(1.0, smoothstep(r * .5, r * 1.6, side), smoothstep(0.0, 3.0, e - r * .4) * smoothstep(60.0, 20.0, e) * smoothstep(-.5, .1, f)));
        }
        float wrap = clamp((dot(N, Key) + .5) / 1.5, 0.0, 1.0), sun = wrap * lerp(.64, 1.0, lit), rim = pow(max(1 - N.z, 0.0), 3.0), light = clamp(.54 * sqrt(open) + .68 * sun, 0.0, 1.15);
        float3 R = reflect(float3(0, 0, -1), N); float shine = max(dot(R, Key), 0.0); float3 dark = float3(.50, .42, .50), glow = float3(0, 0, 0);

        if (part == 0 || part == 7) {                                                // skin: warm where the light ends
            col = k.skin.rgb; float clear = 0; if (part == 7 && h.x > 0) col = face(col, h.y, h.z, aa / k.headC.w, clear); else if (kind == 1) col = lerp(lerp(col, float3(.95, .52, .44), .22), float3(.82, .40, .34), .60 * smoothstep(.70, .42, length(float2(O.y + .10, O.z * .9))) * step(0.0, O.x)); else if (kind == 2) col = lerp(col, float3(.72, .34, .28), .7 * smoothstep(.62, .80, O.x) * step(.05, O.z) * cover(abs(frac(O.y * 2.4 + .5) - .5) / 2.4 * 3 - .16, aa));
            dark = lerp(float3(.78, .54, .48), float3(.80, .78, .86), clear); glow = float3(1, .98, .94) * .10 * pow(shine, 14.0) + float3(.10, .02, .0) * smoothstep(.0, .5, light) * smoothstep(1.0, .5, light);
        } else if (part == 1) {                                                      // hair: fine strands, and a band of light across them
            float strand = h.x > 2 ? h.y * 1.5 : atan2(h.y, h.x) * 22, fine = smoothstep(1.2, 3.5, s * k.headC.w), n1 = lerp(.5, noise(float2(strand * 1.3, h.z * .12)), fine);
            float3 T = normalize(k.headU.xyz - N * dot(N, k.headU.xyz) + N * (n1 - .5) * .20), half1 = normalize(float3(-.28, .55, 1.1)); float th = dot(T, half1);
            col = k.hair.rgb * lerp(.88, 1.22, n1); dark = float3(.62, .60, .70); glow = float3(.34, .36, .44) * pow(max(1 - th * th, 0.0), 14.0) * smoothstep(.45, .98, dot(N, half1)) * lerp(.78, 1.0, n1) * open;
        } else if (part == 2) {                                                      // the vest: red silk with golden trimming and a white lotus
            float e = cut(2, P), hem = cover(-e - 1.05, aa); col = lerp(k.vest.rgb, k.sash.rgb * float3(1, .97, .85), hem); col = lerp(col, float3(.99, .93, .86), b.x > 0 ? lotus(float2(abs(b.y) - 6.1, b.z - 6.6), 1.9, aa) : lotus(float2(b.y, b.z - 7.4), 3.4, aa)); dark = lerp(float3(.55, .34, .42), float3(.74, .52, .40), hem); glow = float3(1, .75, .65) * .16 * pow(shine, 9.0);
        } else if (part == 3) {                                                      // trousers, with flames at the lower legs
            float a = atan2(dot(N, k.bodyL.xyz), dot(N, k.bodyF.xyz)), f = abs(frac(a * 1.25 + .2) - .5) * 2, t = kind == 1 ? O.x + .12 * sin(a * 5 + 1) - .52 + .50 * f * f : -1; col = lerp(k.cloth.rgb, lerp(float3(.95, .42, .10), float3(.80, .12, .08), smoothstep(.0, .28, t)), cover(-t * 9, aa)); dark = float3(.50, .38, .45); glow = float3(1, .8, .7) * .05 * pow(shine, 5.0);
        } else if (part == 4) { col = k.sash.rgb; dark = float3(.72, .46, .32); glow = float3(1, .95, .7) * .12 * pow(shine, 8.0); }
        else if (part == 5) { col = k.gold.rgb; dark = float3(.48, .30, .16); glow = float3(1, .92, .62) * (.75 * pow(shine, 26.0) + .18 * smoothstep(.2, .7, R.y)); }
        else if (part == 6) {
            col = float3(.84, .10, .09); dark = float3(.50, .28, .38); glow = float3(1, .7, .6) * .16 * pow(shine, 10.0);
            if (kind == 12) {                                                        // the Huntian Ling: flat cloth. q.up.x and q.up.y say how much of its bright side we see at both ends
                float2 along = normalize(q.b.xy - q.a.xy + float2(1e-4, 0)); float v = clamp(cross2(along, p - q.a.xy) / max(lerp(q.a.w, q.b.w, O.x), .3), -1.0, 1.0), turn = lerp(q.up.x, q.up.y, O.x);
                col = lerp(float3(.38, .02, .05), float3(.93, .15, .14), clamp(turn + .16 * v, 0.0, 1.0)); glow = float3(1, .62, .55) * .22 * smoothstep(.72, 1.05, turn + .30 * v);
            }
        }
        else {                                                                       // everything that has a colour of its own
            col = q.sh.yzw; dark = float3(.56, .48, .56); if (kind == 0 || kind == 3) glow = float3(1, 1, 1) * .08 * pow(shine, 8.0);
            else if (kind == 1) { dark = float3(.40, .30, .40); glow = float3(1, 1, 1) * (.70 * pow(shine, 40.0) + .16 * smoothstep(.45, .9, R.y) + .10 * pow(shine, 5.0)); }      // shiny, like candy
            else if (kind == 2) {                                                    // a glass, filled up to q.up.x
                float full = cover((O.x - q.up.x) * 14, .3) * smoothstep(.02, .07, O.x); col = lerp(float3(.84, .92, .96), lerp(col * float3(1, .82, .7), col, smoothstep(.0, .8, O.x)), full); col = lerp(col, float3(1, .84, .50), .8 * cover(abs(O.x - q.up.x) * 14 - .35, .3) * step(.1, q.up.x));
                dark = float3(.72, .66, .70); glow = float3(1, 1, 1) * (.55 * smoothstep(.10, .02, abs(N.x + .55)) + .25 * smoothstep(.05, .01, abs(N.x - .62)) + .3 * pow(shine, 30.0));
            } else if (kind == 4) { float2 e = O.xy; col = lerp(col, col * .62, .7 * cover(abs(e.y) - .07, .08) + .35 * cover(abs(frac((e.x + abs(e.y) * .6) * 3.2) - .5) - .10, .2)); col = lerp(col, float3(1, 1, 1), .35 * smoothstep(.2, 1.0, e.x)); }      // a feather
            else if (kind == 5) col = lerp(col, float3(.98, .96, .90), cover(abs(frac(O.x * 2.6 + atan2(dot(N, k.headF.xyz), dot(N, k.headL.xyz)) / 6.28318) - .5) - .13, .06));      // a party hat with a stripe around it
            else if (kind == 6) { col = col * lerp(.88, 1.04, noise(P.xy * 1.1 + 40)); dark = float3(.74, .74, .84); }      // fluff
            else if (kind == 7) { dark = float3(.9, .8, .7); glow = float3(1, 1, .9) * .12; }
            else if (kind == 8) { float a = atan2(O.y, O.x) / 6.28318, l = length(O.xy); col = lerp(lerp(col, float3(1, .93, .72), cover(l - .86, .1)), lerp(col, float3(1, .80, .35), .4), cover(l - .74, .08) * cover(.10 - abs(frac(a * 8) - .5) * l, .10)); dark = float3(.8, .66, .5); }      // a slice of orange
            else if (kind == 9) col = lerp(col, float3(.90, .16, .14), cover(abs(frac(O.x * 5) - .5) - .25, .08));      // a straw with stripes
            else if (kind == 10) {                                                   // wood: dark lines that wind around it
                float3 along = normalize(q.b.w > -.5 ? q.b.xyz - q.a.xyz : float3(0, 1, 0)), s1 = normalize(cross(along, float3(.1, .2, 1))); float turn = atan2(dot(N, s1), dot(N, cross(along, s1))) / 6.28318, len = dot(P - q.a.xyz, along), v = abs(frac(turn * 9 + len * .05 + .22 * sin(len * .33 + turn * 19)) - .5) * 2;
                col *= lerp(.52, 1.16, smoothstep(.02, .5, v)); dark = float3(.46, .36, .36); glow = float3(1, .9, .7) * .05 * pow(shine, 6.0);
            } else if (kind == 11) {                                                 // rope, and cloth that is wound around something
                float v = abs(frac(q.b.w > -.5 ? O.x * 7 + N.x * .22 : atan2(O.y, O.x) * 3.5 + N.z * .5) - .5) * 2; col *= lerp(.60, 1.08, smoothstep(.0, .55, v)); dark = float3(.54, .44, .42);
            }
        }
        col = col * lerp(dark, float3(1.06, 1.04, 1.01), smoothstep(.08, .98, light)) + glow + rim * .09 * open + float3(1, .42, .08) * .11 * min(k.ring.w, 1.5) * clamp(.35 - N.y, 0.0, 1.0) * smoothstep(52, 4, p.y - k.ring.y);
    }

    float hole; float4 f = fire(p, -1, aa, hole); float ow = k.edge.w, inside = win < 0 ? 0 : cover(D, aa), edge = cover(rim0 - ow, aa) * (1 - hole);
    float4 c = float4(0, 0, 0, max(k.extra.w * smoothstep(1.15, .35, length((p - k.wind.zw) / float2(22, 9.5))), .10 * smoothstep(ow + 3.5, ow, rim0) * (1 - hole)));
    c = c * (1 - edge) + float4(k.edge.rgb, 1) * edge; c = c * (1 - f.a) + f;
    c = c * (1 - inside) + float4(clamp(col, 0.0, 1.0), 1) * inside; f = fire(p, 1, aa, hole); if (win >= 0 && !(int(pr[win].info.x) == 5 && pr[win].info.y == 1)) f *= 1 - inside;       // a colour brighter than white would turn into another one at a soft edge
    return c * (1 - f.a) + f;
}
float4 fs(float4 pos : SV_Position) : SV_Target {
    float4 c = shade(pos.xy); float3 e = fwidth(c.rgb);
    if (max(e.x, max(e.y, e.z)) < .06) return c;
    return (shade(pos.xy + float2(-.125, -.375)) + shade(pos.xy + float2(.375, -.125)) + shade(pos.xy + float2(-.375, .125)) + shade(pos.xy + float2(.125, .375))) * .25;
}
