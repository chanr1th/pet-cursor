using System;
using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Imaging;
using System.IO;
using System.Linq;
using System.Text;
using System.Threading;
using System.Windows.Threading;

/// The Mac app's checks, plus a few that only make sense on Windows. A scripted mouse is used, so the real pointer never moves.
static class SelfTest
{
    static readonly StringBuilder log = new StringBuilder(); static bool ok = true;
    static void Check(string n, bool b, object note = null) { log.AppendLine((b ? "PASS " : "FAIL ") + n + "  " + note); ok &= b; }
    static MouseSample At(double x, double y) => new MouseSample { p = new P2(x, y) };
    static HashSet<Act> Go(double secs, Follower f, Func<double, int, MouseSample> g) { var s = new HashSet<Act>(); for (int i = 0; i < (int)(secs * 60); i++) { f.step(1 / 60.0, g(i / 60.0, i)); s.Add(f.anim.act); } return s; }
    static Follower Fresh() { var f = new Follower { size = 0.72 }; f.jump(new P2(500, 500)); Go(1.5, f, (t, i) => At(500, 500)); return f; }
    static List<Act> Cues(double secs, Func<double, int, MouseSample> g) { var f = Fresh(); var l = new List<Act>(); for (int i = 0; i < (int)(secs * 60); i++) { f.step(1 / 60.0, g(i / 60.0, i)); if (f.cue is Act a) l.Add(a); } return l; }

