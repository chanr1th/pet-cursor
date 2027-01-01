using System;
using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Imaging;
using System.IO;
using System.Reflection;
using System.Runtime.InteropServices;
using System.Text;

/// A picture in memory that both the GPU copy and GDI+ can write to. Premultiplied, top row first.
sealed class Surface : IDisposable
{
    public readonly int w, h; public readonly IntPtr bits, dc; public readonly Bitmap bmp;
    readonly IntPtr dib, old;
    public Surface(int w, int h)
    {
        this.w = w; this.h = h; dc = Native.CreateCompatibleDC(IntPtr.Zero);
        var bi = new Native.BITMAPINFO { size = 40, w = w, h = -h, planes = 1, bpp = 32 };
        dib = Native.CreateDIBSection(dc, ref bi, 0, out bits, IntPtr.Zero, 0);
        if (dib == IntPtr.Zero) throw new InvalidOperationException("Windows could not make a picture of " + w + " x " + h);
        old = Native.SelectObject(dc, dib); bmp = new Bitmap(w, h, w * 4, PixelFormat.Format32bppPArgb, bits);
    }
    public unsafe void Clear() { var p = (uint*)bits; for (int i = 0; i < w * h; i++) p[i] = 0; }
    public void Dispose() { bmp.Dispose(); Native.SelectObject(dc, old); Native.DeleteObject(dib); Native.DeleteDC(dc); }
}

/// Draws the cat with Direct3D 11, which every Windows 10 and 11 has. Without a graphics card it falls back to the processor.
sealed unsafe class Renderer
{
    static Renderer shared; static readonly object gate = new object();
    public static Renderer Shared { get { lock (gate) return shared ?? (shared = new Renderer()); } }
    public bool Software { get; private set; }
    /// As many shapes as a person can have, together with a flying pig and a long silk. Animals have at most 100.
    public const int Most = 230;

    IntPtr dev, ctx, vs, ps, pug, folds, person, cbU, cbP, cbL, cbR;
    sealed class Target { public int w, h; public IntPtr tex, rtv, staging; public long used; }
    readonly List<Target> targets = new List<Target>(); long clock;

    [StructLayout(LayoutKind.Sequential)] struct Tex2D { public int w, h, mips, array, format, sampleCount, sampleQuality, usage, bind, cpu, misc; }
    [StructLayout(LayoutKind.Sequential)] struct Buf { public int size, usage, bind, cpu, misc, stride; }
    [StructLayout(LayoutKind.Sequential)] struct Mapped { public IntPtr data; public int row, depth; }
    [StructLayout(LayoutKind.Sequential)] struct Viewport { public float x, y, w, h, min, max; }

    [DllImport("d3d11.dll")] static extern int D3D11CreateDevice(IntPtr adapter, int type, IntPtr sw, uint flags, IntPtr levels, uint nLevels, uint sdk, out IntPtr dev, out int level, out IntPtr ctx);

    static void* Fn(IntPtr o, int i) => (*(void***)o)[i];
    static void Ok(int hr, string what) { if (hr < 0) throw new InvalidOperationException(what + " failed (0x" + hr.ToString("X8") + ")"); }
    static void Release(ref IntPtr p) { if (p != IntPtr.Zero) { Marshal.Release(p); p = IntPtr.Zero; } }

