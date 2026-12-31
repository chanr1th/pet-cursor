using System;
using System.Linq;
using System.Runtime.InteropServices;

static class Native
{
    [StructLayout(LayoutKind.Sequential)] public struct BITMAPINFO { public int size, w, h; public short planes, bpp; public int compression, image, xppm, yppm, used, important, color; }
    [StructLayout(LayoutKind.Sequential)] public struct POINT { public int x, y; }
    [StructLayout(LayoutKind.Sequential)] public struct SIZE { public int w, h; }
    [StructLayout(LayoutKind.Sequential)] public struct RECT { public int l, t, r, b; }
    [StructLayout(LayoutKind.Sequential, Pack = 1)] public struct BLEND { public byte op, flags, alpha, format; }
    [StructLayout(LayoutKind.Sequential)] public struct MSG { public IntPtr hwnd; public uint message; public IntPtr w, l; public uint time; public POINT p; public uint extra; }
    [StructLayout(LayoutKind.Sequential)] public struct CURSORINFO { public int size, flags; public IntPtr cursor; public POINT p; }
    [StructLayout(LayoutKind.Sequential)] public struct RAWDEVICE { public ushort page, usage; public int flags; public IntPtr target; }
    [StructLayout(LayoutKind.Sequential)] public struct LASTINPUT { public int size; public uint time; }
    [StructLayout(LayoutKind.Sequential)] public struct GUITHREAD { public int size, flags; public IntPtr active, focus, capture, menuOwner, moveSize, caret; public RECT rc; }
    [StructLayout(LayoutKind.Sequential)] public struct ICONINFO { public bool icon; public int x, y; public IntPtr mask, color; }
    [StructLayout(LayoutKind.Sequential)] public struct MOUSEINPUT { public IntPtr type; public int dx, dy, data, flags, time; public IntPtr extra; }
    [StructLayout(LayoutKind.Sequential)] public struct MONITORINFO { public int size; public RECT all, work; public int flags; }

    [DllImport("gdi32.dll")] public static extern IntPtr CreateCompatibleDC(IntPtr dc);
    [DllImport("gdi32.dll")] public static extern IntPtr AddFontMemResourceEx(IntPtr font, int size, IntPtr reserved, out int count);
    [DllImport("gdi32.dll")] public static extern IntPtr CreateDIBSection(IntPtr dc, ref BITMAPINFO bi, uint usage, out IntPtr bits, IntPtr section, uint offset);
    [DllImport("gdi32.dll")] public static extern IntPtr SelectObject(IntPtr dc, IntPtr o);
    [DllImport("gdi32.dll")] public static extern bool DeleteObject(IntPtr o);
    [DllImport("gdi32.dll")] public static extern bool DeleteDC(IntPtr dc);
    [DllImport("gdi32.dll")] public static extern bool GdiFlush();
    [DllImport("gdi32.dll")] public static extern IntPtr CreateBitmap(int w, int h, uint planes, uint bpp, byte[] bits);