    public static bool Logic(string path)
    {
        var f = Fresh(); Check("settles to idle", f.anim.act == Act.idle, f.anim.act);
        var paw = Rig.ProjectGround(M.cos(f.anim.heading) * 33, M.sin(f.anim.heading) * 33);
        Check("paws rest on the pointer", M.hypot(f.pos.x + paw.x * 0.72 - 500, f.pos.y + paw.y * 0.72 - 501) < 2);
        foreach (var (n, x, y) in new[] { ("right", 900.0, 500.0), ("left", 100, 500), ("up", 500, 900), ("down", 500, 100) }) { f = Fresh(); var r = Go(0.6, f, (t, i) => At(x, y)); Check("runs " + n, r.Contains(Act.run)); Check("catches up " + n, M.hypot(f.pos.x - x, f.pos.y - y) < 45, f.gap); }
        foreach (var (n, a) in new[] { ("right", 0f), ("left", M.PI), ("up", M.PI / 2), ("down", -M.PI / 2) }) foreach (var v in new[] { 60.0, 150, 400 })
            { f = Fresh(); Go(1, f, (t, i) => At(500 + Math.Cos(a) * v * t, 500 + Math.Sin(a) * v * t)); Check($"faces {n} when going {n} at {v}", M.abs(M.wrapAngle(f.anim.heading - a)) < 0.3f, f.anim.heading); }
        f = Fresh(); float worst = 0; Go(20, f, (t, i) =>
        {
            var m = At(500 + 380 * Math.Sin(t * 3.1) * Math.Cos(t * 1.7), 500 + 300 * Math.Sin(t * 2.3)); m.leftClicks = i % 47 == 0 ? 1 : 0; m.scroll = i % 200 < 30 ? 6 : 0;
            var p = f.anim.pose; worst = new[] { worst, p.head.Length, p.hip.Length, p.chest.Length, p.fl.Length }.Max(); if (float.IsNaN(worst)) worst = 999; return m;
        }); Check("body holds together", worst < 95, worst);
        f = Fresh(); for (int i = 0; i < 40; i++) { var m = At(900, 500); m.leftClicks = 1; f.step(0.5, m); } Check("survives a slow computer", f.anim.pose.head.Length < 95);
        f = Fresh(); Check("slow move walks", Go(1, f, (t, i) => At(500 + 90 * t, 500)).Contains(Act.walk));
        MouseSample Still500(Action<int, Box> c, int i) { var b = new Box { m = At(500, 500) }; c(i, b); return b.m; }
        bool Does(double secs, Act a, Action<int, Box> c) { f = Fresh(); return Go(secs, f, (t, i) => Still500(c, i)).Contains(a); }
        Check("left click", Does(0.1, Act.leftPaw, (i, b) => b.m.leftClicks = i == 2 ? 1 : 0)); Check("right click", Does(0.1, Act.rightPaw, (i, b) => b.m.rightClicks = i == 2 ? 1 : 0)); Check("middle click", Does(0.1, Act.bothPaws, (i, b) => b.m.otherClicks = i == 2 ? 1 : 0));
        f = Fresh(); Check("drag", Go(0.5, f, (t, i) => { var m = At(500 + 100 * t, 500); m.left = true; m.leftClicks = i == 0 ? 1 : 0; return m; }).Contains(Act.drag));
        Go(1, f, (t, i) => At(550, 500)); Check("drag ends", f.anim.act == Act.idle, f.anim.act);
        Check("scroll rolls", Does(0.4, Act.roll, (i, b) => b.m.scroll = 4)); Go(1, f, (t, i) => At(500, 500)); Check("roll ends", f.anim.act == Act.idle, f.anim.act);
        Check("volume talks", Does(0.1, Act.meow, (i, b) => b.m.volume = i == 1 ? 0.5f : (float?)null)); Check("busy waits", Does(0.2, Act.loading, (i, b) => b.m.busy = true));
        f = Fresh(); var s = Go(1.6, f, (t, i) => At(500 + 35 * Math.Sin(t * 2 * Math.PI * 3), 500)); Check("gentle shake purrs", s.Contains(Act.purr) && !s.Contains(Act.fall));
        f = Fresh(); s = Go(1.6, f, (t, i) => At(500 + 150 * Math.Sin(t * 2 * Math.PI * 4), 500)); Check("hard shake falls", s.Contains(Act.fall) && !s.Contains(Act.purr));
        foreach (var (n, wide, fast, a) in new[] { ("spinning", 150.0, 4.0, Act.fall), ("purring", 35.0, 3.0, Act.purr) })
        {
            f = Fresh(); for (int i = 0; i < 200 && f.anim.act != a; i++) f.step(1 / 60.0, At(500 + wide * Math.Sin(i / 60.0 * 2 * Math.PI * fast), 500));
            int stalls = 0, busy = 0; double far = 0; for (int i = 0; i < 100; i++) { double q = i / 60.0 * 2.2; var p = f.pos; f.step(1 / 60.0, At(500 + 400 * Math.Sin(q), 900 - 400 * Math.Cos(q))); if (f.anim.act == a) busy++; if (i > 30) { far = Math.Max(far, f.gap); if (M.hypot(f.pos.x - p.x, f.pos.y - p.y) < 2) stalls++; } }
            Check("glides along while " + n, stalls == 0 && busy == 100 && far < 260, $"{stalls} stalls, {busy} frames, {far:0} away");
        }
        f = Fresh(); s = Go(60, f, (t, i) => At(500, 500)); Check("sits, then sleeps", s.Contains(Act.sit) && f.anim.act == Act.sleep); Check("wakes", Go(0.3, f, (t, i) => At(530, 500)).Contains(Act.wake));
        f = Fresh(); f.allowSleep = false; Check("no nap when off", !Go(60, f, (t, i) => At(500, 500)).Contains(Act.sleep));
        Follower Left(Plaything toy) { var q = Fresh(); q.toy = toy; return q; }
        f = Left(Plaything.yarn); Check("does not play too soon", !Go(8, f, (t, i) => At(500, 500)).Contains(Act.play)); s = Go(40, f, (t, i) => At(500, 500));
        Check("plays when left alone, with breaks", s.Contains(Act.play) && s.Contains(Act.sit) && !s.Contains(Act.sleep)); Go(40, f, (t, i) => At(500, 500)); Check("sleeps after playing", f.anim.act == Act.sleep);
        f = Left(Plaything.fish); Check("plays nothing while you type", !Go(60, f, (t, i) => { var m = At(500, 500); m.typed = i % 60 == 0; return m; }).Contains(Act.play));
        foreach (var toy in Toys.Real)
        {
            f = Left(toy); Go(18, f, (t, i) => At(500, 500)); Check("plays with " + toy, f.anim.act == Act.play && f.anim.toy == toy && f.anim.toyShow > 0.95f);
            float jump = 0, body = 0; var old = toy.At(0).p; for (int i = 1; i < 3000; i++) { var here = toy.At(i / 120f).p; jump = Math.Max(jump, (here - old).Length); old = here; }
            var a = new Animator { toys = toy }; a.play(Act.play); for (int i = 0; i < 1500; i++) { a.step(1 / 60f); body = new[] { body, a.pose.head.Length, a.pose.fl.Length, a.pose.hl.Length }.Max(); }
            Check(toy + " moves smoothly", jump < 5 && body < 95, jump + " " + body);
            Go(0.1, f, (t, i) => At(560, 500)); Check("drops the " + toy + " when the mouse moves", f.anim.act != Act.play); Go(0.4, f, (t, i) => At(560, 500)); Check("and it is gone", f.anim.toyShow < 0.02f);
        }
        f = Left(Plaything.none); Check("no toy, no play", !Go(39, f, (t, i) => At(500, 500)).Contains(Act.play)); f = Left(Plaything.any); Go(18, f, (t, i) => At(500, 500)); Check("surprise picks a toy of the pet", f.anim.suits.Contains(f.anim.toy) && f.anim.act == Act.play);
        var kinds = (Animal[])Enum.GetValues(typeof(Animal)); Check("and sooner or later every one of them, but no other", kinds.All(a => new HashSet<Plaything>(Enumerable.Range(0, 1000).Select(i => Plaything.any.Pick(Toys.For[a]))).SetEquals(Toys.For[a])));
        Check("cats and dogs have their own toys", Toys.For[Animal.cat].Take(5).SequenceEqual(new[] { Plaything.yarn, Plaything.mouse, Plaything.feather, Plaything.laser, Plaything.fish }) && Toys.For[Animal.dog].Take(2).SequenceEqual(new[] { Plaything.ball, Plaything.bone }));
        Check("some toys are for everybody", kinds.All(a => Toys.For[a].Length > 3 && new[] { "none", "any", "juice", "bored" }.All(x => Toys.Read(x, Toys.For[a]).ToString() == x)));
        Check("a toy that doesn't suit the pet is swapped", Toys.Read("yarn", Toys.For[Animal.dog]) == Plaything.ball && Toys.Read("bone", Toys.For[Animal.dog]) == Plaything.bone && Toys.Read("bone", Toys.For[Animal.cat]) == Plaything.yarn && Toys.Read("?", Toys.For[Animal.bear]) == Plaything.fish);
        var panda = Style.Builtins.First(x => x.id == "panda"); var bear = Style.Builtins.First(x => x.id == "bear"); Check("a panda eats bamboo, and a bear doesn't", Toys.Read("ball", Toys.Of(panda)) == Plaything.bamboo && Toys.Read("juice", Toys.Of(panda)) == Plaything.juice && !Toys.Of(bear).Contains(Plaything.bamboo) && Toys.Of(panda).Length > 3);
        Check("a panda keeps its patches when saved", panda.Panda && Style.FromJson(panda.ToJson()).Key == panda.Key && !bear.Panda && Rig.Build(new Animator().pose, panda, -1.57f, EyeMode.open, -1, 0).u.fur2.w == 2 && Rig.Build(new Animator().pose, bear, -1.57f, EyeMode.open, -1, 0).u.fur2.w == 1);
        Toys.Munch(0, out _, out float whole, out _); Toys.Munch(4.6f, out _, out float stub, out _); Toys.Munch(7.39f, out float chew, out float fresh, out float low); Check("the bamboo gets eaten, and there is a new one", whole == 1 && stub < 0.25f && stub > 0 && fresh > 0.98f && chew < 0.01f && low < 0.01f, stub + " " + fresh);
        Toys.Drink(0, out _, out float full, out _); Toys.Drink(4.6f, out _, out float little, out _); Toys.Drink(7.99f, out float sip, out float refill, out float down); Check("the juice goes down, and the glass is filled again", full == 1 && little < 0.2f && little > 0 && refill > 0.98f && sip < 0.01f && down < 0.01f, little + " " + refill);
        Check("one sound per click", Cues(1, (t, i) => Still500((n, b) => b.m.leftClicks = n == 2 ? 1 : 0, i)).SequenceEqual(new[] { Act.leftPaw })); Check("one sound per scroll", Cues(1, (t, i) => Still500((n, b) => b.m.scroll = 4, i)).SequenceEqual(new[] { Act.roll }));
        Check("one sound per volume change", Cues(1, (t, i) => Still500((n, b) => b.m.volume = n == 1 ? 0.5f : (float?)null, i)).SequenceEqual(new[] { Act.meow }));
        // Treats
        Style Who(string id) => Style.Builtins.First(x => x.id == id); bool Likes(Plaything what, params string[] l) => l.All(x => Toys.Treat(Who(x)) == what);
        Check("cats get a fish, dogs a bone, bears bamboo, and everybody else a fish", Likes(Plaything.fish, "midnight", "santa", "fox", "bunny", "frog") && Likes(Plaything.bone, "puppy", "pug", "bulldog") && Likes(Plaything.bamboo, "bear", "panda"));
        f = Fresh(); Go(60, f, (t, i) => At(500, 500)); bool slept = f.anim.act == Act.sleep; f.feed(); int bites = 0; bool always = true; for (int i = 0; i < 325; i++) { var m = At(500, 500); m.leftClicks = i % 40 == 7 ? 1 : 0; m.scroll = i % 50 == 9 ? 4 : 0; f.step(1 / 60.0, m); if (f.cue == Act.treat) bites++; always &= f.anim.act == Act.treat; }
        Check("wakes up for a treat, and clicks don't take it away", slept && always, f.anim.act); Check("three bites can be heard", bites == 3, bites); Go(1, f, (t, i) => At(500, 500)); Check("and then it goes on as before", f.anim.act == Act.idle && f.anim.toyShow < 0.02f, f.anim.act);
        f = Fresh(); f.feed(); Go(1, f, (t, i) => At(500, 500)); s = Go(1.6, f, (t, i) => At(500 + 150 * Math.Sin(t * 2 * Math.PI * 4), 500)); Check("a hard shake does take it away", s.Contains(Act.fall));
        f = Fresh(); Go(0.5, f, (t, i) => At(500, 500 + 500 * t)); f.feed(); Go(1, f, (t, i) => At(500, 750)); Check("nobody eats with their back to you", M.sin(f.anim.heading) < 0, f.anim.heading);
        {
            f = Fresh(); f.feed(); int stalls = 0, busy = 0; double far = 0; for (int i = 0; i < 100; i++) { double q = i / 60.0 * 2.2; var p = f.pos; f.step(1 / 60.0, At(500 + 400 * Math.Sin(q), 900 - 400 * Math.Cos(q))); if (f.anim.act == Act.treat) busy++; if (i > 30) { far = Math.Max(far, f.gap); if (M.hypot(f.pos.x - p.x, f.pos.y - p.y) < 2) stalls++; } }
            Check("glides along while eating", stalls == 0 && busy == 100 && far < 260, $"{stalls} stalls, {busy} frames, {far:0} away");
            float rest = 1, body = 0; bool less = true; Toys.Eat(0, out _, out float entire); Toys.Eat(Toys.Meal, out float shut, out float none); for (int i = 0; i < 700; i++) { Toys.Eat(i / 125f, out _, out float now); less &= now <= rest + 1e-5f; rest = now; }
            var a = new Animator(); a.play(Act.treat); for (int i = 0; i < 340; i++) { a.step(1 / 60f); body = new[] { body, a.pose.head.Length, a.pose.fl.Length, a.pose.hl.Length }.Max(); }
            Check("a treat gets smaller with every bite, until nothing is left", entire == 1 && less && none == 0 && shut < 0.01f && body < 95, body);
        }
        // The dot and the laser
        System.Drawing.Color Spot(string look, int x) { using (var b = new Bitmap(32, 32)) { using (var g = Graphics.FromImage(b)) SystemPointer.Draw(g, look, 16, 1, 15); return b.GetPixel(x, 16); } }
        Check("the laser is red and glows, the dot is dark, and hidden is nothing at all", Spot("laser", 13).R > 200 && Spot("laser", 13).G < 90 && Spot("laser", 9).A > 20 && Spot("laser", 9).R > 200 && Spot("dot", 16).R < 90 && Spot("dot", 16).A > 200 && Spot("dot", 9).A == 0 && Spot("none", 16).A == 0, Spot("laser", 13) + " " + Spot("laser", 9));
        var files = new HashSet<string>();
        string Typeface(string text, System.Windows.FontWeight w)      // the font the window really uses for these letters
        {
            var v = new System.Windows.Media.DrawingVisual(); using (var c = v.RenderOpen()) c.DrawText(new System.Windows.Media.FormattedText(text, System.Globalization.CultureInfo.InvariantCulture, System.Windows.FlowDirection.LeftToRight, new System.Windows.Media.Typeface(Lang.Family, System.Windows.FontStyles.Normal, w, System.Windows.FontStretches.Normal), 13, System.Windows.Media.Brushes.Black, 1), new System.Windows.Point());
            var found = new HashSet<string>(); void Look(System.Windows.Media.DrawingGroup d) { foreach (var x in d.Children) if (x is System.Windows.Media.DrawingGroup g) Look(g); else if (x is System.Windows.Media.GlyphRunDrawing r) { var face = r.GlyphRun.GlyphTypeface; found.Add(face.FamilyNames.Values.First()); if (face.FamilyNames.Values.Contains("Nokora")) files.Add(face.FontUri.ToString()); } }
            Look(v.Drawing); return string.Join("+", found);
        }
        string tongue = Lang.Now.id, meow = Tongue2("km").texts["word.meow"].Trim('!'); bool same = true; string fonts = ""; foreach (var id in new[] { "en", "km", "zh-Hans" }) { Lang.Use(id); string a = Typeface(meow, System.Windows.FontWeights.Normal), b = Typeface(meow, System.Windows.FontWeights.SemiBold), c = Typeface("Pet", System.Windows.FontWeights.Normal); fonts += $"{id}: {a}, {b}, {c}  "; same &= a == "Nokora" && b == a && c == "Segoe UI"; } Lang.Use(tongue);
        Check("Khmer is drawn in the app's own Nokora, normal and bold, and other letters as before", same && files.Count == 2 && files.All(f => f.StartsWith("pack:")) && Effects.BubbleFor(meow) == Lang.KhmerFont && Lang.KhmerFont.Name == "Nokora" && Lang.KhmerFont.IsStyleAvailable(FontStyle.Bold) && Effects.BubbleFor("MEOW!").Name != "Nokora", fonts + string.Join(" ", files) + " bubble: " + Effects.BubbleFor(meow).Name);
        string Small(Style s, bool ears)      // the small drawing of a head or of ears, as text
        {
            var v = new System.Windows.Media.DrawingVisual(); using (var c = v.RenderOpen()) if (ears) Toy.Bit(c, "ears", 52, 0.6, s); else Toy.Face(c, 26, 30, 1, s);
            var r = new System.Windows.Media.Imaging.RenderTargetBitmap(52, 52, 96, 96, System.Windows.Media.PixelFormats.Pbgra32); r.Render(v); var b = new byte[52 * 52 * 4]; r.CopyPixels(b, 208, 0); return Convert.ToBase64String(b);
        }
        var heads = new[] { new Style(), new Style { animal = Animal.fox }, new Style { animal = Animal.bunny }, new Style { animal = Animal.bear }, new Style { animal = Animal.bear, panda = true }, new Style { animal = Animal.dog }, new Style { animal = Animal.dog, flat = true }, new Style { animal = Animal.dog, flat = true, bull = true }, new Style { animal = Animal.picture } };
        int faces = heads.Select(x => Small(x, false)).Distinct().Count(), earKinds = heads.Select(x => Small(x, true)).Distinct().Count(); Check("the switch has the head of the pet, not always a cat's", faces == heads.Length && earKinds >= 5, faces + " heads, " + earKinds + " pairs of ears");
        var snow = Style.Builtins.First(x => x.id == "frog"); Check("the emoji pet is a snowman at first", snow.emoji == "\u26C4" && new Style().emoji == snow.emoji && snow.Greets(Lang.English) == "BRRR!", snow.emoji + " " + snow.word);
        string kh = "\U0001F1F0\U0001F1ED", thumb = "\U0001F44D\U0001F3FD", coder = "\U0001F469\u200D\U0001F4BB", heart = "\u2764\uFE0F";
        Check("the emoji field keeps only the newest emoji", new[] { kh, thumb, coder, heart, "\U0001F438", "c" }.All(x => Studio.Newest("\u26C4", "\u26C4" + x) == x && Studio.Newest("\u26C4", x + "\u26C4") == x && Studio.Newest("", x) == x && Studio.Newest(x, x + "\u26C4") == "\u26C4") && Studio.Newest("\u26C4", "") == "");
        string half; try { Store.Write("half.json", "a\uD83D"); half = ""; } catch (Exception e) { half = e.Message; }
        Check("half an emoji waits for the other half, and never stops the saving", half == "" && Studio.Whole("") && Studio.Whole("a" + kh + coder) && !Studio.Whole("\uD83D") && !Studio.Whole("a\uD83Db") && !Studio.Whole("\uDC38"), half);
        System.Drawing.Color Shown(string look, int x)      // as a real pointer on a white window
        {
            var c = SystemPointer.Make(look, 1); int n = Math.Max(32, Native.GetSystemMetrics(13));
            using (var u = new Surface(n, n)) { using (var g = Graphics.FromImage(u.bmp)) g.Clear(System.Drawing.Color.White); Native.GdiFlush(); Native.DrawIconEx(u.dc, 0, 0, c, n, n, 0, IntPtr.Zero, 3); Native.GdiFlush(); Native.DestroyIcon(c); return System.Drawing.Color.FromArgb(System.Runtime.InteropServices.Marshal.ReadInt32(u.bits, (n / 2 * n + n / 2 + x) * 4)); }
        }
        var halo = Shown("laser", -7); Check("the laser's glow is red on a white window, not grey", halo.R > 250 && halo.G < 245 && halo.G == Math.Max(halo.G, halo.B) && Shown("dot", 0).R < 90 && Shown("dot", -9).R == 255, halo);
        Check("hard shake sounds once", Cues(1.6, (t, i) => At(500 + 150 * Math.Sin(t * 2 * Math.PI * 4), 500)).SequenceEqual(new[] { Act.fall })); Check("moving and resting are silent", Cues(60, (t, i) => At(500 + Math.Min(400, 300 * t), 500)).Count == 0);
        var broken = Sounds.Broken(); Check("every sound is there", broken.Length == 0, string.Join(" ", broken));
        var talk = Enum.GetNames(typeof(Animal)).ToDictionary(a => a, a => Sounds.Heard("voice-" + a)); Check("a bark lasts about as long as a meow, and no voice is just a click", talk["dog"] > 0.45 && talk.Values.All(x => x > 0.12), string.Join(" ", talk.Select(x => $"{x.Key} {x.Value:0.00}")));
        var tone = Enumerable.Range(0, 4800).Select(i => (short)(9000 * Math.Sin(i * 0.1))).ToArray(); var roused = Sounds.Rouse(tone, 48000); Check("sleeping headphones are woken before a pet talks", roused.Skip(24000).Take(4800).SequenceEqual(tone) && roused.Take(24000).Concat(roused.Skip(28800)).All(x => Math.Abs((int)x) < 8) && roused.Take(24000).Any(x => x != 0), roused.Length);
        f = Fresh(); Go(0.6, f, (t, i) => At(900, 500)); Go(1.5, f, (t, i) => At(900, 500)); Check("turns back to face you", M.abs(M.wrapAngle(f.anim.heading + 0.8f)) < 0.1f, f.anim.heading);
        var js = new System.Web.Script.Serialization.JavaScriptSerializer(); int lost = 0;
        for (int i = 0; i < 200; i++) { var r = Style.Surprise(kinds[i % kinds.Length]); if (r.animal != kinds[i % kinds.Length] || Style.FromJson(js.Deserialize<Dictionary<string, object>>(js.Serialize(r.ToJson()))).Key != r.Key) lost++; } Check("styles survive saving", lost == 0, lost);
        var mac = Style.FromJson(js.Deserialize<Dictionary<string, object>>("{\"id\":\"X\",\"name\":\"From a Mac\",\"animal\":\"fox\",\"pattern\":2,\"accessory\":\"bow\",\"fluff\":2.4000000953674316,\"nose\":true,\"emoji\":\"\U0001F438\"}")); Check("opens a style made on a Mac", mac.animal == Animal.fox && mac.pattern == Pattern.tuxedo && mac.accessory == Accessory.bow && mac.nose);
        var a1 = new Model(); a1.set.sounds = false; a1.set.soundVolume = 0.3; a1.Select("marmalade"); a1.Edit(x => x.fur = "3366FF"); a1.Edit(x => x.name = "Blue"); Check("editing a built-in makes one copy", a1.custom.Count == 1 && a1.Current.name == "Blue" && Style.Builtins[1].fur == "F08C2E");
        a1.Save(); var b1 = new Model(); Check("settings and styles survive a restart", b1.custom.Count == 1 && b1.Current.Key == a1.Current.Key && !b1.set.sounds && b1.set.soundVolume == 0.3); b1.Remove(b1.Current); Check("delete falls back to Midnight", b1.custom.Count == 0 && b1.Current.id == "midnight"); b1.Save();
        var zoo = new Model(); zoo.Add(Style.Surprise(Animal.dog)); string mine = zoo.Current.id; zoo.Select("pug"); zoo.Visit(Animal.cat); string cat = zoo.Current.id; zoo.Visit(Animal.dog);
        Check("every kind of pet has its own shelf, with yours first", kinds.Sum(a => zoo.Shelf(a).Count()) == zoo.All.Count() && kinds.All(a => zoo.Shelf(a).All(x => x.animal == a)) && zoo.Shelf(Animal.dog).First().id == mine); Check("a kind brings back the pet you had", cat == "midnight" && zoo.Current.id == "pug", cat + " " + zoo.Current.id);
        { var l = new Model(); bool off = !l.Laser; l.set.showDot = l.set.hidePointer = false; l.Laser = true; l.Save(); var kept = new Model(); Check("the laser is remembered, and brings the dot back", off && l.set.showDot && l.set.hidePointer && kept.Laser, kept.Laser); l.set.showDot = false; bool dark = l.Laser; l.set.showDot = true; l.Laser = false; l.Save(); Check("without a dot there is no laser", !dark && !new Model().Laser); }
        zoo.Select(mine); zoo.Remove(zoo.Current); Check("deleting one shows the next of its kind", zoo.Current.id == "puppy", zoo.Current.id);
        string old1 = Path.Combine(Store.Folder, "old"), new1 = Path.Combine(Store.Folder, "new"), note1 = Path.Combine("in", "a.txt"); Directory.CreateDirectory(Path.Combine(old1, "in")); File.WriteAllText(Path.Combine(old1, note1), "1"); Store.Adopt(old1, new1); File.WriteAllText(Path.Combine(old1, note1), "2"); Store.Adopt(old1, new1);
        Check("takes along what Cat Cursor had saved, once, and leaves it there", File.ReadAllText(Path.Combine(new1, note1)) == "1" && File.ReadAllText(Path.Combine(old1, note1)) == "2" && !Directory.Exists(new1 + ".new")); Directory.Delete(old1, true); Directory.Delete(new1, true);
        var en = Lang.English.texts; var ids = Lang.All.Where(l => l.file == null).Select(l => l.id).ToArray(); Check("ships five languages", new[] { "en", "zh-Hans", "fr", "km", "ko" }.All(ids.Contains), string.Join(" ", ids)); Check("Khmer comes first, then English", Lang.All[0].id == "km" && Lang.All[1].id == "en", string.Join(" ", ids));
        foreach (var l in Lang.All.Where(l => l.file == null && l.id != "en")) { var gone = en.Keys.Where(k => Language.Base(k) == k && !l.texts.ContainsKey(k)).ToArray(); Check(l.code + " is complete", gone.Length == 0, string.Join(" ", gone)); }
        var need = Enum.GetNames(typeof(Act)).Select(x => "move." + x).Concat(Enum.GetNames(typeof(Plaything)).Select(x => "toy." + x)).Concat(Enum.GetNames(typeof(Animal)).Select(x => "animal." + x)).Concat(Enum.GetNames(typeof(Pattern)).Select(x => "pattern." + x)).Concat(Enum.GetNames(typeof(Accessory)).Select(x => "wear." + x)).Concat(Style.Builtins.Select(x => "style." + x.id)).Where(k => !en.ContainsKey(k)).ToArray(); Check("every move and style has a text", need.Length == 0, string.Join(" ", need));
        var pug = Style.Builtins.First(x => x.id == "pug"); Check("a pug keeps its face when saved", pug.flat && Style.FromJson(pug.ToJson()).Key == pug.Key && !Style.FromJson(new Dictionary<string, object>()).flat);
        var bulldog = Style.Builtins.First(x => x.id == "bulldog"); float Drawn(Style x) => Rig.Build(new Animator().pose, x, -1.57f, EyeMode.open, -1, 0).u.p3.w;
        Check("a bulldog keeps its jaw when saved, and a pug has none", bulldog.Pug && Style.FromJson(bulldog.ToJson()).Key == bulldog.Key && Drawn(bulldog) == 3 && Drawn(pug) == 2);
        bool Tongue(Act act, float t) { var a = new Animator(); a.play(act); a.seek(t); return Rig.Build(a.pose, pug, -1.57f, a.eyes, -1, t).prims.Any(x => x.info.x == (float)Part.tongue); }
        Check("a pug's tongue comes out now and then, not always", !Tongue(Act.idle, 1) && !Tongue(Act.run, 1) && !Tongue(Act.sleep, 2) && Tongue(Act.idle, 7.5f) && Tongue(Act.meow, 0.3f) && Tongue(Act.purr, 0.5f));
        // When nothing happens it drools three quarters of the way to the ground, pulls that back in, and then pants with its whole body.
        foreach (var dog in new[] { pug, bulldog }) foreach (var act in new[] { Act.idle, Act.sit })
        {
            var a = new Animator(); a.play(act); int threads = 0, loose = 0; float far = 0, gap = 99, floor = 99; List<float> tongues = new List<float>(), chests = new List<float>();
            for (int i = 0; i < 660; i++)
            {
                a.step(1 / 60f); far = Math.Max(far, a.pose.drool); var p = Rig.Build(a.pose, dog, -1.57f, a.eyes, -1, a.time).prims; threads = Math.Max(threads, p.Count(x => x.info.x == (float)Part.drool) / 2);
                foreach (var q in p.Where(x => x.info.x == (float)Part.drool)) gap = Math.Min(gap, q.b.y - q.sh.w - 1 - q.b.w);        // from the drop down to the ground
                var drops = p.Where(x => x.info.x == (float)Part.slobber).ToList(); if (drops.Count > 4) loose++; foreach (var q in drops) floor = Math.Min(floor, q.b.y - q.sh.w - 1);
                if (i > 480 && i < 580) { tongues.Add(p.Where(x => x.info.x == (float)Part.tongue).Select(x => x.a.y - x.b.y).DefaultIfEmpty(0).Max()); chests.Add(p.First(x => x.info.x == (float)Part.body).b.w); }
            }
            Check("a " + dog.id + " drools while it can " + act + ", and stays well above the floor", threads == (dog.bull ? 3 : 1) && far > 0.95f && gap > 10 && gap < (dog.bull ? 30 : 16) && a.pose.drool < 0.01f, far + " " + gap);
            if (dog.bull) Check("now and then a drop lets go, and falls to the floor", loose > 10 && loose < 80 && floor > 0 && floor < 6, loose + " " + floor);
            Check("and then it pants", tongues.Min() > 0 && tongues.Max() - tongues.Min() > 2 && chests.Max() > chests.Min() * 1.05f, tongues.Min() + " " + tongues.Max());
        }
        f = Fresh(); Go(2.7, f, (t, i) => At(500, 500)); bool wet = f.anim.pose.drool > 0.8f; var puppy = Style.Builtins.First(x => x.id == "puppy");
        Check("only a pug drools", !Rig.Build(f.anim.pose, puppy, -1.57f, f.anim.eyes, -1, 0).prims.Any(x => x.info.x == (float)Part.drool || x.info.x == (float)Part.tongue));
        Go(0.2, f, (t, i) => At(560, 500)); Check("the drool is gone when the mouse moves", wet && f.anim.pose.drool < 0.02f, f.anim.pose.drool);
        Check("no drool on the go", new[] { Act.walk, Act.run, Act.play, Act.sleep, Act.drag }.All(act => { var a = new Animator(); a.play(act); for (int i = 0; i < 900; i++) { a.step(1 / 60f); if (a.pose.drool > 0) return false; } return true; }));
        // A bulldog's jowls hang beside its chin, which is the round bottom of its head. They stay behind when the head moves, swing back when it stops, and come to rest. A pug has none.
        RigFrame Face(Style who, Pose p) => Rig.Build(p, who, -1.57f, EyeMode.open, -1, 0); float Lowest(RigFrame r, Part part) => r.prims.Where(x => x.info.x == (float)part).Select(x => x.b.y - x.b.w).DefaultIfEmpty(999).Min();
        var calmly = new Animator(); calmly.play(Act.sit); calmly.seek(0.6f); var still = Face(bulldog, calmly.pose); Check("a bulldog's jowls hang down from its lips", Lowest(still, Part.jowl) < Lowest(still, Part.muzzle) - 5 && Lowest(Face(pug, calmly.pose), Part.jowl) == 999, Lowest(still, Part.jowl) + " " + Lowest(still, Part.muzzle));
        Check("its chin is the bottom of its head, not a part of its own", Lowest(still, Part.head) < Lowest(still, Part.jowl) - 4, Lowest(still, Part.head) + " " + Lowest(still, Part.jowl));
        var wetly = new Animator(); wetly.play(Act.sit); wetly.seek(4.4f); foreach (float h in new[] { -1.57f, -0.8f, -2.35f })
        {
            var p = Rig.Build(wetly.pose, bulldog, h, EyeMode.closed, -1, 4.4f).prims; var ends = p.Where(x => x.info.x == (float)Part.jowl).Where((x, i) => i % 2 == 1).ToList(); var tops = p.Where(x => x.info.x == (float)Part.drool).Where((x, i) => i % 2 == 0).ToList();
            float Off(int end, int top) => M.hypot(ends[end].b.x - tops[top].a.x, ends[end].b.y - tops[top].a.y) / ends[end].b.w;      // 1 = on the edge of the jowl
            bool Under(int end, int top) => Off(end, top) > 0.75f && Off(end, top) < 1.05f && tops[top].a.y < ends[end].b.y;
            Check("its drool hangs from under both jowls, not from the middle", ends.Count == 2 && tops.Count == 3 && Under(0, 0) && Under(1, 1) && Under(1, 2) && Math.Abs(tops[1].a.x - tops[2].a.x) > 3 && Math.Abs(tops[0].a.x - tops[1].a.x) > 10, h + " " + Off(0, 0) + " " + Off(1, 1) + " " + Off(1, 2));
        }
        Check("its jowls are a part of its head, with one outline", still.prims.Where(x => x.info.x == (float)Part.jowl).All(j => still.prims.Any(x => x.info.x == (float)Part.head && x.a.Equals(j.a) && x.b.Equals(j.b))));
        int Slobber(Style who, float h) => Rig.Build(calmly.pose, who, h, EyeMode.open, -1, 0).prims.Count(x => x.info.x == (float)Part.slobber || x.info.x == (float)Part.drool);
        Check("its jowls are always wet, with five short drops, but not seen from behind, and a pug's face is dry", Slobber(bulldog, -1.57f) == 10 && Slobber(bulldog, 1.57f) == 0 && Slobber(pug, -1.57f) == 0, Slobber(bulldog, -1.57f));
        Check("it grins, but not in its sleep, and a pug doesn't", still.u.p2.x > 0.5f && Rig.Build(calmly.pose, bulldog, -1.57f, EyeMode.closed, -1, 0).u.p2.x < 0.1f && Face(pug, calmly.pose).u.p2.x < 0.1f);
        f = Fresh(); Go(3, f, (t, i) => At(500, 500)); float quiet = f.anim.pose.jowlL.Length, trailing = 0, back = 0, farthest = 0; int late = 0; float headBefore = f.anim.heading;
        Go(0.25, f, (t, i) => { float turned = M.wrapAngle(f.anim.heading - headBefore); headBefore = f.anim.heading; float side = f.anim.pose.jowlL.y; if (M.abs(turned) > 0.02f && turned * side < 0) late++; trailing = Math.Max(trailing, f.anim.pose.jowlL.Length); return At(500 + 1600 * t, 500); });
        Go(1.2, f, (t, i) => { back = Math.Max(back, (f.anim.pose.jowlL - f.anim.pose.jowlR).Length); return At(900, 500); }); Go(3, f, (t, i) => At(900, 500)); float after3 = f.anim.pose.jowlL.Length;
        Check("the jowls stay behind when it turns, and wobble", quiet < 0.6f && late > 3 && trailing > 1.5f && back > 0.3f, $"{quiet} {late} {trailing} {back}"); Check("and come to rest", after3 < 0.6f, after3);
        f = Fresh(); Go(20, f, (t, i) => { farthest = new[] { farthest, f.anim.pose.jowlL.Length, f.anim.pose.jowlR.Length }.Max(); if (float.IsNaN(f.anim.pose.jowlL.x)) farthest = 999; var m = At(500 + 380 * Math.Sin(t * 9) * Math.Cos(t * 1.7), 500 + 300 * Math.Sin(t * 5)); m.leftClicks = i % 47 == 0 ? 1 : 0; m.scroll = i % 200 < 30 ? 6 : 0; return m; });
        Check("but never fly off", farthest > 3 && farthest < 9.01f, farthest);
        // A pug is painted shape by shape, so what it wears must never end up in the same layer as the pug.
        int Kind(V4 i) => i.x == (float)Part.jowl ? (int)Part.muzzle : i.x == (float)Part.slobber ? (int)Part.drool : i.x <= 1 ? 0 : i.x >= 3 && i.x <= 7 ? 3 : (int)i.x;
        int mixed = 0;
        foreach (var dog in new[] { pug, bulldog }) foreach (Accessory w in Enum.GetValues(typeof(Accessory))) foreach (var (act, sec, toy) in new[] { (Act.sit, 0.6f, Plaything.yarn), (Act.sit, 4.4f, Plaything.yarn), (Act.walk, 0.6f, Plaything.yarn), (Act.roll, 0.6f, Plaything.yarn), (Act.play, 2, Plaything.juice), (Act.play, 2, Plaything.bored) }) for (int k = 0; k < 16; k++)
        {
            var worn = dog.Copy(); worn.accessory = w; var a = new Animator { toys = toy }; a.play(act); a.seek(sec);
            var p = Rig.Build(a.pose, worn, k * M.PI / 8, a.eyes, -1, sec).prims;
            for (int i = 1; i < p.Count; i++) if (p[i].info.w < p[i - 1].info.w || p[i].info.w == p[i - 1].info.w && Kind(p[i].info) != Kind(p[i - 1].info)) mixed++;
        }
        Check("a pug's shapes are painted one at a time", mixed == 0, mixed + "");
        // Glasses and hats fit everybody. Dark glasses hide the eyes, and nobody ever has more parts than the shader can draw.
        RigFrame Dressed(Style who, Accessory w, Act act, float sec, float heading, Plaything toy = Plaything.yarn) { var c = who.Copy(); c.accessory = w; var a = new Animator { toys = toy, heading = heading }; a.play(act); a.seek(sec); return Rig.Build(a.pose, c, heading, a.eyes, -1, sec); }
        bool Has(RigFrame r, Part part) => r.prims.Any(x => x.info.x == (float)part);
        var animals = Style.Builtins.Where(x => x.animal != Animal.picture).ToArray(); int crowd = 0;
        Check("everybody can wear glasses and a party hat", animals.All(x => Has(Dressed(x, Accessory.glasses, Act.sit, 0.6f, -1.57f), Part.glass) && Has(Dressed(x, Accessory.sunglasses, Act.sit, 0.6f, -1.57f), Part.glass) && Has(Dressed(x, Accessory.birthday, Act.sit, 0.6f, -1.57f), Part.hat)));
        Check("only dark glasses hide the eyes", animals.All(x => Dressed(x, Accessory.sunglasses, Act.sit, 0.6f, -1.57f).u.headU.w == 1 && Dressed(x, Accessory.glasses, Act.sit, 0.6f, -1.57f).u.headU.w == 0) && !Has(Dressed(pug, Accessory.sunglasses, Act.sit, 0.6f, -1.57f), Part.eye) && Has(Dressed(pug, Accessory.glasses, Act.sit, 0.6f, -1.57f), Part.eye));
        // The nose is in front of all glasses, and a snout is in front of dark ones. On a pug the layers say so, and on the others the glasses know where the snout is.
        var ways = new[] { -2.35f, -1.57f, -0.8f }; IEnumerable<float> Layers(RigFrame r, Part part) => r.prims.Where(x => x.info.x == (float)part).Select(x => x.info.w);
        Check("a pug's nose is in front of its glasses", ways.All(h =>
        {
            RigFrame clear = Dressed(pug, Accessory.glasses, Act.sit, 0.6f, h), dark = Dressed(pug, Accessory.sunglasses, Act.sit, 0.6f, h);
            return Layers(clear, Part.glass).Max() < Layers(clear, Part.nose).Min() && Layers(dark, Part.glass).Max() < Layers(dark, Part.muzzle).Min() && Layers(dark, Part.muzzle).Max() < Layers(dark, Part.nose).Min();
        }));
        Check("other snouts are in front of sunglasses", animals.Where(x => !x.Pug).All(x => (x.animal == Animal.fox || x.animal == Animal.dog || x.animal == Animal.bear) == Layers(Dressed(x, Accessory.sunglasses, Act.sit, 0.6f, -1.57f), Part.glass).All(q => q > 0)));
        // The straw ends in the mouth while somebody drinks. When the glass is down, it leans on the rim.
        float Gap(Style who, float sec, float heading) { var r = Dressed(who, Accessory.none, Act.play, sec, heading, Plaything.juice); float cl = M.cos(r.lean), sl = M.sin(r.lean); return M.hypot(r.cup.x + r.tip.x * cl - r.tip.y * sl - r.mouth.x, r.cup.y + r.tip.x * sl + r.tip.y * cl - r.mouth.y); }
        float sips = Style.Builtins.Max(x => ways.Max(h => Gap(x, 1.6f, h))), rests = animals.Min(x => ways.Min(h => Gap(x, 5.6f, h)));
        Check("the straw is in the mouth while drinking", sips < 8, sips); Check("and out of it when the glass is down", rests > 8, rests);
        foreach (var x in animals) foreach (Accessory w in Enum.GetValues(typeof(Accessory))) for (int k = 0; k < 4; k++)
        {
            foreach (Act act in Enum.GetValues(typeof(Act))) crowd = Math.Max(crowd, Dressed(x, w, act, 0.4f, k * M.PI / 2 + 0.7f).prims.Count);
            foreach (var toy in Toys.Real) crowd = Math.Max(crowd, Dressed(x, w, Act.play, 2, k * M.PI / 2 + 0.7f, toy).prims.Count);
        }
        Check("nobody has too many parts", crowd > 40 && crowd <= 100, crowd);
        // Two games bring something to wear, and take it away again.
        foreach (var toy in new[] { Plaything.juice, Plaything.bored })
        {
            var hat = pug.Copy(); hat.accessory = Accessory.birthday; f = Left(toy); Go(18, f, (t, i) => At(500, 500)); bool juice = toy == Plaything.juice; float lid = f.anim.pose.lid; var part = juice ? Part.glass : Part.ribbon;
            var during = Rig.Build(f.anim.pose, hat, -1.57f, f.anim.eyes, -1, 0); Go(1, f, (t, i) => At(560, 500)); var after = Rig.Build(f.anim.pose, hat, -1.57f, f.anim.eyes, -1, 0);
            Check(toy + " dresses up and tidies up", Has(during, part) && Has(during, Part.hat) == juice && lid > 0.3f != juice && !Has(after, Part.glass) && !Has(after, Part.ribbon) && Has(after, Part.hat) && f.anim.pose.lid < 0.02f, lid + " " + f.anim.pose.lid);
        }
        Lang.Use("en"); Check("English stays as it was", Style.Builtins.All(x => x.Title == x.name && x.Says == x.word) && Lang.L("menu.off") == "Turn off" && Lang.L("cursor.login") == "Open when I sign in");
        string Finds(params string[] w) => Lang.Match(w)?.id;
        Check("follows the computer", Finds("fr-CA") == "fr" && Finds("zh-CN") == "zh-Hans" && Finds("km-KH") == "km" && Finds("ko") == "ko" && Finds("xx", "ko-KR") == "ko" && Finds("es-MX") == null && Finds("en-GB", "fr") == "en" && Finds("") == null); Check("Traditional Chinese readers don't get Simplified", Finds("zh-Hant-TW") == null && Finds("zh-HK") == null);
        Language Tongue2(string id) => Lang.All.First(l => l.id == id); var typed = Who("puppy").Copy(); typed.word = "Hi"; var blank = Who("puppy").Copy(); blank.word = " ";
        Check("every pet says hello in its own way, in every language", Who("puppy").Greets(Lang.English) == "WOOF!" && Who("midnight").Greets(Lang.English) == "MEOW!" && Who("bear").Greets(Lang.English) == "ROAR!" && Who("puppy").Greets(Tongue2("ko")) == Tongue2("ko").texts["word.woof"] && Who("puppy").Greets(Tongue2("km")) != Who("midnight").Greets(Tongue2("km")) && typed.Greets(Tongue2("fr")) == "Hi" && blank.Greets(Lang.English) == "WOOF!");
        Lang.Use("fr"); var own = Style.Builtins[8].Copy(); string was = own.Title; own.id = "X"; own.word = "Hello"; Check("built-in styles are translated, own names and words are not", was == "Ours" && own.Title == "Bear" && own.Says == "Hello" && Style.Builtins[8].Says == "GROAR !");
        Check("a copy of a copy keeps its name", Model.CopyName("Ours") == "Ours à moi" && Model.CopyName("Ours à moi") == "Ours à moi"); Check("fills in words", Lang.L("delete.ask", "name", "{name} $1") == "Supprimer « {name} $1 » ?");
        Language Read(string t) { try { return new Language(t, "t", null, en); } catch (Language.Problem) { return null; } }
        var bits = Read("{\"language\":\"Test\",\"code\":\"xx\",\"texts\":{\"tab.style\":\"Look\",\"delete.ask\":\"Gone?\",\"nonsense\":\"x\",\"tab.cursor\":5,\"edit.nose\":\" \"}}"); Check("keeps only the good lines of a file", bits != null && bits.texts.Count == 1 && bits.texts["tab.style"] == "Look");
        Check("refuses broken files", Read("{") == null && Read("[]") == null && Read("{\"texts\":{\"tab.style\":\"x\"}}") == null && Read("{\"language\":\"A\",\"texts\":{}}") == null); Check("the file to translate opens again", Read(Lang.Template())?.texts.Count == en.Count && Lang.Template().Contains("My language"));
        string mineFile = Path.Combine(Store.Folder, "in.txt"); File.WriteAllText(mineFile, "{\"language\":\"Nederlands\",\"code\":\"nl\",\"author\":\"../../An na\",\"texts\":{\"tab.style\":\"Stijl\"}}"); var nl = Lang.Add(mineFile); int had = Lang.All.Count; Lang.Add(mineFile);
        b1.Speak(nl.id); Check("somebody's own language works", Lang.L("tab.style") == "Stijl" && Lang.L("tab.cursor") == "Cursor" && Finds("nl-BE") == nl.id, nl.id); Check("its file stays in its folder", Path.GetFullPath(Path.GetDirectoryName(nl.file)) == Path.GetFullPath(Lang.Folder)); Check("adding it again replaces it", Lang.All.Count == had);
        zoo.Save(); b1.Save(); Lang.Use("en"); var again = new Model(); Check("the language is remembered", again.set.language == nl.id && Lang.Now.id == nl.id); Lang.Remove(nl); again.Speak(""); Check("a language can be removed", Lang.All.Count == had - 1 && Lang.Now.file == null); again.Speak("en"); again.Save();
        b1.AtLogin = true; bool on = b1.AtLogin; b1.AtLogin = false; Check("opens at sign-in, and can be turned off", on && !b1.AtLogin);
        File.WriteAllText(path, log.ToString()); return ok;
    }
    sealed class Box { public MouseSample m; }