    Renderer() { Create(); }
    void Create()
    {
        // 1 = graphics card, 5 = WARP, Windows' own software renderer
        int hr = D3D11CreateDevice(IntPtr.Zero, 1, IntPtr.Zero, 0x20, IntPtr.Zero, 0, 7, out dev, out _, out ctx);
        Software = hr < 0;
        if (hr < 0) Ok(D3D11CreateDevice(IntPtr.Zero, 5, IntPtr.Zero, 0x20, IntPtr.Zero, 0, 7, out dev, out _, out ctx), "Starting Direct3D 11");
        vs = Shader(12, "cat.vs", "Vertex shader"); ps = Shader(15, "cat.fs", "Pixel shader"); pug = Shader(15, "cat.pug", "The pug's pixel shader"); folds = Shader(15, "cat.pugFolds", "The pixel shader for a pug with folds"); person = Shader(15, "person.fs", "The pixel shader for people");
        cbU = Buffer(sizeof(Uniforms)); cbP = Buffer(sizeof(Prim) * Most); cbL = Buffer(sizeof(Look)); cbR = Buffer(sizeof(V4) * Most);
    }
    void Reset()        // the graphics driver was updated or crashed: start over
    {
        foreach (var t in targets) Free(t);
        targets.Clear(); Release(ref cbU); Release(ref cbP); Release(ref cbL); Release(ref cbR); Release(ref vs); Release(ref ps); Release(ref pug); Release(ref folds); Release(ref person); Release(ref ctx); Release(ref dev); Create();
    }
    /// One part of cat.hlsl or person.hlsl. It was compiled when the app was built, see PetCursor.csproj.
    IntPtr Shader(int make, string part, string what)
    {
        byte[] code; using (var r = Assembly.GetExecutingAssembly().GetManifestResourceStream(part)) using (var m = new MemoryStream()) { r.CopyTo(m); code = m.ToArray(); }
        IntPtr s; fixed (byte* c = code) Ok(((delegate* unmanaged[Stdcall]<IntPtr, byte*, IntPtr, IntPtr, IntPtr*, int>)Fn(dev, make))(dev, c, (IntPtr)code.Length, IntPtr.Zero, &s), what);
        return s;
    }
    IntPtr Buffer(int size)
    {
        var d = new Buf { size = (size + 15) / 16 * 16, bind = 4 }; IntPtr p;
        Ok(((delegate* unmanaged[Stdcall]<IntPtr, Buf*, IntPtr, IntPtr*, int>)Fn(dev, 3))(dev, &d, IntPtr.Zero, &p), "Buffer"); return p;
    }
    static void Free(Target t) { Release(ref t.rtv); Release(ref t.tex); Release(ref t.staging); }
    Target For(int w, int h)
    {
        var t = targets.Find(x => x.w == w && x.h == h);
        if (t == null)
        {
            if (targets.Count >= 6) { targets.Sort((a, b) => a.used.CompareTo(b.used)); Free(targets[0]); targets.RemoveAt(0); }
            t = new Target { w = w, h = h }; IntPtr p;
            var make = (delegate* unmanaged[Stdcall]<IntPtr, Tex2D*, IntPtr, IntPtr*, int>)Fn(dev, 5);
            var d = new Tex2D { w = w, h = h, mips = 1, array = 1, format = 87, sampleCount = 1, bind = 0x20 };       // BGRA, render target
            Ok(make(dev, &d, IntPtr.Zero, &p), "Texture"); t.tex = p;
            d.usage = 3; d.bind = 0; d.cpu = 0x20000;                                                                  // staging, readable
            Ok(make(dev, &d, IntPtr.Zero, &p), "Readback texture"); t.staging = p;
            Ok(((delegate* unmanaged[Stdcall]<IntPtr, IntPtr, IntPtr, IntPtr*, int>)Fn(dev, 9))(dev, t.tex, IntPtr.Zero, &p), "Render target"); t.rtv = p;
            targets.Add(t);
        }
        t.used = ++clock; return t;
    }

