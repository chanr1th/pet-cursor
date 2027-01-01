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
        Check("some toys are for everybody", kinds.All(a => Toys.For[a].Length > 2 && new[] { "none", "any", "juice", "bored" }.All(x => Toys.Read(x, Toys.For[a]).ToString() == x)));
        Check("a toy that doesn't suit the pet is swapped", Toys.Read("yarn", Toys.For[Animal.dog]) == Plaything.ball && Toys.Read("bone", Toys.For[Animal.dog]) == Plaything.bone && Toys.Read("bone", Toys.For[Animal.cat]) == Plaything.yarn && Toys.Read("?", Toys.For[Animal.bear]) == Plaything.fish);
        var panda = Style.Builtins.First(x => x.id == "panda"); var bear = Style.Builtins.First(x => x.id == "bear"); Check("a panda eats bamboo, and a bear doesn't", Toys.Read("ball", Toys.Of(panda)) == Plaything.bamboo && Toys.Read("juice", Toys.Of(panda)) == Plaything.juice && !Toys.Of(bear).Contains(Plaything.bamboo) && Toys.Of(panda).Length > 3);
        Check("a panda keeps its patches when saved", panda.Panda && Style.FromJson(panda.ToJson()).Key == panda.Key && !bear.Panda && Rig.Build(new Animator().pose, panda, -1.57f, EyeMode.open, -1, 0).u.fur2.w == 2 && Rig.Build(new Animator().pose, bear, -1.57f, EyeMode.open, -1, 0).u.fur2.w == 1);
        Toys.Munch(0, out _, out float whole, out _); Toys.Munch(4.6f, out _, out float stub, out _); Toys.Munch(7.39f, out float chew, out float fresh, out float low); Check("the bamboo gets eaten, and there is a new one", whole == 1 && stub < 0.25f && stub > 0 && fresh > 0.98f && chew < 0.01f && low < 0.01f, stub + " " + fresh);
        Toys.Drink(0, out _, out float full, out _); Toys.Drink(4.6f, out _, out float little, out _); Toys.Drink(7.99f, out float sip, out float refill, out float down); Check("the juice goes down, and the glass is filled again", full == 1 && little < 0.2f && little > 0 && refill > 0.98f && sip < 0.01f && down < 0.01f, little + " " + refill);
        Check("one sound per click", Cues(1, (t, i) => Still500((n, b) => b.m.leftClicks = n == 2 ? 1 : 0, i)).SequenceEqual(new[] { Act.leftPaw })); Check("one sound per scroll", Cues(1, (t, i) => Still500((n, b) => b.m.scroll = 4, i)).SequenceEqual(new[] { Act.roll }));
        Check("one sound per volume change", Cues(1, (t, i) => Still500((n, b) => b.m.volume = n == 1 ? 0.5f : (float?)null, i)).SequenceEqual(new[] { Act.meow }));
        // Treats
        Style Who(string id) => Style.Builtins.First(x => x.id == id); bool Likes(Plaything what, params string[] l) => l.All(x => Toys.Treat(Who(x)) == what);
        Check("cats get a fish, dogs a bone, bears bamboo, and everybody else a fish", Likes(Plaything.fish, "midnight", "santa", "fox", "bunny", "frog") && Likes(Plaything.bone, "puppy", "pug", "foldedpug", "bulldog") && Likes(Plaything.bamboo, "bear", "panda"));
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
        { System.Drawing.Color Tip(int x, int y) { using (var b = new Bitmap(32, 32)) { using (var g = Graphics.FromImage(b)) SystemPointer.Draw(g, "spear", 16, 1, 15); return b.GetPixel(x, y); } }
          var red = Tip(21, 21); Check("the spear points at the place where you click, and is inside the picture", red.R > 200 && red.A > 200 && Tip(12, 12).A == 0 && Tip(13, 19).A == 0 && Tip(17, 17).A > 60 && Tip(31, 31).A < 60, red);
          var spearModel = new Model(); string worn = spearModel.Current.id; bool lit = spearModel.set.laser; spearModel.set.laser = true; spearModel.Select("nezha"); string his = spearModel.Dot; spearModel.Select("puppy"); string pets = spearModel.Dot; spearModel.set.laser = false; spearModel.Select("nezha"); string plain = spearModel.Dot; spearModel.set.laser = lit; spearModel.Select(worn); spearModel.Save();      // now, because a late save would undo what a later check saves
         
          Check("a person points with a spear where a pet has the laser", his == "spear" && pets == "laser" && plain == "dot", his + " " + pets + " " + plain); }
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
        var heads = new[] { new Style(), new Style { animal = Animal.fox }, new Style { animal = Animal.bunny }, new Style { animal = Animal.bear }, new Style { animal = Animal.bear, panda = true }, new Style { animal = Animal.dog }, new Style { animal = Animal.dog, flat = true }, new Style { animal = Animal.dog, flat = true, bull = true }, new Style { animal = Animal.picture }, new Style { animal = Animal.person } };
        int faces = heads.Select(x => Small(x, false)).Distinct().Count(), earKinds = heads.Select(x => Small(x, true)).Distinct().Count(); Check("the switch has the head of the pet, not always a cat's", faces == heads.Length && earKinds >= 6, faces + " heads, " + earKinds + " pairs of ears");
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
        { var q = new Model(); var all = (Noise[])Enum.GetValues(typeof(Noise)); bool first = all.All(q.Hears); q.Hear(Noise.purr, false); q.Hear(Noise.click, false); q.Hear(Noise.click, false); q.Save(); var r = new Model(); Check("every kind of sound has its own switch, which is remembered", first && all.All(n => r.Hears(n) == (n != Noise.purr && n != Noise.click)) && r.set.mute.Length == 2); foreach (var n in all) r.Hear(n, true); r.Save();
          Check("and every sound belongs to one of them", ((Act[])Enum.GetValues(typeof(Act))).All(a => Sounds.Kind(a) != null == (Sounds.Name(a, Animal.cat) != null)) && all.All(n => Sounds.Kind(Sounds.Sample(n)) == n) && Sounds.Kind(Act.purr) != Sounds.Kind(Act.meow)); }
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
        zoo.Select(mine); zoo.Remove(zoo.Current); Check("deleting one shows the next of its kind", zoo.Current.id == "puppy", zoo.Current.id); zoo.Save();
        string old1 = Path.Combine(Store.Folder, "old"), new1 = Path.Combine(Store.Folder, "new"), note1 = Path.Combine("in", "a.txt"); Directory.CreateDirectory(Path.Combine(old1, "in")); File.WriteAllText(Path.Combine(old1, note1), "1"); Store.Adopt(old1, new1); File.WriteAllText(Path.Combine(old1, note1), "2"); Store.Adopt(old1, new1);
        Check("takes along what Cat Cursor had saved, once, and leaves it there", File.ReadAllText(Path.Combine(new1, note1)) == "1" && File.ReadAllText(Path.Combine(old1, note1)) == "2" && !Directory.Exists(new1 + ".new")); Directory.Delete(old1, true); Directory.Delete(new1, true);
        var en = Lang.English.texts; var ids = Lang.All.Where(l => l.file == null).Select(l => l.id).ToArray(); Check("ships five languages", new[] { "en", "zh-Hans", "fr", "km", "ko" }.All(ids.Contains), string.Join(" ", ids)); Check("Khmer comes first, then English", Lang.All[0].id == "km" && Lang.All[1].id == "en", string.Join(" ", ids));
        foreach (var l in Lang.All.Where(l => l.file == null && l.id != "en")) { var gone = en.Keys.Where(k => Language.Base(k) == k && !l.texts.ContainsKey(k)).ToArray(); Check(l.code + " is complete", gone.Length == 0, string.Join(" ", gone)); }
        var need = Enum.GetNames(typeof(Act)).Select(x => "move." + x).Concat(Enum.GetNames(typeof(Plaything)).Select(x => "toy." + x)).Concat(Enum.GetNames(typeof(Animal)).Select(x => "animal." + x)).Concat(Enum.GetNames(typeof(Pattern)).Select(x => "pattern." + x)).Concat(Enum.GetNames(typeof(Accessory)).Select(x => "wear." + x)).Concat(Enum.GetNames(typeof(Noise)).Select(x => "sound." + x)).Concat(Enum.GetNames(typeof(Fun)).Where(x => x != "none").Select(x => "fun." + x)).Concat(Style.Builtins.Select(x => "style." + x.id)).Where(k => !en.ContainsKey(k)).ToArray(); Check("every move and style has a text", need.Length == 0, string.Join(" ", need));
        var pug = Style.Builtins.First(x => x.id == "pug"); Check("a pug keeps its face when saved", pug.flat && Style.FromJson(pug.ToJson()).Key == pug.Key && !Style.FromJson(new Dictionary<string, object>()).flat);
        var bulldog = Style.Builtins.First(x => x.id == "bulldog"); float Drawn(Style x) => Rig.Build(new Animator().pose, x, -1.57f, EyeMode.open, -1, 0).u.p3.w;
        Check("a bulldog keeps its jaw when saved, and a pug has none", bulldog.Pug && Style.FromJson(bulldog.ToJson()).Key == bulldog.Key && Drawn(bulldog) == 3 && Drawn(pug) == 2);
        var folded = Style.Builtins.First(x => x.id == "foldedpug"); Check("a pug with folds keeps them when saved, and has a shader of its own", folded.Folded && Style.FromJson(folded.ToJson()).Key == folded.Key && Drawn(folded) == 4 && !pug.Folded && !bulldog.Folded);
        Check("the old pug is called Puppy, and the old puppy Pointer", Lang.English.texts["style.foldedpug"] == "Pug" && Lang.English.texts["style.pug"] == "Puppy" && Lang.English.texts["style.puppy"] == "Pointer" && Style.Builtins.All(x => Lang.English.texts["style." + x.id] == x.name));
        {   // its parts come with a number and a layer, and what it wears with a layer only
            bool right = true, capped = true; foreach (Act act in Enum.GetValues(typeof(Act))) for (int k = 0; k < 24; k++)
            {
                var hat = folded.Copy(); hat.accessory = Accessory.santa; var a = new Animator(); a.play(act); a.seek(0.6f); var p = Rig.Build(a.pose, hat, k * M.PI / 12, a.eyes, -1, 0.6f).prims; float Layer(Prim q) => (q.info.w - (float)Math.Floor(q.info.w)) * 64 - 20;
                foreach (var q in p) { int n = (int)q.info.w; switch ((Part)(int)q.info.x) { case Part.body: case Part.neck: right &= n == 0; break; case Part.head: right &= n == 5; break; case Part.ear: right &= n == 6 || n == 7; break; case Part.tail: right &= n == 8; break; case Part.muzzle: right &= n == 9; break; case Part.foreleg: case Part.forelow: case Part.hindleg: case Part.hindlow: case Part.paw: right &= n >= 1 && n <= 4; break; case Part.eye: case Part.nose: case Part.line: right = false; break; } }
                capped &= p.Where(q => q.info.x == (float)Part.white).All(q => q.info.w > Layer(p.First(x => x.info.x == (float)Part.head)));
            }
            Check("every part of a pug with folds has its number", right); Check("and its Santa hat is on its head", capped);
        }
        bool Tongue(Act act, float t) { var a = new Animator(); a.play(act); a.seek(t); return Rig.Build(a.pose, pug, -1.57f, a.eyes, -1, t).prims.Any(x => x.info.x == (float)Part.tongue); }
        Check("a pug's tongue comes out now and then, not always", !Tongue(Act.idle, 1) && !Tongue(Act.run, 1) && !Tongue(Act.sleep, 2) && Tongue(Act.idle, 7.5f) && Tongue(Act.meow, 0.3f) && Tongue(Act.purr, 0.5f));
        // When nothing happens it drools three quarters of the way to the ground, pulls that back in, and then pants with its whole body.
        foreach (var dog in new[] { pug, folded, bulldog }) foreach (var act in new[] { Act.idle, Act.sit })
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
        // A pug is painted shape by shape, so what it wears must never end up in the same layer as the pug. The red and the white of a Santa hat are one thing.
        int Kind(V4 i) => (i.x == (float)Part.acc || i.x == (float)Part.white) && i.y > 0 ? 99 : i.x == (float)Part.jowl ? (int)Part.muzzle : i.x == (float)Part.slobber ? (int)Part.drool : i.x <= 1 ? 0 : i.x >= 3 && i.x <= 7 ? 3 : (int)i.x;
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
        var animals = Style.Builtins.Where(x => x.animal != Animal.picture && !x.Human).ToArray(); int crowd = 0;
        Check("everybody can wear glasses and a party hat", animals.All(x => Has(Dressed(x, Accessory.glasses, Act.sit, 0.6f, -1.57f), Part.glass) && Has(Dressed(x, Accessory.sunglasses, Act.sit, 0.6f, -1.57f), Part.glass) && Has(Dressed(x, Accessory.birthday, Act.sit, 0.6f, -1.57f), Part.hat)));
        Check("only dark glasses hide the eyes", animals.All(x => Dressed(x, Accessory.sunglasses, Act.sit, 0.6f, -1.57f).u.headU.w == 1 && Dressed(x, Accessory.glasses, Act.sit, 0.6f, -1.57f).u.headU.w == 0) && !Has(Dressed(pug, Accessory.sunglasses, Act.sit, 0.6f, -1.57f), Part.eye) && Has(Dressed(pug, Accessory.glasses, Act.sit, 0.6f, -1.57f), Part.eye));
        // The nose is in front of all glasses, and a snout is in front of dark ones. On a pug the layers say so, and on the others the glasses know where the snout is.
        var ways = new[] { -2.35f, -1.57f, -0.8f }; IEnumerable<float> Layers(RigFrame r, Part part) => r.prims.Where(x => x.info.x == (float)part).Select(x => x.info.w);
        Check("a pug's nose is in front of its glasses", ways.All(h =>
        {
            RigFrame clear = Dressed(pug, Accessory.glasses, Act.sit, 0.6f, h), dark = Dressed(pug, Accessory.sunglasses, Act.sit, 0.6f, h);
            return Layers(clear, Part.glass).Max() < Layers(clear, Part.nose).Min() && Layers(dark, Part.glass).Max() < Layers(dark, Part.muzzle).Min() && Layers(dark, Part.muzzle).Max() < Layers(dark, Part.nose).Min();
        }));
        {
            bool tucked = true, alone = true; foreach (var x in animals.Where(x => x.Pug && !x.Folded)) foreach (Act act in Enum.GetValues(typeof(Act))) for (int k = 0; k < 24; k++)
            {
                float h = k * M.PI / 12; var r = Dressed(x, Accessory.santa, act, 0.6f, h); var hat = r.prims.Where(q => (q.info.x == (float)Part.acc || q.info.x == (float)Part.white) && q.info.y > 0).Select(q => q.info.w).ToArray(); if (hat.Length == 0) continue;
                alone &= !r.prims.Any(q => q.info.x != (float)Part.acc && q.info.x != (float)Part.white && hat.Any(w => M.abs(w - q.info.w) < 0.03f));
            }
            foreach (var x in animals.Where(x => x.Pug && !x.Folded)) { var r = Dressed(x, Accessory.santa, Act.sit, 0.6f, -1.57f); var hat = r.prims.Where(q => q.info.x == (float)Part.acc || q.info.x == (float)Part.white).ToArray(); tucked &= hat.Length > 10 && hat.All(q => q.info.y > 0) && hat.Max(q => q.info.w) < Layers(r, Part.ear).Min() && hat.Min(q => q.info.w) > Layers(r, Part.head).Min(); }
            Check("the Santa hat of a pug and a bulldog is soft, on the head and under the ears", tucked); Check("and never melts into another part", alone);
            bool clean = true; foreach (var x in animals.Where(x => x.Pug)) using (var to = new Surface(240, 220))
            {
                var r = Dressed(x, Accessory.birthday, Act.sit, 0.6f, -1.57f); Renderer.Shared.Draw(r, to, 1); var cone = r.prims.First(q => q.info.x == (float)Part.hat);
                for (int dy = -6; dy < 12; dy++) for (int dx = -14; dx <= 14; dx++) { var dot = to.bmp.GetPixel(Math.Min(239, Math.Max(0, (int)cone.b.x + dx)), Math.Min(219, Math.Max(0, 220 - (int)cone.b.y + dy))); clean &= dot.A < 250 || dot.R > 120; }
            }
            Check("no dark line around the party hat of a pug and a bulldog", clean);
        }
        Check("other snouts are in front of sunglasses", animals.Where(x => !x.Pug).All(x => (x.animal == Animal.fox || x.animal == Animal.dog || x.animal == Animal.bear) == Layers(Dressed(x, Accessory.sunglasses, Act.sit, 0.6f, -1.57f), Part.glass).All(q => q > 0)));
        // The straw ends in the mouth while somebody drinks. When the glass is down, it leans on the rim.
        float Gap(Style who, float sec, float heading) { var r = Dressed(who, Accessory.none, Act.play, sec, heading, Plaything.juice); float cl = M.cos(r.lean), sl = M.sin(r.lean); return M.hypot(r.cup.x + r.tip.x * cl - r.tip.y * sl - r.mouth.x, r.cup.y + r.tip.x * sl + r.tip.y * cl - r.mouth.y); }
        float sips = Style.Builtins.Where(x => !x.Human).Max(x => ways.Max(h => Gap(x, 1.6f, h))), rests = animals.Min(x => ways.Min(h => Gap(x, 5.6f, h)));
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
        // People are no pets: they fly on two burning wheels, have a face and hands, and games of their own.
        var nezha = Who("nezha"); Follower Flying(Plaything toy = Plaything.none) { var q = new Follower { size = 0.72, toy = toy }; q.anim.person = true; q.anim.suits = Toys.Of(nezha); q.jump(new P2(500, 500)); Go(1.5, q, (t, i) => At(500, 500)); return q; }
        RigFrame Seen(Animator a, Style who, float heading) => Person.Build(a.pose, a.mood, who, heading, -1, a.time, 1, a.prop);
        RigFrame Posed(Act act, float sec, float heading, Plaything toy = Plaything.shuttlecock, Accessory w = Accessory.none, Fun fun = Fun.none) { var c = nezha.Copy(); c.accessory = w; var a = new Animator { person = true, suits = Toys.Of(nezha), toys = toy, heading = heading }; a.play(act); a.seek(sec); if (fun != Fun.none) { a.fun = fun; for (int i = 0; i < 90; i++) { a.funTime = i / 60f; a.step(1 / 60f); } } return Seen(a, c, heading); }
        Check("people have their own games, and pets don't get them", Toys.Of(nezha).SequenceEqual(new[] { Plaything.shuttlecock, Plaything.spear, Plaything.club, Plaything.pig, Plaything.soup, Plaything.opera, Plaything.pee, Plaything.juice, Plaything.bored }) && kinds.All(a => a == Animal.person || !Toys.For[a].Any(x => x >= Plaything.shuttlecock)) && Toys.Read("yarn", Toys.Of(nezha)) == Plaything.shuttlecock);
        { var l = new Model(); string had2 = l.set.selected; l.Select("midnight"); l.Game = Plaything.mouse; l.Select("nezha"); bool own1 = l.Game == Plaything.shuttlecock; l.Game = Plaything.bored; l.Select("midnight"); bool kept = l.Game == Plaything.mouse; l.Save(); var m = new Model(); m.Select("nezha"); Check("and what you choose for them leaves the pets' toy alone", own1 && kept && m.Game == Plaything.bored && m.set.toy == "mouse"); m.set.toy = "yarn"; m.Select(had2); m.Save(); }
        Check("his clothes survive saving", Style.FromJson(nezha.ToJson()).Key == nezha.Key && nezha.Human && Style.FromJson(new Dictionary<string, object> { ["animal"] = "person", ["top"] = "112233" }).top == "112233"); Check("he says hello, and giggles where a pet purrs", nezha.Greets(Lang.English) == "HELLO!" && Sounds.Name(Act.purr, Animal.person) == "voice-person" && Sounds.Name(Act.meow, Animal.person) == "voice-person" && Sounds.Name(Act.purr, Animal.cat) == "purr" && Sounds.Name(Act.meow, Animal.cat) == "voice-cat");
        foreach (var (n, x, y) in new[] { ("right", 900.0, 500.0), ("left", 100, 500), ("up", 500, 900), ("down", 500, 100) }) { f = Flying(); var r = Go(0.6, f, (t, i) => At(x, y)); Check("flies " + n + " and catches up", r.Contains(Act.run) && M.hypot(f.pos.x - x, f.pos.y - y) < 45, f.gap); Go(2, f, (t, i) => At(x, y)); Check("then he shows his face", Seen(f.anim, nezha, f.anim.heading).look.headF.z > 0.8f, f.anim.heading); }
        f = Flying(); float reach = 0, height = 999; Go(20, f, (t, i) =>
        {
            var m = At(500 + 380 * Math.Sin(t * 3.1) * Math.Cos(t * 1.7), 500 + 300 * Math.Sin(t * 2.3)); m.leftClicks = i % 47 == 0 ? 1 : 0; m.scroll = i % 200 < 30 ? 6 : 0; var p = f.anim.pose; float neck = (p.head - p.chest).Length;
            reach = new[] { reach, neck, (p.chest - p.hip).Length + 10, (p.fl - p.chest).Length, (p.fr - p.chest).Length, (p.hl - p.hip).Length, (p.hr - p.hip).Length }.Max(); height = Math.Min(height, neck); if (float.IsNaN(reach + f.anim.mood.open + f.anim.mood.fire)) reach = 999; return m;
        }); Check("a person holds together as well", reach < 46 && height > 22, reach + " " + height);
        f = Flying(); for (int i = 0; i < 40; i++) { var m = At(900, 500); m.leftClicks = 1; f.step(0.5, m); } Check("and survives a slow computer", f.anim.pose.head.Length < 95 && M.abs(f.anim.mood.open) < 2);
        foreach (var (n, act) in new[] { ("left", Act.leftPaw), ("right", Act.rightPaw), ("both", Act.bothPaws) }) foreach (float h in new[] { -2f, -1.14f })
            { var a = new Animator { person = true, heading = h }; a.play(act); for (int i = 0; i < 13; i++) a.step(1 / 60f); var r = Seen(a, nezha, h); var dot = Rig.ProjectGround(M.cos(h) * 33, M.sin(h) * 33); float off = M.hypot(r.paw.x - Rig.OriginX - dot.x, r.paw.y - Rig.OriginY - dot.y); Check($"punches the pointer: {n} at {h}", off < 13, off); }
        // Nobody is asked to be funny while there is work to do.
        { var a = new Animator { person = true, heading = -2 }; var shown = new List<Fun>(); int faults = 0; float calm = 99; for (int i = 0; i < 60 * 90; i++) { a.step(1 / 60f); if (a.fun != Fun.none && (shown.Count == 0 || shown.Last() != a.fun)) shown.Add(a.fun); if (shown.Count == 0) calm = i / 60f; }
          var all = Moves.Idle(nezha); a.play(Act.run); for (int i = 0; i < 300; i++) { a.step(1 / 60f); if (a.fun != Fun.none) faults++; } Check("makes one funny face after the other while nothing happens, and none on the go", shown.Take(all.Length).SequenceEqual(all) && calm > 2 && faults == 0, string.Join(" ", shown)); var b = new Animator { heading = -2 }; for (int i = 0; i < 1200; i++) b.step(1 / 60f); Check("pets don't", b.fun == Fun.none);
          a = new Animator { person = true }; var asked = new List<Fun>(); foreach (var _ in all) { a.play(Act.idle, true); a.step(1 / 60f); asked.Add(a.fun); } Check("asking for one shows the next one right away", asked.SequenceEqual(all), string.Join(" ", asked));
          var funSeen = new HashSet<Fun>(); int funAgain = 0; Fun funBefore = Fun.none; a.show(Fun.heart); for (int i = 0; i < 60 * 20; i++) { a.step(1 / 60f); funSeen.Add(a.fun); if (a.fun != funBefore && a.fun == Fun.heart) funAgain++; funBefore = a.fun; } bool funAlone = funSeen.SetEquals(new[] { Fun.none, Fun.heart }) && funAgain >= 4; a.play(Act.idle, true);
          Check("an idle action that somebody wants to see repeats, until something else is chosen", funAlone && a.only == Fun.none, funAgain); }
        // A pet shows its own idle actions when somebody asks, one at a time.
        foreach (var petWho in Style.Builtins.Where(x => !x.Human)) { var petDoes = Moves.Idle(petWho); if (petDoes.Length == 0) continue; var petAnim = new Animator { heading = -2 }; string petOdd = "";
          foreach (var petFun in petDoes) { petAnim.show(petFun); float petWet = 0, petPuffs = 0, petEar = 0, petLids = 1; int petTurns = 0; bool petWas = false; for (int petI = 0; petI < 60 * 13; petI++) { petAnim.step(1 / 60f); if (petI == 30) { petWet = petPuffs = petEar = 0; petLids = 1; }      /* the one before has faded by now */ petWet = Math.Max(petWet, petAnim.pose.drool); petPuffs = Math.Max(petPuffs, petAnim.pose.pant); petEar = Math.Max(petEar, petAnim.pose.earBack); petLids = Math.Min(petLids, petAnim.pose.eyeOpen); if (petAnim.fun == petFun && !petWas) petTurns++; petWas = petAnim.fun == petFun; }
            if (petTurns < 2 || petWet > 0.9f != (petFun == Fun.drool) || petPuffs > 0.9f != (petFun == Fun.pant) || petEar > 0.2f != (petFun == Fun.ears) || petLids < 0.3f != (petFun == Fun.blink)) petOdd += petFun + " " + petTurns + " " + petWet + " " + petPuffs + " " + petEar + " " + petLids + "; "; }
          petAnim.play(Act.idle, true); float petLater = 0; for (int petI = 0; petI < 300; petI++) { petAnim.step(1 / 60f); petLater = Math.Max(petLater, petAnim.pose.drool); } Check(petWho.id + " shows each idle action on its own, and then goes on as always", petOdd == "" && petLater > 0.9f && petAnim.fun == Fun.none && petDoes.Contains(Fun.drool) == petWho.Pug, petOdd); }
        // A whole pot of soup: the pot is in his hands while he drinks, his stomach gets round, and later it is gone again.
        foreach (float pan in new[] { -2f, -1.14f })
        {
            var who = new Animator { person = true, heading = pan, suits = Toys.Of(nezha), toys = Plaything.soup }; who.play(Act.play); float before = 0, round = 0, after = 9, loose = 0, bare = 99; V4 bronze = Style.Vec("94805A");
            for (int i = 0; i < 60 * 9.95; i++)
            {
                who.step(1 / 60f); float u = who.t; if (u < 2) before = Math.Max(before, who.mood.belly); if (u > 5 && u < 8.5f) round = Math.Max(round, who.mood.belly); after = who.mood.belly; var r = Seen(who, nezha, pan);
                if (u > 1.6f && u < 4.7f) { var ball = r.prims.First(q => q.info.x == (float)Stuff.paint && q.b.w == -1 && M.abs(q.sh.y - bronze.x) + M.abs(q.sh.z - bronze.y) < 0.01f); var mid = Person.Spot(who.pose, nezha, pan, V3.Mix(who.pose.fl, who.pose.fr, 0.5f)); loose = Math.Max(loose, M.hypot(ball.a.x - mid.x, ball.a.y - mid.y)); }
                if (u > 6.6f && u < 8.3f) { var skin = r.prims.Where(q => q.info.x == (float)Stuff.skin && q.b.w == -1).OrderByDescending(q => q.a.w).First(); var vest = r.prims.First(q => q.info.x == (float)Stuff.vest); bare = Math.Min(bare, new V3(vest.up.x, vest.up.y, vest.up.z).Length - new V3(skin.up.x, skin.up.y, skin.up.z).Length); }
            }
            Check("he holds the pot with both hands while he drinks, at " + pan, loose < 6, loose); Check("his stomach gets round, and is flat again when the next pot comes", before < 0.05f && round > 0.95f && after < 0.06f, before + " " + round + " " + after); Check("and his vest still goes around it", bare > 2, bare);
        }
        { var eater = Flying(Plaything.soup); float rest = -1; int meals = 0; bool ate = false; for (int i = 0; i < 60 * 78; i++) { float u = eater.anim.t; eater.step(1 / 60f, At(500, 500)); bool now = eater.anim.act == Act.play; if (ate && !now) { meals++; rest = Math.Max(rest, Moves.Meal - u % Moves.Meal); } ate = now; } Check("nobody takes the soup away before he has finished", meals > 0 && rest < 0.15f, meals + " " + rest); }
        // The big club: it lands on the ground twice, rests on his shoulder behind his head, and never goes through the floor.
        { int blows = 0; float deep = 99, ground = 0, behind = 99; bool hitting = false; for (float u = 0; u < 9.8f; u += 1 / 60f) { Moves.Club(u, out V3 at, out V3 way, out float slide, out float hit); V3 tip = at + way * (Moves.Tip - 11.5f - slide); deep = Math.Min(deep, tip.z); if (hit >= 0 && !hitting) blows++; hitting = hit >= 0; if (hit > 0.05f && hit < 0.4f) ground = Math.Max(ground, tip.z); if (u < 2.4f) behind = Math.Min(behind, -tip.x); if (M.abs(way.Length - 1) > 0.01f) blows = 99; }
          Check("the club lands on the ground twice, and rests behind his head", blows == 2 && deep > 10.5f && ground < 18 && behind > 5, blows + " " + deep + " " + ground + " " + behind); }
        // Arms that fit him: he never has to reach far, and an arm that does is neither thin nor fat. The club goes around his head, not through his face.
        {
            float Reach(Animator a) { V3 mid = a.pose.chest + new V3(-0.3f, 0, 3); return Math.Max((a.pose.fl - mid - new V3(0, 8.2f, 0)).Length, (a.pose.fr - mid + new V3(0, 8.2f, 0)).Length); }
            void Arms(Animator a, ref float thin, ref float fat) { var all = Seen(a, nezha, -2).prims; for (int i = 0; i + 1 < all.Count; i++) { Prim q = all[i], n = all[i + 1]; if (q.info.x == (float)Stuff.skin && n.info.x == (float)Stuff.skin && q.b.w > 0 && n.a.w == q.b.w && q.a.w / q.b.w is > 1.2f and < 1.23f) { thin = Math.Min(thin, q.a.w / (new V3(q.a.x - q.b.x, q.a.y - q.b.y, q.a.z - q.b.z).Length + new V3(n.a.x - n.b.x, n.a.y - n.b.y, n.a.z - n.b.z).Length)); fat = Math.Max(fat, q.a.w / 3.4f); } } }
            foreach (var (toy, fun, sec) in new[] { (Plaything.soup, Fun.none, 9.9f), (Plaything.club, Fun.none, 9.7f), (Plaything.none, Fun.shy, 3.8f) })
            {
                var a = new Animator { person = true, heading = -2, suits = Toys.Of(nezha) }; if (fun == Fun.none) { a.toys = toy; a.play(Act.play); } else a.show(fun); float far = 0, thin = 9, fat = 0, face = 99;
                for (int i = 0; i < 60 * sec; i++)
                {
                    a.step(1 / 60f); far = Math.Max(far, Reach(a)); Arms(a, ref thin, ref fat); if (toy != Plaything.club) continue;
                    Moves.Club(a.t, out _, out V3 way, out float slide, out _); for (float d = 14; d < 60; d += 2) { V3 near = a.pose.fr + way * (d - slide) - a.pose.head; if (near.x > 8) face = Math.Min(face, near.Length - 20 - (d < 46 ? 4 + 8 * M.clamp01((d - 26) / 20) : 12)); }
                }
                Check("his arms fit his body: " + (fun == Fun.none ? toy.ToString() : fun.ToString()), far < 45 && thin > 0.085f && fat < 1.25f, far + " " + thin + " " + fat); if (toy == Plaything.club) Check("and the club never goes through his face", face > -2, face);
            }
        }
        // His kung fu: one whirl, without a jump, always on a foot, and back to where he stood. It is for when somebody is away, and no idle action.
        foreach (float opH in new[] { -2f, -1.14f }) { var op = new Animator { person = true, heading = opH, suits = Toys.Of(nezha), toys = Plaything.opera }; op.play(Act.play); float opWas = 0, opJump = 0, opSum = 0, opHigh = 0, opReach = 0, opLow = 99, opTop = 0; for (int opI = 0; opI < 60 * 9.3; opI++) { op.step(1 / 60f); float opBy = M.wrapAngle(op.spin - opWas); opWas = op.spin; opJump = Math.Max(opJump, M.abs(opBy)); opSum += opBy;
              opHigh = Math.Max(opHigh, Math.Min(op.pose.hl.z, op.pose.hr.z)); opReach = new[] { opReach, (op.pose.fl - op.pose.chest).Length, (op.pose.fr - op.pose.chest).Length, (op.pose.hl - op.pose.hip).Length, (op.pose.hr - op.pose.hip).Length }.Max(); opLow = Math.Min(opLow, op.pose.hip.z); opTop = Math.Max(opTop, op.pose.fr.z); }
            Check("kung fu: one whirl, always on a foot, high and low at " + opH, M.abs(opSum - 2 * M.PI) < 0.05f && opJump < 0.25f && opHigh < 6 && opReach < 46 && opLow < 15.5f && Math.Max(opTop, op.pose.fl.z) > 50 && M.abs(M.wrapAngle(op.spin)) < 0.02f, $"{opSum} {opJump} {opHigh} {opReach} {opLow} {opTop}"); }
        { var op = Flying(Plaything.opera); float opEnd = -1; int opShows = 0; bool opOn = false; for (int opI = 0; opI < 60 * 78; opI++) { float opT = op.anim.t; op.step(1 / 60f, At(500, 500)); bool opNow = op.anim.act == Act.play; if (opOn && !opNow) { opShows++; opEnd = Math.Max(opEnd, Moves.Stage - opT % Moves.Stage); } opOn = opNow; } Check("he shows his kung fu while you are away, and always to the end", opShows > 0 && opEnd < 0.15f && !Moves.Idle(nezha).Any(x => x.ToString() == "opera"), opShows + " " + opEnd); }
        { var op = new Animator { person = true, heading = -2, suits = Toys.Of(nezha), toys = Plaything.opera }; op.play(Act.play); for (int opI = 0; opI < 60 * 4.4; opI++) op.step(1 / 60f); float opWas = op.spin, opFar = M.abs(opWas), opJump = 0; op.play(Act.walk); for (int opI = 0; opI < 90; opI++) { op.step(1 / 60f); opJump = Math.Max(opJump, M.abs(M.wrapAngle(op.spin - opWas))); opWas = op.spin; } Check("and turns back smoothly when he is stopped halfway", opFar > 1.5f && opJump < 0.6f && M.abs(op.spin) < 0.01f, opFar + " " + opJump); }
        Check("a picture has no idle actions", Moves.Idle(Style.Builtins.First(x => x.animal == Animal.picture)).Length == 0);
        { float jump = 0, miss = 0, body = 0; Moves.Kick(0, out V3 was2, out _, out _, out _); for (int i = 1; i < 2400; i++) { Moves.Kick(i / 120f, out V3 at, out _, out _, out _); jump = Math.Max(jump, (at - was2).Length); was2 = at; }
          float close = 99; { var c = new Animator { person = true, heading = -2, toys = Plaything.shuttlecock, suits = Toys.Of(nezha) }; c.play(Act.play); for (int i = 0; i < 1110; i++) { c.step(1 / 60f); Moves.Kick(c.t, out V3 at, out V3 up, out _, out _); for (int k = 0; k < 5; k++) close = Math.Min(close, (at + up * (4 * k) - c.pose.head).Length); } }
          Check("the shuttlecock flies around his head, not through his cheeks", close > 24.5f, close);
          var a = new Animator { person = true, heading = -2, toys = Plaything.shuttlecock, suits = Toys.Of(nezha) }; a.play(Act.play); int kicks = 0; for (int i = 0; i < 60 * 19; i++) { float before = a.t; a.step(1 / 60f); body = new[] { body, a.pose.head.Length, a.pose.fl.Length, a.pose.hl.Length }.Max(); float u = a.t % 9.2f; for (int k = 1; k < 6; k++) if (u >= k * 0.92f && u < k * 0.92f + 1 / 60f) { Moves.Kick(a.t, out V3 at, out _, out _, out _); var foot = k % 2 == 0 ? a.pose.hr : a.pose.hl; miss = Math.Max(miss, (at - foot).Length); kicks++; } }
          Check("the shuttlecock flies smoothly", jump < 5 && body < 110, jump + " " + body); Check("and meets his foot", kicks >= 9 && miss < 12, kicks + " kicks, " + miss); }
        float Sip(float sec, float h) { var r = Posed(Act.play, sec, h, Plaything.juice); return M.hypot(r.tip.x - r.mouth.x, r.tip.y - r.mouth.y); } var fronts = new[] { -2f, -1.57f, -1.14f };
        Check("he drinks through the straw, and then puts the glass down", fronts.Max(h => Sip(1.6f, h)) < 3 && fronts.Min(h => Sip(5.6f, h)) > 5, fronts.Max(h => Sip(1.6f, h)) + " " + fronts.Min(h => Sip(5.6f, h)));
        var dull = Posed(Act.play, 2, -2, Plaything.bored).look.lids; Check("when he is bored, straight and heavy lids cut his eyes in half", dull.x > 0.2f && dull.x < 0.4f && M.abs(dull.w) < 0.1f && Posed(Act.play, 2, -2, Plaything.shuttlecock).look.lids.x > 0.7f, dull.x + " " + dull.w);
        { Animator Still3(Act act, float sec, Plaything toy = Plaything.shuttlecock) { var a = new Animator { person = true, suits = Toys.Of(nezha), toys = toy, heading = -2 }; a.play(act); a.seek(sec); return a; }
          var d = Still3(Act.play, 2, Plaything.bored); Check("and he lies flat on his side with a blade of grass between his lips", M.hypot(d.pose.head.x - d.pose.hip.x, d.pose.head.y - d.pose.hip.y) > 35 && M.abs(d.pose.chest.z - d.pose.hip.z) < 3 && d.pose.head.z < 40 && d.mood.stalk == 1);
          float away = 0, apart = 99; int pushes = 0; for (int i = 0; i < 60; i++) { var a = Still3(Act.run, i / 30f); var r = Person.Build(a.pose, a.mood, nezha, -2, -1, i / 30f); apart = Math.Min(apart, M.hypot(r.look.ring.x - r.look.wheel.x, r.look.ring.y - r.look.wheel.y)); away = Math.Max(away, M.abs(a.pose.hl.x - a.pose.hr.x)); if (a.pose.hl.x < -10 || a.pose.hr.x < -10) pushes++; }
          var calm2 = Posed(Act.walk, 0.3f, -1.57f).look; Check("a wheel burns under each foot", calm2.ring.w > 0.5f && calm2.wheel.w > 0.5f && calm2.ring.z == 0 && M.abs(calm2.ring.x - calm2.wheel.x) > 10 && apart > 5, apart); Check("and he skates on them, one leg after the other", away > 20 && pushes > 10, away + " " + pushes);
          bool Off(Act x, Plaything y = Plaything.shuttlecock) { var r = Posed(x, 2, -2, y); return r.look.ring.w == 0 && r.look.wheel.w == 0 && !r.prims.Any(IsWheel); }
          var up = new[] { Act.walk, Act.run, Act.drag, Act.roll }; Check("he has them only while he flies, and puts them away to stand, sit, wait, sleep and play", Toys.Of(nezha).All(x => Off(Act.play, x)) && ((Act[])Enum.GetValues(typeof(Act))).All(x => Off(x) == !up.Contains(x)));
          { var a = Still3(Act.meow, 0.5f); Check("he talks with a laugh from ear to ear, with small pointed teeth", a.mood.wide > 10 && a.mood.open > 0.7f && a.mood.teeth > 2.5f, a.mood.wide + " " + a.mood.open + " " + a.mood.teeth); }
          { Mood Mimic(Fun f, float sec) { var a = Still3(Act.idle, 0.1f); a.fun = f; for (int i = 0; i < 90; i++) { a.funTime = sec; a.step(1 / 60f); a.fun = f; } return a.mood; }
            Check("his normal face has round eyes and a crooked smile with teeth", new[] { Act.idle, Act.walk, Act.sit }.All(x => { var q = Still3(x, 0.6f).mood; return q.wide > 8 && q.open > 0.1f && q.teeth == 1 && q.lidL > 0.9f && M.abs(q.smirk) > 0.7f; }));
            var glee = Still3(Act.purr, 0.6f).mood; Check("he laughs with his eyes shut and a wide grin of pointed teeth", glee.lidL < 0.1f && glee.lidR < 0.1f && glee.teeth > 2.7f && glee.wide > 9 && glee.smile > 2.2f, glee.wide);
            Mood fun1 = Mimic(Fun.laugh, 1), full1 = Mimic(Fun.puff, 2.3f), cool1 = Mimic(Fun.cool, 2.5f), cry1 = Mimic(Fun.cry, 2);
            Check("his funny laugh is the one from ear to ear, and he holds his breath with a small mouth and worried brows", fun1.wide > 10 && fun1.teeth > 2.5f && fun1.lidL > 0.85f && full1.puff > 0.8f && full1.lidL > 0.85f && full1.wide < 3.3f && full1.cross > 0.6f && full1.frownL < -0.5f && full1.browL > 1.2f);
            { float FaceWide(Fun f, out float deep) { var r = Posed(Act.idle, 0.5f, -1.57f, Plaything.shuttlecock, Accessory.none, f); float w = 0, d = 0; foreach (var q in r.prims) if (q.info.x == (float)Stuff.face && q.b.w == -1) { w = Math.Max(w, M.abs(q.a.x - r.look.headC.x) + M.abs(q.up.x)); d = Math.Max(d, r.look.headC.y - q.a.y + q.a.w); } deep = d; return w; }
              float plainWide = FaceWide(Fun.none, out float plainDeep), fullWide = FaceWide(Fun.puff, out float fullDeep); Check("full cheeks hang lower, but are no wider than his face", fullWide < plainWide * 1.02f && fullDeep > plainDeep + 0.5f, plainWide + " " + fullWide + " " + plainDeep + " " + fullDeep); }
            { Mood shy1 = Mimic(Fun.shy, 1), hello1 = Mimic(Fun.wave, 1.2f); Check("he says hello and smiles shyly with round teeth, and only the shy one stares", shy1.teeth > 3.9f && hello1.teeth > 3.9f && hello1.open < 0.45f && shy1.open > 0.5f && shy1.stare > 0.9f && hello1.stare < 0.05f && shy1.blush > 1.4f);
              foreach (float h in new[] { -2f, -1.14f }) { var a = Still3(Act.idle, 0.1f); a.heading = h; a.show(Fun.shy); for (int i = 0; i < 80; i++) a.step(1 / 60f); var hand = Person.Spot(a.pose, nezha, h, h < -1.6f ? a.pose.fr : a.pose.fl); var c = Seen(a, nezha, h).look.headC; Check("he scratches his head where the hair is, at " + h, hand.y - c.y > 7 && hand.y - c.y < 24 && M.abs(hand.x - c.x) < 23 && hand.z - c.z > 7, $"{hand.x - c.x} {hand.y - c.y} {hand.z - c.z}"); } }
            Check("he cries with open eyes, and grins below the sunglasses", cry1.tears > 0.8f && cry1.lidL > 0.8f && cry1.smile < -1.5f && cry1.open > 0.6f && cool1.teeth > 2.5f && cool1.frownL > 0.7f && cool1.lidL > 0.8f); }
          { bool turned = true; int poured = 0; foreach (float h in new[] { -2f, -1.14f, 0, 1, 3 }) { var a = new Animator { person = true, suits = Toys.Of(nezha), toys = Plaything.pee, heading = h }; a.play(Act.play); a.seek(4); turned &= M.sin(h + a.spin) > 0.5f; if (Seen(a, nezha, h + a.spin).prims.Count > Person.Build(a.pose, a.mood, nezha, h + a.spin).prims.Count + 15) poured++; a.seek(7.1f); turned &= M.abs(a.spin) < 0.02f; }
            Check("for a pee break he turns his back on us, and comes back", turned); Check("and it goes into the pot", poured == 5, poured);
            // As in the film, one thing after the other: off he trots, his hand, the water. Nothing is shown that isn't there, and the pot stays where it is.
            { float Since(Func<Moves.Break, float> what) { for (float lt = 0; lt < 7.2f; lt += 0.02f) if (what(Moves.Pee(lt)) > 0.5f) return lt; return 99; } float trotAt = Since(l => l.trot), handAt = Since(l => l.spread), wetAt = Since(l => l.flow);
              Check("he trots off at once, spreads out his hand, and then the water runs", trotAt < 0.6f && trotAt < handAt && handAt < 2 && handAt < wetAt && wetAt < 3, $"{trotAt} {handAt} {wetAt}");
              V4 green = Style.Vec("16804A"); RigFrame PeeAt(float sec, out Pose how) { var a = new Animator { person = true, suits = Toys.Of(nezha), toys = Plaything.pee, heading = -2 }; a.play(Act.play); a.seek(sec); how = a.pose; return Seen(a, nezha, -2 + a.spin); }
              V3 PotIn(float sec) { var leg = PeeAt(sec, out _).prims.First(q => M.abs(q.sh.y - green.x) + M.abs(q.sh.z - green.y) + M.abs(q.sh.w - green.z) < 1e-3f); return new V3(leg.a.x, leg.a.y, leg.a.z); }
              float slid = Math.Max((PotIn(0.8f) - PotIn(4)).Length, (PotIn(5.7f) - PotIn(4)).Length); Check("the pot is on the left, and stays where it is when he turns around", slid < 0.1f && PotIn(4).x < PeeAt(4, out _).look.headC.x - 15, slid);
              PeeAt(4, out Pose spread1); float face1 = -2 + M.wrapAngle(Moves.PotAt + 2), across1 = (spread1.fl.x - spread1.chest.x) * M.cos(face1) - (spread1.fl.y - spread1.chest.y) * M.sin(face1); Check("his left hand is spread out to the left, and not raised", across1 < -18 && spread1.fl.z < spread1.chest.z - 5, across1 + " " + spread1.fl.z); }
            // His treat falls in front of his face, never into his cheek, and the hand that catches it can be seen, too
            { float inside = 99; V4 fruit = Style.Vec("D81E2C"); int seenFruit = 0; foreach (float h in new[] { -2.6f, -2, -1.57f, -1.14f, -0.6f }) for (float sec = 0.1f; sec < 4; sec += 0.1f) { var a = new Animator { person = true, suits = Toys.Of(nezha), heading = h }; a.play(Act.treat); a.seek(sec); var r = Seen(a, nezha, h); foreach (var q in r.prims) if (M.abs(q.sh.y - fruit.x) + M.abs(q.sh.z - fruit.y) + M.abs(q.sh.w - fruit.z) < 1e-3f) { inside = Math.Min(inside, (q.a.z - r.look.headC.z) / r.look.headC.w); seenFruit++; } }
              Check("his treat falls in front of his cheeks, not into them", inside > 29 && seenFruit > 200, inside + " " + seenFruit); }
            var b = new Animator { person = true, suits = Toys.Of(nezha), toys = Plaything.pee, heading = -2 }; b.play(Act.play); float swing = 0, last = 0; for (int i = 0; i < 400; i++) { if (i == 180) b.play(Act.idle); b.step(1 / 60f); swing = Math.Max(swing, M.abs(b.spin - last)); last = b.spin; } Check("and turns smoothly, also when somebody comes back too early", swing < 0.5f && M.abs(b.spin) < 0.01f, swing); }
          Check("without them he is on the ground", new[] { Act.idle, Act.sit, Act.loading, Act.sleep }.All(x => Still3(x, 2).pose.lift < 1.5f)); { var a = Still3(Act.loading, 1); Check("sparks go round while the computer is busy", Person.Build(a.pose, a.mood, nezha, -2, 0.3f).prims.Count == Person.Build(a.pose, a.mood, nezha, -2).prims.Count + 8); }
          Check("and they are always behind him", new[] { Act.walk, Act.run, Act.drag }.All(x => new[] { -2f, -0.4f, 1.57f }.All(h => { var r = Posed(x, 1.2f, h); return r.prims.Where(IsWheel).Max(q => q.a.z + Size(q)) < r.prims.Where(q => !IsWheel(q)).Min(q => q.b.w >= 0 ? Math.Min(q.a.z, q.b.z) : q.a.z); })));
          bool IsWheel(Prim q) => q.info.x == (float)Stuff.gold && q.info.y == 1; float Size(Prim q) => Math.Max(q.a.w, M.abs(q.b.z) + M.abs(q.up.z));
          float grip = 0, seat = 0; for (int i = 0; i < 200; i++)
          {
              float t = i * 0.05f; Moves.Spear(t, out V3 at, out V3 way, out _); var a = Still3(Act.play, t, Plaything.spear); foreach (var hand in new[] { a.pose.fl, a.pose.fr }) grip = Math.Max(grip, new[] { 1f, -1f }.Min(y => V3.Cross(new V3(hand.x, hand.y * y, hand.z) - at, way).Length));
              a = Still3(Act.play, t, Plaything.pig); seat = Math.Max(seat, M.abs(a.pose.hip.z - 42)); if (a.mood.wheel != 0) seat = 99;
          }
          Check("he holds the spear with both hands", grip < 1, grip); Check("and the pig carries him without his wheels", seat < 1, seat); }
        Check("and a bell and a bow are for pets only", new[] { Accessory.collar, Accessory.bow }.All(x => !Style.Wears(Animal.person).Contains(x) && Style.Wears(Animal.cat).Contains(x) && Enumerable.Range(0, 200).All(_ => Style.Surprise(Animal.person).accessory != x) && Style.FromJson(new Dictionary<string, object> { ["animal"] = "person", ["accessory"] = x.ToString() }).accessory == Accessory.none));
        // The Huntian Ling: a wide arch on both sides, never in front of his face, and no second red scarf while he flies
        { bool Cloth(Prim q) => q.info.x == (float)Stuff.red && q.info.y == 12; Check("the Huntian Ling is for people only", Style.Wears(Animal.person).Contains(Accessory.silk) && !Style.Wears(Animal.cat).Contains(Accessory.silk) && Enumerable.Range(0, 300).All(_ => Style.Surprise(Animal.cat).accessory != Accessory.silk) && Posed(Act.idle, 1, -2).prims.Count(Cloth) == 0);
          float leftArch = 0, rightArch = 0, covered = 99; foreach (float h in new[] { -2.3f, -2, -1.57f, -1.14f, -0.85f }) foreach (Act act in new[] { Act.idle, Act.walk, Act.run, Act.sit }) for (float sec = 0.2f; sec < 3; sec += 0.4f)
          {
              var r = Posed(act, sec, h, Plaything.shuttlecock, Accessory.silk); var c = r.look.headC; V3 front = new V3(r.look.headF.x, r.look.headF.y, 0) * 8; if (act == Act.idle) { leftArch = Math.Max(leftArch, c.x - r.prims.Where(Cloth).Min(q => q.a.x)); rightArch = Math.Max(rightArch, r.prims.Where(Cloth).Max(q => q.a.x) - c.x); }
              foreach (var q in r.prims.Where(Cloth)) if (q.a.z > c.z) covered = Math.Min(covered, M.hypot(q.a.x - c.x - front.x, (q.a.y - c.y + 8 - front.y) * 1.1f) - q.a.w);
          }
          Check("it floats in a wide arch on both sides", leftArch > 32 && rightArch > 32, leftArch + " " + rightArch); Check("and never in front of his face", covered > 12, covered); { float band = Posed(Act.idle, 1, -2, Plaything.shuttlecock, Accessory.silk).prims.Where(Cloth).Max(q => q.a.w); Check("it is a thin ribbon", band > 1.4f && band < 1.8f, band); }
          int bends = 99, flips = 99; for (float sec = 0.3f; sec < 4; sec += 0.5f) { var l = Posed(Act.idle, sec, -1.57f, Plaything.shuttlecock, Accessory.silk).prims.Where(Cloth).ToList(); int each = l.Count / 2; for (int part = 0; part < 2; part++) { int bend = 0, flip = 0; float last = 0; for (int i = part * each + 1; i < (part + 1) * each; i++) { Prim q = l[i - 1], n = l[i]; float turn = (q.b.x - q.a.x) * (n.b.y - n.a.y) - (q.b.y - q.a.y) * (n.b.x - n.a.x); if (M.abs(turn) > 0.05f) { if (turn * last < 0) bend++; last = turn; } if ((n.up.x > 0.66f) != (q.up.x > 0.66f)) flip++; } bends = Math.Min(bends, bend); flips = Math.Min(flips, flip); } } Check("and it snakes and turns over", bends >= 3 && flips >= 4, bends + " " + flips);
          bool Plain(Prim q) => q.info.x == (float)Stuff.red && q.b.w == -2 && q.a.w > 1.9f; Check("and then he flies without the other scarf", Posed(Act.run, 1, -2).prims.Any(Plain) && !Posed(Act.run, 1, -2, Plaything.shuttlecock, Accessory.silk).prims.Any(Plain)); }
        Check("the Qiankun Ring is for people only", Style.Wears(Animal.person).Contains(Accessory.ring) && !Style.Wears(Animal.cat).Contains(Accessory.ring) && Enumerable.Range(0, 300).All(_ => Style.Surprise(Animal.cat).accessory != Accessory.ring) && Posed(Act.idle, 0.1f, -1.57f, Plaything.shuttlecock, Accessory.ring).prims.Count > Posed(Act.idle, 0.1f, -1.57f).prims.Count);
        // Windows adds a soft edge to what is behind it. A colour brighter than its edge allows runs over, and skin gets a turquoise line.
        using (var to = new Surface(240, 220)) { int bright = 0; foreach (Act act in new[] { Act.idle, Act.run, Act.sit, Act.roll }) { Renderer.Shared.Draw(Posed(act, 0.4f, -1.9f), to, 1); var b = new byte[240 * 220 * 4]; System.Runtime.InteropServices.Marshal.Copy(to.bits, b, 0, b.Length); for (int i = 0; i < b.Length; i += 4) if (Math.Max(b[i], Math.Max(b[i + 1], b[i + 2])) > b[i + 3] + 1) bright++; } Check("no colour is brighter than its edge allows", bright == 0, bright); }
        // Only the part of the picture that he fills is drawn. Nothing of him may be missing, and nothing of the picture before may stay.
        {
            int differ = 0, most = 0, drawn = 0; var r = Renderer.Shared; byte[] Bytes(RigFrame q, float z, float low) { using (var to = new Surface((int)(240 * z), (int)(220 * z))) { r.Draw(q, to, z, 0, low); var b = new byte[to.w * to.h * 4]; System.Runtime.InteropServices.Marshal.Copy(to.bits, b, 0, b.Length); return b; } }
            void Same(RigFrame q) { foreach (var (z, low) in new[] { (0.72f, 0f), (1.8167f, 27f) }) { r.whole = true; var all = Bytes(q, z, low); r.whole = false; var part = Bytes(q, z, low); drawn++; for (int i = 0; i < all.Length; i++) if (all[i] != part[i]) { differ++; most = Math.Max(most, Math.Abs(all[i] - part[i])); } } }
            try
            {
                foreach (Act act in Enum.GetValues(typeof(Act))) if (act != Act.play) foreach (float h in new[] { -2f, 0.4f }) Same(Posed(act, 0.6f, h));
                foreach (var toy in Toys.Of(nezha)) foreach (float sec in new[] { 1.3f, 5.2f }) Same(Posed(Act.play, sec, -1.9f, toy)); Same(Posed(Act.run, 1, -0.3f, Plaything.shuttlecock, Accessory.silk)); Same(Posed(Act.idle, 1, -2, Plaything.shuttlecock, Accessory.silk));
            }
            finally { r.whole = false; }
            Check("drawing only the part he fills gives the same picture", differ == 0, differ + " of " + drawn + " pictures, most " + most);
        }
        Check("a picture that takes 11 of 16.7 ms doesn't hold up the next one in the settings window, and a slow one leaves time for the buttons", !Studio.Early(1000 / 60.0 - 11, 11) && Studio.Early(10, 40));
        crowd = 0; float left3 = 999, right3 = 0, top3 = 0, low3 = 999; string widest = ""; int seen = 0, missed = 0; void Measure(RigFrame r, string what)
        {
            foreach (var q in r.prims)       // points all around the shape: the shader must not pass over any of them
            {
                var c = Renderer.Reach(q, 0.01f); V3 a = new V3(q.a.x, q.a.y, 0), b = new V3(q.b.x, q.b.y, q.b.z), up = new V3(q.up.x, q.up.y, q.up.z);
                for (int i = 0; i < 24; i++)
                {
                    float x = M.cos(i * M.PI / 12), y = M.sin(i * M.PI / 12); V3 way = new V3(x, y, 0), at;
                    if (q.b.w >= 0) at = i % 2 == 0 ? a + way * q.a.w : b + way * q.b.w;
                    else if (q.b.w < -1.5f) at = a + b * x + up * y + way * q.a.w;
                    else { float z = M.sin(i * 1.7f), o = M.cos(i * 1.7f); at = a + (b * x + up * y) * o + V3.Cross(b, up).Unit * (q.a.w * z); }
                    seen++; if (M.hypot(at.x - c.x, at.y - c.y) > Math.Sqrt(c.z)) missed++;
                }
            }
            crowd = Math.Max(crowd, r.prims.Count); foreach (var q in r.prims) foreach (var (c, z) in q.b.w >= 0 ? new[] { (q.a, q.a.w), (q.b, q.b.w) } : new[] { (q.a, Math.Max(q.a.w, Math.Max(new V3(q.b.x, q.b.y, q.b.z).Length, new V3(q.up.x, q.up.y, q.up.z).Length))) })
                { if (c.y + z > top3) widest = what; left3 = Math.Min(left3, c.x - z); right3 = Math.Max(right3, c.x + z); top3 = Math.Max(top3, c.y + z); low3 = Math.Min(low3, c.y - z); }
        }
        for (int k = 0; k < 6; k++) { float h = k * M.PI / 3 + 0.4f; foreach (Accessory w in Enum.GetValues(typeof(Accessory))) { foreach (Act act in Enum.GetValues(typeof(Act))) if (act != Act.play) foreach (float sec in new[] { 0.15f, 1.4f }) if (act != Act.treat || sec > 1) Measure(Posed(act, sec, h, Plaything.shuttlecock, w), act + " " + w); foreach (var toy in Toys.Of(nezha)) foreach (float sec in new[] { 0.7f, 1.5f, 3.6f, 5.35f, 6.6f, 8.6f }) Measure(Posed(Act.play, sec, h, toy, w), toy + " " + w); } }
        foreach (var toy in new[] { Plaything.club, Plaything.soup }) foreach (float h in new[] { -2.6f, -2, -1.14f, -0.5f }) for (float sec = 0.1f; sec < 9.9f; sec += 0.15f) Measure(Posed(Act.play, sec, h, toy), toy + " " + sec);      // the longest swings
        foreach (Fun fun in Enum.GetValues(typeof(Fun))) foreach (var w in new[] { Accessory.none, Accessory.santa, Accessory.glasses }) Measure(Posed(Act.idle, 0.1f, -2, Plaything.shuttlecock, w, fun), fun + " " + w);
        Check("a person never has too many parts", crowd > 60 && crowd <= Renderer.Most, crowd); Check("the shader knows how far each of them reaches", seen > 100000 && missed == 0, missed + " of " + seen); Check("and is never cut off at the edge", left3 > 0 && right3 < 240 && low3 > 0 && top3 < 220, $"{left3:0} to {right3:0}, {low3:0} to {top3:0} ({widest})");
        Check("his things have no wheels and no shadow", Toys.Of(nezha).Where(x => x != Plaything.bored).Concat(new[] { Plaything.none }).All(x => { var r = Person.Alone(x, nezha); return r.person && r.look.ring.w == 0 && r.look.wheel.w == 0 && r.look.extra.w == 0 && r.prims.Count > 2 && r.prims.Count < 60; }));
        foreach (var l in new[] { Lang.English, Tongue2("km") }) { Lang.Use(l.id); Check("texts for people and for pets differ in " + l.id, nezha.Text("move.walk") != Who("midnight").Text("move.walk") && nezha.Text("edit.mainColour") != Who("midnight").Text("edit.mainColour") && nezha.Text("move.sleep") == Who("midnight").Text("move.sleep") && nezha.Text("reacts.alone") != Lang.L("reacts.alone")); }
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
        step = "laser tiles"; s.OpenTab(5); foreach (bool on in new[] { true, false }) { model.Laser = on; Wait(0.1); s.ScrollTo(300); Wait(0.2); s.Snap(Path.Combine(dir, on ? "studio-laser.png" : "studio-dot.png")); }
        { string pet = model.Current.id; model.Select("nezha"); model.Laser = true; s.OpenTab(5); Wait(0.2); s.ScrollTo(300); Wait(0.2); s.Snap(Path.Combine(dir, "studio-spear.png")); model.Laser = false; model.Select(pet); } s.OpenTab(0);
        step = "heads"; s.Dress("parts"); foreach (var id in new[] { "midnight", "puppy", "foldedpug", "bulldog", "panda", "frog" }) { model.Select(id); Wait(0.3); s.Snap(Path.Combine(dir, "head-" + id + ".png")); } s.Dress("yarn");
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
        // The list fades out, and right after that its button does nothing for a moment. On a busy computer this takes longer, so press until it opens.
        void Drop() { for (int i = 0; i < 20 && !s.MoreOpen; i++) { s.OpenMore(); if (!s.MoreOpen) Wait(0.1); } }
        step = "font of the list"; string before = model.set.language, listFonts = ""; bool sameFont = true;
        foreach (var id in new[] { "km", "en" })
        {
            model.Speak(id); Wait(0.1); Drop(); Wait(0.3); var rows = ((System.Windows.Controls.StackPanel)((System.Windows.Controls.Border)s.More).Child).Children.OfType<System.Windows.Controls.Button>().Select(b => ((System.Windows.Controls.TextBlock)((System.Windows.Controls.Border)b.Content).Child).FontFamily.Source).ToArray();
            sameFont &= s.MoreOpen && rows.Length > 2 && rows.All(x => x == Lang.Font); listFonts += id + " " + (s.MoreOpen ? "" : "not open ") + rows.Length + ": " + string.Join(" / ", rows.Distinct()) + "  "; Studio.Snap(s.More, Path.Combine(dir, "more-" + id + ".png")); s.CloseMore(); Wait(0.3);
        }
        Check("the list that drops down has the font of the window", sameFont, listFonts); model.Speak(before); Wait(0.1);
        step = "other pets"; Check("cats, dogs and bears have a tab, and the others a list, with NeZha", s.Kinds == "cat dog bear | fox bunny person picture", s.Kinds); Wait(0.3); Drop(); Wait(0.4); bool open = s.MoreOpen; Shot(Path.Combine(dir, "more-screen.png")); Studio.Snap(s.More, Path.Combine(dir, "more.png"));
        ((System.Windows.Controls.Button)((System.Windows.Controls.StackPanel)((System.Windows.Controls.Border)s.More).Child).Children[1]).RaiseEvent(new System.Windows.RoutedEventArgs(System.Windows.Controls.Primitives.ButtonBase.ClickEvent)); Wait(0.3); Check("the list drops down, and folds up when you choose", open && !s.MoreOpen && model.Current.animal == Animal.bunny && bad == null, bad);
        string rabbit = s.Chosen; model.Speak("fr"); Wait(0.1); string lapin = s.Chosen; model.Speak("en"); model.Select("frog"); Wait(0.1); string frog = s.Chosen; s.Snap(Path.Combine(dir, "studio-chosen.png")); model.Select("pug"); Wait(0.1); Check("the list is called after the pet you chose from it", rabbit == "Bunny" && lapin == "Lapin" && frog == "Picture / emoji" && s.Chosen == "Other", rabbit + ", " + lapin + ", " + frog + ", " + s.Chosen);
        step = "bamboo"; model.Select("bear"); s.OpenTab(5); Wait(0.1); bool wrong = s.Offers("toy.bamboo"); model.Select("panda"); Wait(0.3); s.Snap(Path.Combine(dir, "studio-panda.png")); Check("the panda is offered bamboo, and the bear isn't", s.Offers("toy.bamboo") && s.Offers("toy.juice") && !wrong && bad == null, bad); s.OpenTab(0);
        step = "people"; model.set.toy = "mouse"; model.Visit(Animal.person); Wait(0.5); Check("the list is called NeZha when he is chosen, and he has his own style", s.Chosen == "NeZha" && model.Current.id == "nezha" && s.Shown == 1 && s.Greeting == "HELLO!" && bad == null, bad);
        for (int i = 0; i < 6; i++) { s.OpenTab(i); Wait(0.2); s.Snap(Path.Combine(dir, "nezha-" + i + ".png")); }
        Check("he is offered his own games", s.Offers("toy.shuttlecock") && s.Offers("toy.juice") && s.Offers("toy.bored") && !s.Offers("toy.yarn") && !s.Offers("toy.fish")); int moved = s.ClickForm(5); Check("and the pets keep their toy", model.set.toy == "mouse" && model.set.game != "mouse", moved + " presses, " + model.set.game + ", " + model.set.toy); model.set.toy = "yarn"; model.set.game = "shuttlecock";
        s.OpenTab(0); foreach (var act in new[] { Act.meow, Act.roll, Act.purr, Act.play, Act.treat }) { s.Play(act); Wait(0.45); s.Snap(Path.Combine(dir, "nezha-" + act + ".png")); } s.Play(Act.idle); Wait(0.6); s.Snap(Path.Combine(dir, "nezha-idle.png"));
        step = "idle actions"; int shown = s.PressIdle(); Wait(1.5); s.Snap(Path.Combine(dir, "studio-idle.png")); Check("every idle action has a button that shows it", shown == 9, shown); string cut = "";
        foreach (var id in new[] { "fr", "km", "ko", "zh-Hans" }) { model.Speak(id); Wait(0.2); s.Snap(Path.Combine(dir, id + "-nezha.png")); if (s.PressIdle() != 9 || !s.IdleFits) cut += id + " "; Wait(0.1); s.Snap(Path.Combine(dir, id + "-nezha-idle.png")); } Check("and every word of them fits, in any language", cut == "", cut); model.Speak("en"); model.Visit(Animal.cat); Wait(0.3); s.Snap(Path.Combine(dir, "nezha-and-back.png"));
        string few = "", hid = ""; foreach (var id in new[] { "midnight", "pug", "foldedpug", "bulldog", "panda", "fox", "bunny", "frog" }) { model.Select(id); Wait(0.1); int own = s.PressIdle(); if (own != Moves.Idle(model.Current).Length) few += id + " " + own + " "; foreach (var l in new[] { "en", "fr", "km", "ko", "zh-Hans" }) { model.Speak(l); s.PressIdle(); Wait(0.1); if (!s.IdleFits) hid += id + " " + l + " "; if (id == "pug" || id == "frog") s.Snap(Path.Combine(dir, l + "-idle-" + id + ".png")); } model.Speak("en"); }
        Check("pets have buttons for their own idle actions", few == "", few); Check("and their words fit as well", hid == "", hid); model.Visit(Animal.cat); Wait(0.1); Check("and back to the pets", !model.Current.Human && bad == null, bad);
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