    static void Shot(string path) { var b = System.Windows.Forms.Screen.PrimaryScreen.Bounds; using (var i = new Bitmap(b.Width, b.Height)) { using (var g = Graphics.FromImage(i)) g.CopyFromScreen(b.X, b.Y, 0, 0, b.Size); i.Save(path, ImageFormat.Png); } }

    /// Puts the real overlay on the real screen, first with a scripted pointer, then with simulated mouse input.
    public static bool Screen(string dir)
    {
        var area = System.Windows.Forms.Screen.PrimaryScreen.Bounds; double cx = area.Width / 2.0, cy = -area.Height / 2.0; var seen = new HashSet<Act>(); int n = 0, frames = 0; double next = 0; var end = new ManualResetEvent(false);
        var model = new Model(); model.set.sounds = false; model.Select("marmalade");
        var o = new Overlay(model) { done = () => end.Set() };
        o.script = t =>
        {
            var m = At(cx, cy);
            if (t < 1.5) m.p = new P2(cx + 300 * Math.Cos(t * 3), cy + 160 * Math.Sin(t * 3));
            else if (t < 3) m.leftClicks = t > 2.2 && !seen.Contains(Act.leftPaw) ? 1 : 0;
            else if (t < 4) m.scroll = 5;
            else if (t < 5.5) m.volume = t > 4.4 && !seen.Contains(Act.meow) ? 0.8f : (float?)null;
            else if (t < 7) m.p = new P2(cx + 160 * Math.Sin(t * 25), cy);
            else if (t > 10) return null;
            return m;
        };
        o.watch = (t, s, f) => { frames++; seen.Add(f.anim.act); if (t > next) { next = t + 0.5; s.bmp.Save(Path.Combine(dir, $"frame{++n:00}.png"), ImageFormat.Png); } };
        var w = System.Diagnostics.Stopwatch.StartNew(); o.Start(); Thread.Sleep(4800); Shot(Path.Combine(dir, "screen.png")); end.WaitOne(20000); double secs = w.Elapsed.TotalSeconds; o.Stop();
        Check("the cat runs on screen", o.failed == null && frames > 50, $"{frames} frames in {secs:0.0} s, software drawing: {Renderer.Shared.Software} {o.failed}");
        foreach (var a in new[] { Act.run, Act.leftPaw, Act.roll, Act.meow, Act.fall }) Check("shows " + a, seen.Contains(a));

        // Real input, sent through Windows itself
        long arrow = SystemPointer.Fingerprint(); seen.Clear(); o = new Overlay(model); o.watch = (t, s, f) => { lock (seen) seen.Add(f.anim.act); };
        o.Start(); Thread.Sleep(1500); long dot = SystemPointer.Fingerprint(); Check("the arrow turns into a dot", dot != arrow);
        model.set.laser = true; Thread.Sleep(500); long laser = SystemPointer.Fingerprint(); Check("or into a laser", laser != dot && laser != arrow); model.set.laser = false; Thread.Sleep(500); Check("and back", SystemPointer.Fingerprint() == dot);
        void Send(int x, int y, int data, int flags) => Native.SendInput(1, new[] { new Native.MOUSEINPUT { dx = x, dy = y, data = data, flags = flags } }, System.Runtime.InteropServices.Marshal.SizeOf(typeof(Native.MOUSEINPUT)));
        void Move(double x, double y) => Send((int)(x * 65535), (int)(y * 65535), 0, 0x8001);
        bool Saw(Act a) { lock (seen) return seen.Contains(a); }
        for (int i = 0; i < 40; i++) { Move(0.3 + i * 0.01, 0.5); Thread.Sleep(15); } Thread.Sleep(900); Native.GetCursorPos(out var at); Check("simulated mouse moves the pointer", Math.Abs(at.x - 0.69 * area.Width) < 5, at.x); Check("follows the real pointer", Saw(Act.run) || Saw(Act.walk)); double S = Native.Scale(at);
        Check("stands at the real pointer", M.hypot(o.follower.pos.x - at.x / S, o.follower.pos.y + at.y / S) < 45, $"{o.follower.pos.x:0},{o.follower.pos.y:0} pointer {at.x},{at.y}"); Shot(Path.Combine(dir, "live.png"));
        Send(0, 0, 0, 0x8); Send(0, 0, 0, 0x10); Thread.Sleep(600); Check("hears a right click", Saw(Act.rightPaw));
        for (int i = 0; i < 6; i++) { Send(0, 0, -120, 0x800); Thread.Sleep(60); } Thread.Sleep(300); Check("hears scrolling", Saw(Act.roll));
        o.ToggleYarn(); Thread.Sleep(500); Check("throws the yarn", o.HasYarn && o.failed == null); Shot(Path.Combine(dir, "yarn.png")); o.ToggleYarn(); Thread.Sleep(300); Check("puts the yarn away", !o.HasYarn);
        model.set.hidePointer = false; Thread.Sleep(500); Check("shows the arrow when asked", SystemPointer.Fingerprint() == arrow); model.set.hidePointer = true; Thread.Sleep(500);
        // Typing hides everything, but clicks in an administrator program must not be mistaken for typing.
        void Key() { foreach (int up in new[] { 0, 2 }) Native.SendInput(1, new[] { new Native.MOUSEINPUT { type = (IntPtr)1, dx = 0x10, dy = up } }, System.Runtime.InteropServices.Marshal.SizeOf(typeof(Native.MOUSEINPUT))); }
        bool Soon(Func<bool> f) => SpinWait.SpinUntil(() => { Thread.Sleep(30); return f(); }, 3000);
        Check("asks Windows what it may hear", Reach.Now() == Hearing.all, Reach.Now());
        Key(); Check("typing hides the dot", Soon(() => SystemPointer.Fingerprint() != dot && SystemPointer.Fingerprint() != arrow));
        o.hearing = () => Hearing.administrator; Check("the dot is back in an administrator program", Soon(() => SystemPointer.Fingerprint() == dot));
        Key(); Thread.Sleep(700); Check("and stays there", SystemPointer.Fingerprint() == dot);
        o.hearing = () => Hearing.elsewhere; Check("the permission screen gets the normal arrow", Soon(() => SystemPointer.Fingerprint() == arrow));
        o.hearing = () => Hearing.all; Check("and the dot returns after it", Soon(() => SystemPointer.Fingerprint() == dot));
        o.Stop(); Check("gives the arrow back", SystemPointer.Fingerprint() == arrow); Check("no errors", o.failed == null, o.failed);
        File.WriteAllText(Path.Combine(dir, "screen.txt"), log.ToString()); return ok;
    }