    /// Fills the surface with one frame. `ox`, `oy` is the canvas point at the bottom left corner.
    public void Draw(RigFrame f, Surface to, float scale, float ox = 0, float oy = 0)
    {
        lock (this)
        {
            if (!Try(f, to, scale, ox, oy)) { Reset(); if (!Try(f, to, scale, ox, oy)) throw new InvalidOperationException("The graphics driver stopped responding"); }
        }
    }
    /// Where a shape of a person is in the picture, and the square of how far away it still matters. With this the shader passes over most shapes at once, which makes people a third quicker to draw.
    public static V4 Reach(Prim q, float more)
    {
        bool cone = q.b.w > -0.5f; float x = cone ? (q.a.x + q.b.x) / 2 : q.a.x, y = cone ? (q.a.y + q.b.y) / 2 : q.a.y, b = new V3(q.b.x, q.b.y, q.b.z).Length, up = new V3(q.up.x, q.up.y, q.up.z).Length;
        float wide = more + (cone ? new V3(q.b.x - x, q.b.y - y, 0).Length + Math.Max(q.a.w, q.b.w) : q.b.w < -1.5f ? b + q.a.w : Math.Max(Math.Max(b, up), q.a.w));
        return new V4(x, y, wide * wide, 0);
    }
    /// Only for the tests: draws the empty part around a person as well.
    public bool whole;
    /// The part of the picture that a person fills, with the wheels, their flames and the shadow. The rest is empty, and looking for shapes there would take a sixth of the time.
    static Viewport Filled(ref Look l, V4* re, int n, float scale, int w, int h)
    {
        float x0 = 1e9f, y0 = 1e9f, x1 = -1e9f, y1 = -1e9f;
        void Add(float x, float y, float rx, float ry) { x0 = Math.Min(x0, x - rx); x1 = Math.Max(x1, x + rx); y0 = Math.Min(y0, y - ry); y1 = Math.Max(y1, y + ry); }
        for (int i = 0; i < n; i++) { float r = (float)Math.Sqrt(re[i].z); Add(re[i].x, re[i].y, r, r); }
        foreach (var (ring, a) in new[] { (l.ring, l.ringA), (l.wheel, l.wheelA) }) if (ring.w >= 0.02f) { float r = (float)Math.Sqrt(a.x * a.x + a.y * a.y) + 24; Add(ring.x, ring.y, r, r); }      // as far as burn() in person.hlsl looks
        if (l.extra.w > 0) Add(l.wind.z, l.wind.w, 25.3f, 11);      // the shadow on the ground
        float left = Math.Max(0, (float)Math.Floor(x0 * scale) - 1), top = Math.Max(0, (float)Math.Floor(h - y1 * scale) - 1), right = Math.Min(w, (float)Math.Ceiling(x1 * scale) + 1), low = Math.Min(h, (float)Math.Ceiling(h - y0 * scale) + 1);
        left -= left % 2; top -= top % 2;      // the shader compares pixels in pairs: start with a whole one
        return new Viewport { x = left, y = top, w = Math.Max(1, right - left), h = Math.Max(1, low - top), max = 1 };
    }
    bool Try(RigFrame f, Surface to, float scale, float ox, float oy)
    {
        var u = f.u; var l = f.look; int n = Math.Min(f.person ? Most : 100, f.prims.Count);
        u.view.x = l.view.x = scale; u.view.y = l.view.y = to.h; u.view.z = l.view.z = n; u.headC.x -= ox; u.headC.y -= oy;
        l.headC.x -= ox; l.headC.y -= oy; l.bodyC.x -= ox; l.bodyC.y -= oy; l.ring.x -= ox; l.ring.y -= oy; l.wheel.x -= ox; l.wheel.y -= oy; l.wind.z -= ox; l.wind.w -= oy;
        Prim* pr = stackalloc Prim[Most]; V4* re = stackalloc V4[Most];
        for (int i = 0; i < n; i++)
        {
            var q = f.prims[i]; q.a.x -= ox; q.a.y -= oy;
            if (!f.person || q.b.w >= 0) { q.b.x -= ox; q.b.y -= oy; } if (!f.person) { q.sh.x -= ox; q.sh.y -= oy; q.sh.z -= ox; q.sh.w -= oy; }        // the balls and hoops of a person have their size there, and a colour
            pr[i] = q; if (f.person) re[i] = Reach(q, l.edge.w + 5);
        }
        Target t; try { t = For(to.w, to.h); } catch (InvalidOperationException) { return false; }
        var update = (delegate* unmanaged[Stdcall]<IntPtr, IntPtr, uint, IntPtr, void*, uint, uint, void>)Fn(ctx, 48);
        if (f.person) { update(ctx, cbL, 0, IntPtr.Zero, &l, 0, 0); update(ctx, cbR, 0, IntPtr.Zero, re, 0, 0); } else update(ctx, cbU, 0, IntPtr.Zero, &u, 0, 0); update(ctx, cbP, 0, IntPtr.Zero, pr, 0, 0);
        IntPtr rtv = t.rtv; IntPtr* cbs = stackalloc IntPtr[3]; cbs[0] = f.person ? cbL : cbU; cbs[1] = cbP; cbs[2] = cbR;
        var v = new Viewport { w = to.w, h = to.h, max = 1 };
        if (f.person && !whole) { v = Filled(ref l, re, n, scale, to.w, to.h); V4 none = default; ((delegate* unmanaged[Stdcall]<IntPtr, IntPtr, float*, void>)Fn(ctx, 50))(ctx, t.rtv, (float*)&none); }
        ((delegate* unmanaged[Stdcall]<IntPtr, uint, IntPtr*, IntPtr, void>)Fn(ctx, 33))(ctx, 1, &rtv, IntPtr.Zero);
        ((delegate* unmanaged[Stdcall]<IntPtr, uint, Viewport*, void>)Fn(ctx, 44))(ctx, 1, &v);
        ((delegate* unmanaged[Stdcall]<IntPtr, int, void>)Fn(ctx, 24))(ctx, 4);
        ((delegate* unmanaged[Stdcall]<IntPtr, IntPtr, IntPtr, uint, void>)Fn(ctx, 11))(ctx, vs, IntPtr.Zero, 0);
        ((delegate* unmanaged[Stdcall]<IntPtr, IntPtr, IntPtr, uint, void>)Fn(ctx, 9))(ctx, f.person ? person : u.p3.w > 3 ? folds : u.p3.w > 1 ? pug : ps, IntPtr.Zero, 0);
        ((delegate* unmanaged[Stdcall]<IntPtr, uint, uint, IntPtr*, void>)Fn(ctx, 16))(ctx, 0, 3, cbs);
        ((delegate* unmanaged[Stdcall]<IntPtr, uint, uint, void>)Fn(ctx, 13))(ctx, 3, 0);
        ((delegate* unmanaged[Stdcall]<IntPtr, IntPtr, IntPtr, void>)Fn(ctx, 47))(ctx, t.staging, t.tex);
        Mapped m;
        if (((delegate* unmanaged[Stdcall]<IntPtr, IntPtr, uint, int, uint, Mapped*, int>)Fn(ctx, 14))(ctx, t.staging, 0, 1, 0, &m) < 0) return false;
        for (int y = 0; y < to.h; y++) System.Buffer.MemoryCopy((byte*)m.data + y * m.row, (byte*)to.bits + y * to.w * 4, to.w * 4, to.w * 4);
        ((delegate* unmanaged[Stdcall]<IntPtr, IntPtr, uint, void>)Fn(ctx, 15))(ctx, t.staging, 0);
        return true;
    }
}