    [DllImport("user32.dll")] public static extern void DisableProcessWindowsGhosting();
    [DllImport("user32.dll", SetLastError = true)] public static extern bool UpdateLayeredWindow(IntPtr h, IntPtr screen, ref POINT at, ref SIZE size, IntPtr src, ref POINT from, int key, ref BLEND b, int flags);
    [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int how);
    [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr h, IntPtr after, int x, int y, int w, int ht, int flags);
    [DllImport("user32.dll")] public static extern bool PeekMessage(out MSG m, IntPtr h, uint a, uint b, uint remove);
    [DllImport("user32.dll")] public static extern bool TranslateMessage(ref MSG m);
    [DllImport("user32.dll")] public static extern IntPtr DispatchMessage(ref MSG m);
    [DllImport("user32.dll")] public static extern bool GetCursorPos(out POINT p);
    [DllImport("user32.dll")] public static extern bool GetCursorInfo(ref CURSORINFO c);
    [DllImport("user32.dll")] public static extern IntPtr LoadCursor(IntPtr inst, IntPtr name);
    [DllImport("user32.dll", SetLastError = true)] public static extern bool SetSystemCursor(IntPtr cursor, uint id);
    [DllImport("user32.dll")] public static extern IntPtr CreateIconIndirect(ref ICONINFO i);
    [DllImport("user32.dll")] public static extern bool DestroyIcon(IntPtr i);
    [DllImport("user32.dll")] public static extern bool DrawIconEx(IntPtr dc, int x, int y, IntPtr icon, int w, int h, int step, IntPtr brush, int flags);
    [DllImport("user32.dll", SetLastError = true)] public static extern bool SystemParametersInfo(uint a, uint b, IntPtr c, uint d);
    [DllImport("user32.dll")] public static extern short GetAsyncKeyState(int k);
    [DllImport("user32.dll")] public static extern int GetSystemMetrics(int i);
    [DllImport("user32.dll", SetLastError = true)] public static extern bool RegisterRawInputDevices(RAWDEVICE[] d, int n, int size);
    [DllImport("user32.dll")] public static extern int GetRawInputData(IntPtr h, int cmd, byte[] data, ref int size, int header);
    [DllImport("user32.dll")] public static extern bool GetLastInputInfo(ref LASTINPUT l);
    [DllImport("user32.dll")] public static extern bool GetGUIThreadInfo(uint thread, ref GUITHREAD g);
    [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
    [DllImport("user32.dll")] public static extern IntPtr OpenInputDesktop(int flags, bool inherit, uint access);
    [DllImport("user32.dll")] public static extern bool CloseDesktop(IntPtr d);
    [DllImport("kernel32.dll")] public static extern IntPtr OpenProcess(uint access, bool inherit, uint pid);
    [DllImport("kernel32.dll")] public static extern IntPtr GetCurrentProcess();
    [DllImport("kernel32.dll")] public static extern bool CloseHandle(IntPtr h);
    [DllImport("advapi32.dll")] public static extern bool OpenProcessToken(IntPtr process, uint access, out IntPtr token);
    [DllImport("advapi32.dll")] public static extern bool GetTokenInformation(IntPtr token, int what, out int value, int size, out int used);
    [DllImport("user32.dll")] public static extern IntPtr MonitorFromPoint(POINT p, int flags);
    [DllImport("user32.dll")] public static extern bool GetMonitorInfo(IntPtr m, ref MONITORINFO i);
    [DllImport("user32.dll", SetLastError = true)] public static extern bool RegisterHotKey(IntPtr h, int id, int mods, int key);
    [DllImport("user32.dll")] public static extern bool UnregisterHotKey(IntPtr h, int id);
    [DllImport("user32.dll", SetLastError = true)] public static extern int SendInput(int n, MOUSEINPUT[] i, int size);
    [DllImport("shcore.dll")] public static extern int GetDpiForMonitor(IntPtr m, int type, out uint x, out uint y);
    [DllImport("dwmapi.dll")] public static extern int DwmFlush();
    [DllImport("shell32.dll")] public static extern int SHQueryUserNotificationState(out int state);
    [DllImport("winmm.dll")] public static extern uint timeBeginPeriod(uint ms);

    public static double Scale(POINT p) => GetDpiForMonitor(MonitorFromPoint(p, 2), 0, out var x, out _) == 0 && x > 0 ? x / 96.0 : 1;
}

/// How much of the mouse Windows lets us hear right now.
enum Hearing { all, administrator, elsewhere }     // elsewhere: the permission, lock or sign-in screen
static class Reach
{
    static readonly bool weAreAdministrator = Administrator(Native.GetCurrentProcess()); static uint lastPid; static bool lastAnswer;
    public static Hearing Now()
    {
        var d = Native.OpenInputDesktop(0, false, 1); if (d == IntPtr.Zero) return Hearing.elsewhere; Native.CloseDesktop(d);
        if (weAreAdministrator) return Hearing.all;
        Native.GetWindowThreadProcessId(Native.GetForegroundWindow(), out uint pid); if (pid == 0) return Hearing.all;
        if (pid != lastPid)
        {
            var p = Native.OpenProcess(0x1000, false, pid); lastAnswer = p == IntPtr.Zero || Administrator(p); lastPid = pid;
            if (p != IntPtr.Zero) Native.CloseHandle(p);
        }
        return lastAnswer ? Hearing.administrator : Hearing.all;
    }
    /// Being refused an answer also means the program stands above us.
    static bool Administrator(IntPtr process)
    {
        if (!Native.OpenProcessToken(process, 8, out var t)) return true;
        try { return !Native.GetTokenInformation(t, 20, out int on, 4, out _) || on != 0; } finally { Native.CloseHandle(t); }
    }
}

/// Swaps Windows' arrow for a dot, for the light of a laser, for the tip of a spear, or for nothing. Text, hand and resize pointers carry meaning, so those stay as they are.
static class SystemPointer
{
    static readonly uint[] Ids = { 32512, 32650 };      // the arrow, and the arrow with a spinner
    public static readonly IntPtr Arrow = Native.LoadCursor(IntPtr.Zero, (IntPtr)32512), Starting = Native.LoadCursor(IntPtr.Zero, (IntPtr)32650), Wait = Native.LoadCursor(IntPtr.Zero, (IntPtr)32514);
    static readonly object gate = new object(); static bool changed;

