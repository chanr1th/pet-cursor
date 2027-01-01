using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Threading;
using System.Web.Script.Serialization;
using Microsoft.Win32;

static class Store
{
    /// Tests set PETCURSOR_DIR and get their own settings, so they never touch the real ones.
    static readonly string test = Environment.GetEnvironmentVariable("PETCURSOR_DIR"), home = Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData);
    public static readonly string Folder = test ?? Path.Combine(home, "Pet Cursor");
    static Store()
    {
        if (test == null) try { Adopt(Path.Combine(home, "Cat Cursor"), Folder); } catch (Exception e) when (e is IOException || e is UnauthorizedAccessException) { }
        Directory.CreateDirectory(Folder);
    }
    /// The app used to be called Cat Cursor. What it had saved is copied once, all or nothing, and the old folder stays as it is.
    public static void Adopt(string old, string folder)
    {
        if (Directory.Exists(folder) || !Directory.Exists(old)) return;
        string t = folder + ".new"; Directory.CreateDirectory(t);
        foreach (var f in Directory.GetFiles(old, "*", SearchOption.AllDirectories)) { string to = t + f.Substring(old.Length); Directory.CreateDirectory(Path.GetDirectoryName(to)); File.Copy(f, to, true); }
        Directory.Move(t, folder);
    }
    public static void Write(string name, object o)
    {
        string p = Path.Combine(Folder, name), t = p + ".new";
        File.WriteAllText(t, new JavaScriptSerializer().Serialize(o), new System.Text.UTF8Encoding(false));      // this one takes half an emoji too, the usual one throws
        if (File.Exists(p)) File.Replace(t, p, null); else File.Move(t, p);
    }
}

sealed class Settings
{
    public string selected = "midnight", language = "", look = "yarn", toy = "yarn", game = "shuttlecock";       // no language follows the computer. toy: what pets play with, game: what people do
    public bool enabled = true, hidePointer = true, showDot = true, hideTyping = true, naps = true, sounds = true, laser = false;
    public string[] mute = { };                     // the kinds of sound that are switched off, so that a new kind is on at first
    public double size = 72, opacity = 1, soundVolume = 0.5;
}

sealed class Model
{
    public Settings set = new Settings();
    /// The chosen design, for drawings that don't know the model.
    public static volatile bool Red = true;
    public static string Accent => Red ? "C23A54" : "E5B437";
    public void Dress(string look) { set.look = look; Red = look != "parts"; SaveSoon(); }
    public readonly List<Style> custom = new List<Style>();
    volatile Style now = Style.Builtins[0];
    readonly Dictionary<Animal, string> last = new Dictionary<Animal, string>();      // the pet you had of every kind
    public Style Current => now;                    // the cat's thread reads this, so a style is replaced, never changed in place
    public event Action Changed;                    // the style, or the list of styles
    public event Action Toggled, Spoke;             // Spoke: another language was chosen
    Timer saving;

    public Model()
    {
        var js = new JavaScriptSerializer(); string s = Path.Combine(Store.Folder, "settings.json"), l = Path.Combine(Store.Folder, "styles.json");
        try { if (File.Exists(s)) set = js.Deserialize<Settings>(File.ReadAllText(s)) ?? set; } catch (Exception e) when (e is ArgumentException || e is InvalidOperationException || e is IOException) { }
        set.size = Math.Max(36, Math.Min(150, set.size)); set.opacity = Math.Max(0.3, Math.Min(1, set.opacity)); set.soundVolume = Math.Max(0.05, Math.Min(1, set.soundVolume)); set.mute = set.mute ?? new string[0];
        Lang.Use(set.language); Red = set.look != "parts";
        try { if (File.Exists(l)) custom.AddRange(js.Deserialize<List<Dictionary<string, object>>>(File.ReadAllText(l)).Select(Style.FromJson)); }
        catch (Exception e) when (!(e is OutOfMemoryException)) { custom.Clear(); try { File.Copy(l, Path.Combine(Store.Folder, "styles-unreadable-" + DateTime.Now.ToString("yyyyMMddHHmmss") + ".json")); } catch (IOException) { } }
        now = Find(); last[now.animal] = now.id;
    }
    Style Find() => custom.Concat(Style.Builtins).FirstOrDefault(x => x.id == set.selected) ?? Style.Builtins[0];
    public IEnumerable<Style> All => Style.Builtins.Concat(custom);
    /// All pets of one kind, your own first.
    public IEnumerable<Style> Shelf(Animal a) => custom.AsEnumerable().Reverse().Concat(Style.Builtins).Where(x => x.animal == a);
    void Touch() { now = Find(); last[now.animal] = now.id; SaveSoon(); Changed?.Invoke(); }
    public void Select(string id) { set.selected = id; Touch(); }
    /// Changes to another kind of pet: the one you had last, or else the first on the shelf.
    public void Visit(Animal a) { if (a != now.animal) Select((Shelf(a).FirstOrDefault(x => last.TryGetValue(a, out var id) && x.id == id) ?? Shelf(a).First()).id); }

