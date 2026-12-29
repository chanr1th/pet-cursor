using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Reflection;
using System.Runtime.InteropServices;
using System.Threading;

/// The kinds of sound that can be switched off one by one, for pets and people alike. `purr` is the giggle of a person.
enum Noise { talk, click, scroll, purr, fall, eat }

/// Short sounds for what the pet does. The files are made by promo/sound.py and live inside the .exe.
static class Sounds
{
    public static readonly string[] Names = new[] { "tap", "tap2", "roll", "purr", "fall", "munch" }.Concat(Enum.GetNames(typeof(Animal)).Select(a => "voice-" + a)).ToArray();
    public static string Name(Act a, Animal n)
    {
        switch (a)
        {
            case Act.leftPaw: case Act.bothPaws: return "tap";
            case Act.rightPaw: return "tap2";
            case Act.purr when n == Animal.person:      // people giggle instead
            case Act.meow: return "voice-" + n;
            case Act.roll: case Act.purr: case Act.fall: return a.ToString();
            case Act.treat: return "munch";
            default: return null;
        }
    }
    /// What kind of sound goes with a move. It goes by the move and not by the file, because a person talks and giggles with the same voice.
    public static Noise? Kind(Act a)
    {
        switch (a)
        {
            case Act.meow: return Noise.talk;
            case Act.leftPaw: case Act.rightPaw: case Act.bothPaws: return Noise.click;
            case Act.roll: return Noise.scroll; case Act.purr: return Noise.purr; case Act.fall: return Noise.fall; case Act.treat: return Noise.eat;
            default: return null;
        }
    }
    /// A move that makes this kind of sound.
    public static Act Sample(Noise n) => new[] { Act.meow, Act.leftPaw, Act.roll, Act.purr, Act.fall, Act.treat }[(int)n];
    [StructLayout(LayoutKind.Sequential, Pack = 2)] struct Format { public ushort tag, channels; public uint rate, bytes; public ushort align, bits, extra; }
    [StructLayout(LayoutKind.Sequential)] struct Header { public IntPtr data; public uint length, recorded; public IntPtr user; public uint flags, loops; public IntPtr next, reserved; }
    [DllImport("winmm.dll")] static extern int waveOutOpen(out IntPtr h, int device, ref Format f, IntPtr cb, IntPtr inst, int flags);
    [DllImport("winmm.dll")] static extern int waveOutPrepareHeader(IntPtr h, IntPtr hdr, int size);
    [DllImport("winmm.dll")] static extern int waveOutUnprepareHeader(IntPtr h, IntPtr hdr, int size);
    [DllImport("winmm.dll")] static extern int waveOutWrite(IntPtr h, IntPtr hdr, int size);
    [DllImport("winmm.dll")] static extern int waveOutReset(IntPtr h);
    [DllImport("winmm.dll")] static extern int waveOutClose(IntPtr h);

    sealed class Wave { public Format f; public short[] samples; }
    static readonly Dictionary<string, Wave> cache = new Dictionary<string, Wave>();
    static readonly Dictionary<string, DateTime> began = new Dictionary<string, DateTime>();
    static int playing;

    static Wave Load(string n)
    {
        lock (cache)
        {
            if (cache.TryGetValue(n, out var hit)) return hit;
            using (var r = new BinaryReader(Assembly.GetExecutingAssembly().GetManifestResourceStream(n + ".wav") ?? throw new FileNotFoundException(n)))
            {
                var w = new Wave(); r.ReadBytes(12);
                while (w.samples == null)
                {
                    string id = new string(r.ReadChars(4)); int size = r.ReadInt32();
                    if (id == "fmt ") { w.f = new Format { tag = r.ReadUInt16(), channels = r.ReadUInt16(), rate = r.ReadUInt32(), bytes = r.ReadUInt32(), align = r.ReadUInt16(), bits = r.ReadUInt16() }; r.ReadBytes(size - 16); }
                    else if (id == "data") { var b = r.ReadBytes(size); w.samples = new short[b.Length / 2]; Buffer.BlockCopy(b, 0, w.samples, 0, w.samples.Length * 2); }
                    else r.ReadBytes(size);
                }
                return cache[n] = w;
            }
        }
    }
    public static void Play(Act a, Animal animal, double volume)
    {
        var n = Name(a, animal); if (n == null) return;
        lock (began)    // holding a volume key must not stutter
        {
            if (!n.StartsWith("tap") && began.TryGetValue(n, out var t) && (DateTime.UtcNow - t).TotalSeconds < 0.45) return;
            if (playing >= 6) return;
            began[n] = DateTime.UtcNow; playing++;
        }
        ThreadPool.QueueUserWorkItem(_ => { try { Out(n, volume); } finally { lock (began) playing--; } });      // waking the speakers must never stall the cat
    }
    /// Bluetooth headphones doze off when it is quiet, and miss the start of what comes next. A short bark would be over before they are awake.
    /// So half a second that nobody can hear goes first. It isn't pure silence, because some headphones sleep through that.
    public static short[] Rouse(short[] s, uint rate)
    {
        int lead = (int)rate / 2; var r = new Random(1); var o = new short[lead + s.Length + lead / 2]; for (int i = 0; i < o.Length; i++) o[i] = (short)r.Next(-6, 7);
        s.CopyTo(o, lead); return o;
    }
    static DateTime ended;
    static bool Out(string n, double volume)
    {
        var w = Load(n); var f = w.f; var s = Array.ConvertAll(w.samples, x => (short)(x * volume));
        bool quiet; lock (began) quiet = (DateTime.UtcNow - ended).TotalSeconds > 2;
        if (quiet && n.StartsWith("voice-") && SystemVolume.Dozing()) s = Rouse(s, f.rate);      // a click that comes late would be worse than none
        if (waveOutOpen(out var h, -1, ref f, IntPtr.Zero, IntPtr.Zero, 0) != 0) return false;      // no speakers
        var pin = GCHandle.Alloc(s, GCHandleType.Pinned); int size = Marshal.SizeOf(typeof(Header)); var hdr = Marshal.AllocHGlobal(size);
        try
        {
            Marshal.StructureToPtr(new Header { data = pin.AddrOfPinnedObject(), length = (uint)s.Length * 2 }, hdr, false);
            if (waveOutPrepareHeader(h, hdr, size) != 0 || waveOutWrite(h, hdr, size) != 0) return false;
            var end = DateTime.UtcNow.AddSeconds((double)s.Length / f.channels / f.rate + 2);
            while ((((Header)Marshal.PtrToStructure(hdr, typeof(Header))).flags & 1) == 0 && DateTime.UtcNow < end) Thread.Sleep(15);
            return true;
        }
        finally { lock (began) ended = DateTime.UtcNow; waveOutReset(h); waveOutUnprepareHeader(h, hdr, size); waveOutClose(h); pin.Free(); Marshal.FreeHGlobal(hdr); }
    }
    /// For the tests: how many seconds of a sound are loud enough to notice.
    public static double Heard(string n)
    {
        var w = Load(n); int k = (int)w.f.rate / 100; return Enumerable.Range(0, w.samples.Length / k).Count(i => Math.Sqrt(w.samples.Skip(i * k).Take(k).Average(x => (double)x * x)) > 1000) / 100.0;
    }
    /// For the tests: the sounds that are missing or empty.
    public static string[] Broken() => Names.Where(n => { try { var w = Load(n); return w.samples.Length < 1000 || w.f.bits != 16; } catch (IOException) { return true; } }).ToArray();
}