    /// `look`: dot, laser, spear or none.
    public static void Replace(string look, double scale)
    {
        lock (gate)
        {
            foreach (var id in Ids) { var c = Make(look, scale); if (c != IntPtr.Zero && !Native.SetSystemCursor(c, id)) Native.DestroyIcon(c); }    // Windows takes over the cursor it is given
            changed = true;
        }
    }
    public static void Restore(bool force = false) { lock (gate) { if (!changed && !force) return; Native.SystemParametersInfo(0x57, 0, IntPtr.Zero, 0); changed = false; } }   // reload the user's own set

    /// The Fire-tipped Spear as he holds it, with a shorter shaft: a golden blade with two barbs, a red tassel and a silver shaft. It points up and to the left like an arrow. The point itself is at (m, m).
    static void Spear(System.Drawing.Graphics g, float m, float k)
    {
        System.Drawing.PointF At(float along, float aside) => new System.Drawing.PointF(m + (along + aside) * 0.7071f * k, m + (along - aside) * 0.7071f * k);
        using (var blade = new System.Drawing.Drawing2D.GraphicsPath()) using (var barbs = new System.Drawing.Drawing2D.GraphicsPath { FillMode = System.Drawing.Drawing2D.FillMode.Winding })
        {
            blade.AddBezier(At(0, 0), At(2.6f, 0.5f), At(3.6f, 3.4f), At(7, 2.8f)); blade.AddBezier(At(7, 2.8f), At(8.6f, 2.5f), At(9.4f, 1.6f), At(10.5f, 1.1f)); blade.AddLine(At(10.5f, 1.1f), At(10.5f, -1.1f)); blade.AddBezier(At(10.5f, -1.1f), At(9.4f, -1.6f), At(8.6f, -2.5f), At(7, -2.8f)); blade.AddBezier(At(7, -2.8f), At(3.6f, -3.4f), At(2.6f, -0.5f), At(0, 0)); blade.CloseFigure();
            foreach (int s in new[] { 1, -1 }) { barbs.AddBezier(At(5.6f, 5 * s), At(7.4f, 3.8f * s), At(8, 2.6f * s), At(8.4f, 0)); barbs.AddLine(At(8.4f, 0), At(11.4f, 0)); barbs.AddBezier(At(11.4f, 0), At(10.8f, 2.6f * s), At(8.6f, 4.4f * s), At(5.6f, 5 * s)); barbs.CloseFigure(); }
            // Everything three times: a white edge, so that it can be seen on everything, a thin dark one for white windows, and then the colours
            for (int i = 0; i < 3; i++)
            {
                float more = i == 0 ? 2.4f : i == 1 ? 0.8f : 0; string Dye(string dark, string hex) => i == 0 ? "FFFFFF" : i == 1 ? dark : hex;
                void Line(string hex, float a, float a2, float b, float b2, float wide) { using (var p = new System.Drawing.Pen(Style.Rgb(hex), (wide + more) * k) { StartCap = System.Drawing.Drawing2D.LineCap.Round, EndCap = System.Drawing.Drawing2D.LineCap.Round }) g.DrawLine(p, At(a, a2), At(b, b2)); }
                void Fill(string hex, System.Drawing.Drawing2D.GraphicsPath p) { using (var b = new System.Drawing.SolidBrush(Style.Rgb(hex))) g.FillPath(b, p); if (i < 2) using (var e = new System.Drawing.Pen(Style.Rgb(hex), more * k) { LineJoin = System.Drawing.Drawing2D.LineJoin.Round }) g.DrawPath(e, p); }
                Line(Dye("868DA0", "E9EBF1"), 13, 0, 23.2f, 0, 1.7f); Line(Dye("8E0F0D", "E31B18"), 13, 0.5f, 16.8f, 1.5f, 2.3f); Line(Dye("8E0F0D", "E31B18"), 13, -0.5f, 17.6f, -1.3f, 2.3f);
                Fill(Dye("9A5F0E", "E99A1F"), barbs); Fill(Dye("9A5F0E", "F4AE2C"), blade); Line(Dye("9A5F0E", "F4AE2C"), 10.6f, 0, 12, 0, 2.4f);
            }
            using (var light = new System.Drawing.Pen(Style.Rgb("FFE27A"), 0.9f * k) { StartCap = System.Drawing.Drawing2D.LineCap.Round, EndCap = System.Drawing.Drawing2D.LineCap.Round }) g.DrawBezier(light, At(3, 0.3f), At(4.4f, 0.8f), At(5.6f, 1.5f), At(7.6f, 1.2f));      // it shines
        }
    }
    /// Around (m, m), and never wider than twice `room`.
    public static void Draw(System.Drawing.Graphics g, string look, float m, float scale, float room)
    {
        g.SmoothingMode = System.Drawing.Drawing2D.SmoothingMode.AntiAlias; void Disc(string hex, float r) { using (var b = new System.Drawing.SolidBrush(Style.Rgb(hex))) g.FillEllipse(b, m - r, m - r, 2 * r, 2 * r); }
        if (look == "dot") { Disc("FFFFFF", 4.5f * scale); Disc("404040", 3 * scale); }
        if (look == "spear") Spear(g, m, Math.Min(1.6f * scale, room / 18.5f));
        if (look != "laser") return;
        float glow = Math.Min(room, 11 * scale); var red = Style.Rgb("FF3B30");
        using (var p = new System.Drawing.Drawing2D.GraphicsPath())
        {
            p.AddEllipse(m - glow, m - glow, 2 * glow, 2 * glow);
            using (var b = new System.Drawing.Drawing2D.PathGradientBrush(p) { CenterPoint = new System.Drawing.PointF(m, m), InterpolationColors = new System.Drawing.Drawing2D.ColorBlend(4) { Positions = new[] { 0, 0.45f, 0.7f, 1 }, Colors = new[] { 0, 30, 95, 190 }.Select(a => System.Drawing.Color.FromArgb(a, red)).ToArray() } }) g.FillPath(b, p);
        }
        Disc("FF2A20", 3.7f * scale); Disc("FFE4DE", 1.7f * scale);
    }
    public static IntPtr Make(string look, double scale)
    {
        int n = Math.Max(32, Native.GetSystemMetrics(13));
        using (var s = new Surface(n, n))
        {
            s.Clear();
            float at = look == "spear" ? Math.Min(n / 2, (int)Math.Ceiling(3 * scale)) : n / 2f;      // a spear lies to one side of its point, so the point is in the corner
            using (var g = System.Drawing.Graphics.FromImage(s.bmp)) Draw(g, look, at, (float)scale, look == "spear" ? n - at : at - 1);
            var pixels = new byte[n * n * 4]; Marshal.Copy(s.bits, pixels, 0, pixels.Length);
            for (int i = 0; i < pixels.Length; i += 4) { int a = pixels[i + 3]; if (a > 0 && a < 255) for (int j = i; j < i + 3; j++) pixels[j] = (byte)Math.Min(255, (pixels[j] * 255 + a / 2) / a); }      // a pointer wants its colours not yet mixed with how clear they are, or soft light turns into a grey smudge
            int row = (n + 15) / 16 * 2; var mask = new byte[row * n]; for (int i = 0; i < mask.Length; i++) mask[i] = 255;
            var info = new Native.ICONINFO { x = (int)at, y = (int)at, mask = Native.CreateBitmap(n, n, 1, 1, mask), color = Native.CreateBitmap(n, n, 1, 32, pixels) };
            var c = Native.CreateIconIndirect(ref info); Native.DeleteObject(info.mask); Native.DeleteObject(info.color); return c;
        }
    }
    /// What the arrow looks like right now, as a number. For the tests.
    public static unsafe long Fingerprint()
    {
        using (var s = new Surface(64, 64))
        {
            s.Clear(); Native.DrawIconEx(s.dc, 0, 0, Native.LoadCursor(IntPtr.Zero, (IntPtr)32512), 64, 64, 0, IntPtr.Zero, 3); Native.GdiFlush();
            long h = 17; var p = (uint*)s.bits; for (int i = 0; i < 64 * 64; i++) h = h * 31 + p[i]; return h;
        }
    }
}

static class SystemVolume
{
    [ComImport, Guid("BCDE0395-E52F-467C-8E3D-C4579291692E")] class Enumerator { }
    [ComImport, Guid("A95664D2-9614-4F35-A746-DE8DB63617E6"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IEnumerator { [PreserveSig] int EnumAudioEndpoints(int flow, int mask, out IntPtr list); [PreserveSig] int GetDefaultAudioEndpoint(int flow, int role, out IDevice d); }
    [ComImport, Guid("D666063F-1587-4E43-81F1-B948E807363F"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IDevice { [PreserveSig] int Activate(ref Guid iid, int ctx, IntPtr p, [MarshalAs(UnmanagedType.IUnknown)] out object o); [PreserveSig] int OpenPropertyStore(int mode, out IStore s); }
    [StructLayout(LayoutKind.Sequential)] struct Key { public Guid set; public int id; }
    [StructLayout(LayoutKind.Sequential)] struct Value { public short type, a, b, c; public IntPtr text, more; }
    [DllImport("ole32.dll")] static extern int PropVariantClear(ref Value v);
    [ComImport, Guid("886D8EEB-8CF2-4446-8D02-CDBA1DBDCF99"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IStore { [PreserveSig] int GetCount(out int n); [PreserveSig] int GetAt(int i, out Key k); [PreserveSig] int GetValue(ref Key k, out Value v); }
    [ComImport, Guid("C02216F6-8C67-4B5B-9D00-D008E73E0064"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)] interface IMeter { [PreserveSig] int GetPeakValue(out float f); }
    [ComImport, Guid("5CDF2C82-841E-4546-9722-0CF74078229A"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IVolume
    {
        [PreserveSig] int RegisterControlChangeNotify(IntPtr n); [PreserveSig] int UnregisterControlChangeNotify(IntPtr n); [PreserveSig] int GetChannelCount(out int n);
        [PreserveSig] int SetMasterVolumeLevel(float db, IntPtr ctx); [PreserveSig] int SetMasterVolumeLevelScalar(float v, IntPtr ctx); [PreserveSig] int GetMasterVolumeLevel(out float db); [PreserveSig] int GetMasterVolumeLevelScalar(out float v);
        [PreserveSig] int SetChannelVolumeLevel(int c, float db, IntPtr ctx); [PreserveSig] int SetChannelVolumeLevelScalar(int c, float v, IntPtr ctx); [PreserveSig] int GetChannelVolumeLevel(int c, out float db); [PreserveSig] int GetChannelVolumeLevelScalar(int c, out float v);
        [PreserveSig] int SetMute(bool m, IntPtr ctx); [PreserveSig] int GetMute(out bool m);
    }
    static IEnumerator all;
    public static float? Read()
    {
        try
        {
            all = all ?? (IEnumerator)new Enumerator();
            if (all.GetDefaultAudioEndpoint(0, 1, out var d) != 0) return null;      // no speakers
            var iid = typeof(IVolume).GUID; int hr = d.Activate(ref iid, 23, IntPtr.Zero, out var o); Marshal.ReleaseComObject(d);
            if (hr != 0) return null;
            var v = (IVolume)o; v.GetMute(out var mute); v.GetMasterVolumeLevelScalar(out var x); Marshal.ReleaseComObject(o); return mute ? 0 : x;
        }
        catch (COMException) { all = null; return null; }
    }
    /// Whether the sound goes to Bluetooth headphones that have nothing to play at the moment.
    public static bool Dozing()
    {
        try
        {
            var e = (IEnumerator)new Enumerator(); if (e.GetDefaultAudioEndpoint(0, 0, out var d) != 0 || d.OpenPropertyStore(0, out var s) != 0) return false;
            var k = new Key { set = new Guid("a45c254e-df1c-4efd-8020-67d146a850e0"), id = 24 };      // the name of what it is plugged into: USB, HDAUDIO, BTHENUM…
            if (s.GetValue(ref k, out var v) != 0) return false; string bus = v.type == 31 ? Marshal.PtrToStringUni(v.text) : ""; PropVariantClear(ref v); if (!bus.StartsWith("BTH", StringComparison.OrdinalIgnoreCase)) return false;
            var iid = typeof(IMeter).GUID; return d.Activate(ref iid, 23, IntPtr.Zero, out var o) == 0 && ((IMeter)o).GetPeakValue(out var f) == 0 && f < 0.0001f;
        }
        catch (Exception e) when (e is COMException || e is InvalidCastException) { return false; }      // not worth losing the sound, or the pet, for
    }
}