    /// Changing a built-in style makes a copy first, so the originals always stay.
    public void Edit(Action<Style> change)
    {
        var old = now; var s = old.Copy(); change(s);
        if (s.Key == old.Key) return;
        if (s.IsBuiltin) { s.id = NewId(); if (s.name == old.name) s.name = Lang.L("edit.copyName", "name", old.Title); custom.Add(s); set.selected = s.id; }
        else { int i = custom.FindIndex(x => x.id == s.id); if (i < 0) return; custom[i] = s; }
        Touch();
    }
    static string NewId() => Guid.NewGuid().ToString().ToUpperInvariant();
    public void Add(Style s) { custom.Add(s); Select(s.id); }
    public void Duplicate() { var s = now.Copy(); s.id = NewId(); s.name = CopyName(now.Title); Add(s); }
    /// "My Fox", and not "My My Fox" for a copy of a copy.
    public static string CopyName(string n)
    {
        var around = Lang.L("edit.copyName").Split(new[] { "{name}" }, StringSplitOptions.None); string a = around[0], b = around[around.Length - 1];
        return (a + b) != "" && n.StartsWith(a, StringComparison.Ordinal) && n.EndsWith(b, StringComparison.Ordinal) && n.Length > a.Length + b.Length ? n : Lang.L("edit.copyName", "name", n);
    }
    public void Speak(string id) { set.language = id; Lang.Use(id); SaveSoon(); Spoke?.Invoke(); }
    public void Remove(Style s) { custom.RemoveAll(x => x.id == s.id); if (set.selected == s.id) set.selected = Shelf(s.animal).First().id; Touch(); }
    public void UsePicture(string file) { string n = NewId() + Path.GetExtension(file); File.Copy(file, Path.Combine(Store.Folder, n)); Edit(s => { s.animal = Animal.picture; s.imageFile = n; }); }

    public void Toggle(bool on) { if (set.enabled == on) return; set.enabled = on; SaveSoon(); Toggled?.Invoke(); }
    /// What the current character does when it is left alone. People have their own games, so choosing one of those leaves the pets' toy as it is.
    public Plaything Game { get { var s = now; return Toys.Read(s.Human ? this.set.game : this.set.toy, Toys.Of(s)); } set { if (now.Human) this.set.game = value.ToString(); else this.set.toy = value.ToString(); SaveSoon(); } }
    /// Whether this kind of sound is switched on, whatever the main switch says.
    public bool Hears(Noise n) => !set.mute.Contains(n.ToString());
    public void Hear(Noise n, bool on) { var rest = set.mute.Where(x => x != n.ToString()); set.mute = (on ? rest : rest.Concat(new[] { n.ToString() })).ToArray(); SaveSoon(); }     // a new list each time, because the pet's thread reads it
    /// Lets you hear one kind of sound, or the first one that is on.
    public void Sample(Noise? n = null) { foreach (Noise x in Enum.GetValues(typeof(Noise))) if (n == null ? Hears(x) : n == x) { Sound(Sounds.Sample(x)); return; } }
    public void Sound(Act a) { if (set.sounds && Sounds.Kind(a) is Noise n && Hears(n)) Sounds.Play(a, now.animal, set.soundVolume); }
    /// What marks the place where you click. A person has the tip of a spear where a pet has the laser.
    public string Dot => !set.laser ? "dot" : Current.Human ? "spear" : "laser";
    /// The dot under the pet can be the light of a laser. Asking for it also shows it.
    public bool Laser { get => set.laser && set.showDot && set.hidePointer; set { set.laser = value; if (value) set.showDot = set.hidePointer = true; SaveSoon(); Changed?.Invoke(); } }

    public void SaveSoon() { if (saving == null) saving = new Timer(_ => Save()); saving.Change(400, Timeout.Infinite); }
    public void Save()
    {
        saving?.Change(Timeout.Infinite, Timeout.Infinite);        // this is the save that was waiting
        lock (custom) try { Store.Write("settings.json", set); Store.Write("styles.json", custom.ToArray().Select(s => s.ToJson()).ToArray()); }
            catch (Exception e) when (e is IOException || e is UnauthorizedAccessException) { }        // disk full or locked: try again at the next change
    }

    const string Run = @"Software\Microsoft\Windows\CurrentVersion\Run";
    public bool AtLogin
    {
        get { using (var k = Registry.CurrentUser.OpenSubKey(Run)) return k?.GetValue("Pet Cursor") is string s && s.IndexOf(Program.Exe, StringComparison.OrdinalIgnoreCase) >= 0; }
        set { using (var k = Registry.CurrentUser.CreateSubKey(Run)) if (value) k.SetValue("Pet Cursor", "\"" + Program.Exe + "\" --background"); else k.DeleteValue("Pet Cursor", false); }
    }
}