    /// If a test gets stuck, writes down what every step was doing instead of just timing out.
    static string step = "start";
    static void Watch(string file, int seconds)
    {
        var main = Thread.CurrentThread;
        new Thread(() =>
        {
            Thread.Sleep(seconds * 1000);
#pragma warning disable 618
            string where; try { main.Suspend(); where = new System.Diagnostics.StackTrace(main, false).ToString(); } catch (Exception e) { where = e.Message; } finally { try { main.Resume(); } catch (ThreadStateException) { } }
#pragma warning restore 618
            File.WriteAllText(file, log + "FAIL stuck at " + step + "\n" + where); Environment.Exit(4);
        }) { IsBackground = true }.Start();
    }

    [System.Runtime.InteropServices.DllImport("user32.dll", CharSet = System.Runtime.InteropServices.CharSet.Unicode)] static extern IntPtr FindWindowEx(IntPtr parent, IntPtr after, string kind, string title);
    [System.Runtime.InteropServices.DllImport("user32.dll")] static extern bool IsHungAppWindow(IntPtr h);
    [System.Runtime.InteropServices.DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr h, out Rectangle r);
    /// A pet that got stuck, as on a computer that is much too busy.
    static IntPtr Stuck(Point at)
    {
        var h = IntPtr.Zero; var ready = new ManualResetEvent(false);
        var t = new Thread(() => { var w = new Layer(false); var pet = new Animator(); w.Show(true); w.Raise(); h = w.Handle; ready.Set();
            for (int i = 0; i < 60; i++) { System.Windows.Forms.Application.DoEvents(); pet.step(1 / 60f); var c = w.Canvas(177, 162); Still.Live(c, pet, Style.Builtins[0], 0.73f); w.Present(at.X, at.Y, 1); Thread.Sleep(16); }      // Windows only cares for windows that were alive
            Thread.Sleep(Timeout.Infinite);      // waiting for an event would keep the window going
        }) { IsBackground = true }; t.SetApartmentState(ApartmentState.STA); t.Start(); ready.WaitOne(); return h;
    }
    public static bool StudioTest(string dir)
    {
        Directory.CreateDirectory(dir); Watch(Path.Combine(dir, "studio.txt"), 240);
        var app = new System.Windows.Application { ShutdownMode = System.Windows.ShutdownMode.OnExplicitShutdown }; var model = new Model(); model.set.sounds = false; model.Select("tuxedo"); var corner = new Point(12, 12); var frozen = Stuck(corner); var since = System.Diagnostics.Stopwatch.StartNew();
        var s = new Studio(model); s.Show(); Exception bad = null; app.DispatcherUnhandledException += (o, e) => { bad = e.Exception; e.Handled = true; };
        void Wait(double secs) { var f = new DispatcherFrame(); var t = new DispatcherTimer { Interval = TimeSpan.FromSeconds(secs) }; t.Tick += (o, e) => { t.Stop(); f.Continue = false; }; t.Start(); Dispatcher.PushFrame(f); }
        Wait(1.5); s.Snap(Path.Combine(dir, "studio-style.png")); Shot(Path.Combine(dir, "studio-screen.png")); int steps = 0; bool sorted = true;
        foreach (var now in s.ClickEverything()) { step = now; Wait(0.06); steps++; if (now == "cursor tab") { Wait(0.4); s.Snap(Path.Combine(dir, "studio-cursor.png")); } if (now.StartsWith("kind ")) { sorted &= now == "kind " + model.Current.animal && s.Shown == model.Shelf(model.Current.animal).Count(); s.Snap(Path.Combine(dir, now.Replace(' ', '-') + ".png")); } if (now == "style Emoji") { Wait(0.4); s.Snap(Path.Combine(dir, "studio-emoji.png")); } if (bad != null) { Check(now, false, bad); break; } }
        Check("every button works", bad == null, steps + " presses"); Check("a tab shows its own kind of pet only", sorted);
        step = "greeting"; string Hello(string id) { model.Select(id); Wait(0.05); return s.Greeting; } string said = Hello("midnight") + Hello("puppy") + Hello("bear") + Hello("fox") + Hello("frog"); Check("the bubble at the top speaks for the pet", said == "MEOW!WOOF!ROAR!YIP!BRRR!", said); model.Select("puppy"); Wait(0.3); s.Snap(Path.Combine(dir, "studio-woof.png"));
        step = "laser tiles"; s.OpenTab(5); foreach (bool on in new[] { true, false }) { model.Laser = on; Wait(0.1); s.ScrollTo(300); Wait(0.2); s.Snap(Path.Combine(dir, on ? "studio-laser.png" : "studio-dot.png")); } s.OpenTab(0);
        step = "heads"; s.Dress("parts"); foreach (var id in new[] { "midnight", "puppy", "bulldog", "panda", "frog" }) { model.Select(id); Wait(0.3); s.Snap(Path.Combine(dir, "head-" + id + ".png")); } s.Dress("yarn");
        step = "tray menu"; model.set.sounds = true; model.Laser = true; model.Select("bear");
        using (var m = Tray.Menu())
        {
            Tray.Fill(m, model, new Overlay(model), () => { }, () => { }); m.Show(new Point(200, 200)); System.Windows.Forms.Application.DoEvents();
            using (var b = new Bitmap(m.Width, m.Height))
            {
                m.DrawToBitmap(b, new Rectangle(0, 0, m.Width, m.Height)); b.Save(Path.Combine(dir, "tray-menu.png"), ImageFormat.Png); var ticked = m.Items.OfType<System.Windows.Forms.ToolStripMenuItem>().Where(x => x.Checked).ToList(); string note = ""; bool centred = ticked.Count == 2;
                int first = m.Items[0].Bounds.Left, row = m.Items[0].Bounds.Top + 3, edge = Enumerable.Range(first + 22, 40).OrderByDescending(x => Math.Abs(b.GetPixel(x, row).B - b.GetPixel(x - 1, row).B)).First();       // where the column for the pictures ends
                foreach (var x in ticked)
                {
                    var r = x.Bounds; int l = 99, right = 0, top = 999, low = 0; for (int i = 2; i < 34; i++) for (int j = r.Top + 1; j < r.Bottom - 1; j++) if (b.GetPixel(r.Left + i, j).GetBrightness() < 0.6f) { l = Math.Min(l, r.Left + i); right = Math.Max(right, r.Left + i); top = Math.Min(top, j); low = Math.Max(low, j); }
                    float dx = (l + right) / 2f - (first + edge) / 2f, dy = (top + low) / 2f - (r.Top + r.Bottom - 1) / 2f; note += $"{dx:0.0},{dy:0.0} "; centred &= Math.Abs(dx) <= 1.5f && Math.Abs(dy) <= 1.5f;
                }
                Check("the ticks are in the middle of their place", centred, note);
            }
            string was = Lang.Now.id, usual = m.Font.Name; Lang.Use("km"); Tray.Fill(m, model, new Overlay(model), () => { }, () => { }); System.Windows.Forms.Application.DoEvents(); using (var b = new Bitmap(m.Width, m.Height)) { m.DrawToBitmap(b, new Rectangle(0, 0, m.Width, m.Height)); b.Save(Path.Combine(dir, "tray-menu-km.png"), ImageFormat.Png); }
            string font = m.Font.Name; Lang.Use(was); Tray.Fill(m, model, new Overlay(model), () => { }, () => { }); Check("the menu has the Khmer font in Khmer only", font == Lang.KhmerFont.Name && m.Font.Name == usual, font + ", then " + m.Font.Name);
            m.Close();
        }
        Check("the menu offers a treat and the laser", bad == null, bad); model.set.sounds = false; model.Laser = false; model.Select("tuxedo");
        step = "other pets"; Check("cats, dogs and bears have a tab, and the others a list", s.Kinds == "cat dog bear | fox bunny picture", s.Kinds); Wait(0.3); s.OpenMore(); Wait(0.4); bool open = s.MoreOpen; Shot(Path.Combine(dir, "more-screen.png")); Studio.Snap(s.More, Path.Combine(dir, "more.png"));
        ((System.Windows.Controls.Button)((System.Windows.Controls.StackPanel)((System.Windows.Controls.Border)s.More).Child).Children[1]).RaiseEvent(new System.Windows.RoutedEventArgs(System.Windows.Controls.Primitives.ButtonBase.ClickEvent)); Wait(0.3); Check("the list drops down, and folds up when you choose", open && !s.MoreOpen && model.Current.animal == Animal.bunny && bad == null, bad);
        string rabbit = s.Chosen; model.Speak("fr"); Wait(0.1); string lapin = s.Chosen; model.Speak("en"); model.Select("frog"); Wait(0.1); string frog = s.Chosen; s.Snap(Path.Combine(dir, "studio-chosen.png")); model.Select("pug"); Wait(0.1); Check("the list is called after the pet you chose from it", rabbit == "Bunny" && lapin == "Lapin" && frog == "Picture / emoji" && s.Chosen == "Other", rabbit + ", " + lapin + ", " + frog + ", " + s.Chosen);
        step = "bamboo"; model.Select("bear"); s.OpenTab(5); Wait(0.1); bool wrong = s.Offers("toy.bamboo"); model.Select("panda"); Wait(0.3); s.Snap(Path.Combine(dir, "studio-panda.png")); Check("the panda is offered bamboo, and the bear isn't", s.Offers("toy.bamboo") && s.Offers("toy.juice") && !wrong && bad == null, bad); s.OpenTab(0);
        foreach (var l in Lang.All)
        {
            step = "language " + l.id; model.Speak(l.id); var on = new[] { "bear", "fox", "marmalade", "santa", "midnight", "smoke" };
            foreach (var look in new[] { "yarn", "parts" })
            {
                s.Dress(look); for (int i = 0; i < 6; i++) { if (l.id != "en" && i != 5 && (look == "yarn") != (i % 2 == 0)) continue; model.Select(on[i]); s.OpenTab(i); Wait(0.2); s.Snap(Path.Combine(dir, l.id + "-" + look + "-" + i + ".png")); }
                Studio.Snap(s.Languages(), Path.Combine(dir, l.id + "-picker-" + look + ".png"));
            }
            s.Dress("yarn"); model.Select("frog"); s.OpenTab(0); Wait(0.2); s.Snap(Path.Combine(dir, l.id + "-emoji.png"));
            foreach (var id in new[] { "midnight", "bunny" }) using (var i = Still.Image(Style.Builtins.First(x => x.id == id), Act.meow, 0.5f)) i.Save(Path.Combine(dir, l.id + "-says-" + id + ".png"), ImageFormat.Png);
        }
        Check("switches languages while open", bad == null && model.custom.Count == 0, bad); step = "language menu"; var menu = s.Languages(); Check("the picker lists every language", Studio.Count(menu, "language") == Lang.All.Count + 1, Studio.Count(menu, "language")); s.OpenLanguages(true); Wait(0.3); Check("the picker opens", s.LanguagesOpen); Shot(Path.Combine(dir, "picker-screen.png")); s.OpenLanguages(false); Wait(0.3); Check("the picker closes", !s.LanguagesOpen && bad == null, bad); model.Speak("en");
        step = "own styles"; model.Select("fox"); model.Edit(x => x.fur = "3366FF"); model.Add(Style.Surprise(Animal.fox)); Wait(0.6); s.Snap(Path.Combine(dir, "studio-own.png"));
        foreach (bool red in new[] { true, false }) { Model.Red = red; Still.AppIcon(Style.Builtins[1], 256).Save(Path.Combine(dir, red ? "icon-yarn.png" : "icon-parts.png")); }
        step = "every setting"; int pressed = 0; foreach (var look in new[] { "parts", "yarn" }) { s.Dress(look); for (int i = 0; i < 6; i++) { pressed += s.ClickForm(i); Wait(0.05); } } Check("every setting moves", pressed > 100 && bad == null, pressed + " " + bad); Check("the design is remembered", model.set.look == "yarn"); s.Snap(Path.Combine(dir, "studio-after.png")); Check("own styles appear", model.custom.Count == 2 && bad == null, bad);
        step = "tooltips"; string spoken = model.set.language, seen = ""; bool tipped = true; s.OpenTab(0);
        foreach (var id in new[] { "km", "en" })
        {
            model.Speak(id); Wait(0.3); int n = 0; var tips = s.TipFonts(t => { Wait(0.05); if (n++ < 9) Studio.Snap(t, Path.Combine(dir, "tooltip-" + id + "-" + n + ".png")); });
            tipped &= tips.Length > 7 && tips.All(x => x == Lang.Font); seen += id + " " + tips.Length + ": " + string.Join(" / ", tips.Distinct()) + "  ";
        }
        Check("tooltips have the font of the window", tipped, seen); model.Speak(spoken);
        step = "stuck"; while (since.Elapsed.TotalSeconds < 11 || !IsHungAppWindow(frozen) && since.Elapsed.TotalSeconds < 20) Wait(0.2); for (int i = 0; i < 12; i++) { IsHungAppWindow(frozen); Wait(0.25); } int copies = 0; for (var g = FindWindowEx(IntPtr.Zero, IntPtr.Zero, "Ghost", null); g != IntPtr.Zero; g = FindWindowEx(IntPtr.Zero, g, "Ghost", null)) if (GetWindowRect(g, out var r) && r.X == corner.X && r.Y == corner.Y) copies++;
        Check("a stuck pet gets no black box", IsHungAppWindow(frozen) && copies == 0, copies);
        step = "closing"; s.Close(); Wait(0.2); Check("closes", bad == null, bad); File.WriteAllText(Path.Combine(dir, "studio.txt"), log.ToString()); return ok;
    }
}
