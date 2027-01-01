using System;
using System.Collections.Generic;
using System.Drawing;
using System.Linq;
using System.Reflection;

// Member names match the Mac app's styles.json, so styles can be shared between the two.
enum Animal { cat, fox, bunny, bear, dog, picture, person }
enum Pattern { solid, tabby, tuxedo, patches, points, spots }
/// `ring`, the Qiankun Ring, is only for people. It stays at the end, so that the lists of the pets can leave it out.
enum Accessory { none, collar, bow, santa, glasses, sunglasses, birthday, ring, silk }

/// Everything that makes one character look different from another. Colours are "RRGGBB".
sealed class Style
{
    public string id = Guid.NewGuid().ToString().ToUpperInvariant(), name = "Midnight";
    public Animal animal = Animal.cat;
    public Pattern pattern = Pattern.solid;
    public string fur = "050505", fur2 = "2A2A2A", eye = "E5B437", pupil = "050505";
    public float pupilSize = 0.68f, eyeSize = 1;
    public string outline = "FAFAF7";
    public float outlineWidth = 1;
    public string inner = "161616";
    public bool nose = false;
    public string accent = "E5B437";
    public Accessory accessory = Accessory.none;
    public string accessoryColor = "D8392F";
    public float chub = 1, head = 1, ears = 1, tail = 1, fluff = 1;
    public string word = "MEOW!", emoji = "\u26C4", imageFile = null;
    public bool flat = false;       // a pug's face, for dogs
    public bool bull = false;       // and with it, a bulldog's broad jaw
    public bool folds = false;      // or the folds and the dark mask of a real one. It is round, where the other two are flat like stickers
    public bool panda = false;      // dark legs, shoulders, ears and eye patches, for bears with dark points
    public string top = "DE2430", bottom = "5A3527", belt = "F5A81C";      // the clothes of a person. Skin and hair are fur and fur2
    public bool Pug => flat && animal == Animal.dog;
    public bool Folded => Pug && folds && !bull;
    public bool Panda => panda && animal == Animal.bear;
    public bool Human => animal == Animal.person;
    /// What is said about this character. People do some things in their own way, so some texts have a second one that ends in ".person".
    public string Text(string key) => Human && Lang.English.texts.ContainsKey(key + ".person") ? Lang.L(key + ".person") : Lang.L(key);
    /// Ready-made colours for people, from light to dark.
    public static readonly string[] Skins = { "FFE3D3", "FAD0B8", "F1BE98", "DDA071", "C28352", "A3673B", "7F4B2A", "5A3320", "3B2219" }, Hairs = { "17161B", "3A241B", "6B4226", "A5673A", "E0B566", "B23A24", "8C8C94", "DCD8D3", "3E86D0" };

    public static string[] PatternLabels => Enum.GetNames(typeof(Pattern)).Select(n => Lang.L("pattern." + n)).ToArray();
    /// What this kind of character can wear. A collar with a bell and a bow are for pets, and the Qiankun Ring is for people.
    public static Accessory[] Wears(Animal a) => ((Accessory[])Enum.GetValues(typeof(Accessory))).Where(x => a == Animal.person ? x != Accessory.collar && x != Accessory.bow : x != Accessory.ring && x != Accessory.silk).ToArray();
    public static string Word(Animal a) => new[] { "MEOW!", "YIP!", "SQUEAK!", "ROAR!", "WOOF!", "HEY!", "HELLO!" }[(int)a];

    public static readonly Style[] Builtins = {
        new Style { id = "midnight" },
        new Style { id = "marmalade", name = "Marmalade", pattern = Pattern.tabby, fur = "F08C2E", fur2 = "B9531A", eye = "FFFFFF", pupil = "1A1210", pupilSize = 0.84f, inner = "F6B07A" },
        new Style { id = "tuxedo", name = "Tuxedo", pattern = Pattern.tuxedo, fur = "17181C", fur2 = "FBFAF6", eye = "8CCB5E", pupil = "0B0B0B", pupilSize = 0.7f, outline = "D9DCE3", inner = "E9A7A7", nose = true, accessory = Accessory.bow },
        new Style { id = "calico", name = "Calico", pattern = Pattern.patches, fur = "FBF5EA", fur2 = "E58A3A", eye = "5B9E6B", pupil = "171310", pupilSize = 0.74f, outline = "C9BBA6", inner = "F2B6AC", nose = true },
        new Style { id = "siamese", name = "Siamese", pattern = Pattern.points, fur = "EFE2CC", fur2 = "4A382F", eye = "6FB6E8", pupil = "14202B", pupilSize = 0.62f, inner = "6B5145" },
        new Style { id = "smoke", name = "Smoke", pattern = Pattern.tabby, fur = "8E97A3", fur2 = "59626F", eye = "F2D24B", pupil = "15181C", pupilSize = 0.66f, inner = "C8A3A6", nose = true, accessory = Accessory.collar, chub = 1.1f },
        new Style { id = "fox", name = "Fox", animal = Animal.fox, pattern = Pattern.tuxedo, fur = "E2642B", fur2 = "FFF6EA", eye = "2A1712", pupil = "1A0E0A", pupilSize = 0.9f, eyeSize = 0.85f, inner = "3A2019", nose = true, ears = 1.05f, tail = 1.05f, fluff = 2.6f, word = "YIP!" },
        new Style { id = "bunny", name = "Bunny", animal = Animal.bunny, fur = "FFF9F3", fur2 = "F3DCD3", eye = "3A2B2B", pupil = "241919", pupilSize = 0.9f, outline = "D9C6BF", inner = "F6B8BE", nose = true, accent = "F08CA0", word = "SQUEAK!" },
        new Style { id = "bear", name = "Bear", animal = Animal.bear, fur = "8A5A3A", fur2 = "D9B48C", eye = "20130C", pupil = "160C07", pupilSize = 0.9f, eyeSize = 0.8f, inner = "D9B48C", nose = true, chub = 1.18f, word = "ROAR!" },
        new Style { id = "panda", name = "Panda", animal = Animal.bear, pattern = Pattern.points, fur = "FBF8F1", fur2 = "26262C", eye = "FFFFFF", pupil = "17130F", pupilSize = 0.82f, eyeSize = 0.72f, outline = "CFC9BC", inner = "3B3B44", nose = true, chub = 1.34f, head = 1.12f, ears = 0.95f, word = "ROAR!", panda = true },
        new Style { id = "puppy", name = "Pointer", animal = Animal.dog, pattern = Pattern.patches, fur = "FFF4E2", fur2 = "A86A3D", eye = "2A1B12", pupil = "1B110B", pupilSize = 0.9f, outline = "CDB79C", inner = "A86A3D", nose = true, accessory = Accessory.collar, accessoryColor = "3E8EDE", word = "WOOF!" },
        new Style { id = "pug", name = "Puppy", animal = Animal.dog, fur = "F1D1A0", fur2 = "60422D", eye = "FFFFFF", pupil = "1D1410", pupilSize = 0.65f, eyeSize = 1.1f, inner = "60422D", nose = true, chub = 1.32f, head = 1.12f, word = "WOOF!", flat = true },      // it was called Pug before there was one with folds, and the one above was the Puppy. They keep their ids for the people who chose them
        new Style { id = "foldedpug", name = "Pug", animal = Animal.dog, fur = "F1D1A0", fur2 = "60422D", eye = "784A29", pupil = "1D1410", pupilSize = 0.65f, eyeSize = 1.1f, inner = "60422D", nose = true, chub = 1.32f, head = 1.12f, word = "WOOF!", flat = true, folds = true },
        new Style { id = "bulldog", name = "Luiz", animal = Animal.dog, pattern = Pattern.patches, fur = "F0E7E1", fur2 = "A84C22", eye = "FFFFFF", pupil = "4A2817", pupilSize = 0.7f, eyeSize = 0.95f, inner = "A84C22", nose = true, chub = 1.4f, head = 1.16f, ears = 0.68f, tail = 0.6f, word = "WOOF!", flat = true, bull = true },
        new Style { id = "santa", name = "Santa Paws", accessory = Accessory.santa },
        new Style { id = "frog", name = "Emoji", animal = Animal.picture, word = "BRRR!" },      // a snowman. It was a frog once, and keeps the id for the people who chose it
        new Style { id = "nezha", name = "NeZha", animal = Animal.person, fur = "FAD0B8", fur2 = "17161B", eye = "8A2F16", inner = "F0846B", nose = true, accent = "F0405A", accessoryColor = "D8382E", word = "HELLO!" },
    };
    /// What people read. A style is saved with its English words, and words somebody typed are never translated.
    public string Title { get { var b = Builtins.FirstOrDefault(x => x.id == id); return b != null && b.name == name ? Lang.L("style." + id) : name; } }
    public string Says => Words.TryGetValue(word ?? "", out var k) ? Lang.L("word." + k) : word;
    /// How it says hello in any of the languages. Without a word of its own it borrows the one of its kind.
    public string Greets(Language l) { string w = string.IsNullOrWhiteSpace(word) ? Word(animal) : word; return !Words.TryGetValue(w, out var k) ? w : l.texts.TryGetValue("word." + k, out var s) ? s : Lang.English.texts["word." + k]; }
    static readonly Dictionary<string, string> Words = new Dictionary<string, string> { ["MEOW!"] = "meow", ["YIP!"] = "yip", ["SQUEAK!"] = "squeak", ["ROAR!"] = "roar", ["WOOF!"] = "woof", ["HEY!"] = "hey", ["HELLO!"] = "hello", ["RIBBIT!"] = "ribbit", ["ZAP!"] = "zap", ["FWOOSH!"] = "fwoosh", ["BRRR!"] = "brrr", ["BOOM!"] = "boom", ["POOF!"] = "poof", ["TA-DA!"] = "tada" };
    public bool IsBuiltin => Builtins.Any(b => b.id == id);
    public Style Copy() => (Style)MemberwiseClone();

    static readonly FieldInfo[] Fields = typeof(Style).GetFields(BindingFlags.Public | BindingFlags.Instance);
    /// Every setting in one string: used to compare styles and to name cached pictures.
    public string Key => string.Join("|", Fields.Select(f => Convert.ToString(f.GetValue(this), System.Globalization.CultureInfo.InvariantCulture)));

    public Dictionary<string, object> ToJson()
    {
        var d = new Dictionary<string, object>();
        foreach (var f in Fields)
        {
            var v = f.GetValue(this);
            if (v == null) continue;
            d[f.Name] = v is Pattern p ? (int)p : v is Enum ? v.ToString() : v;
        }
        return d;
    }
    public static Style FromJson(IDictionary<string, object> d)
    {
        var s = new Style();
        foreach (var f in Fields)
        {
            if (!d.TryGetValue(f.Name, out var v) || v == null) continue;
            if (f.FieldType.IsEnum) { var e = Enum.Parse(f.FieldType, Convert.ToString(v)); if (Enum.IsDefined(f.FieldType, e)) f.SetValue(s, e); }
            else if (f.FieldType == typeof(float)) { var x = Convert.ToSingle(v); if (!float.IsNaN(x) && !float.IsInfinity(x)) f.SetValue(s, x); }
            else f.SetValue(s, Convert.ChangeType(v, f.FieldType));
        }
        if (!Wears(s.animal).Contains(s.accessory)) s.accessory = Accessory.none;
        return s;
    }

    static readonly Random R = new Random();
    static double In(double a, double b) => a + (b - a) * R.NextDouble();
    static T Pick<T>(params T[] l) => l[R.Next(l.Length)];
    public static Style Surprise(Animal a)
    {
        var s = new Style { name = Pick(Lang.L("surprise.names").Split(',', '，', '、').Select(x => x.Trim()).Where(x => x != "").DefaultIfEmpty("Biscuit").ToArray()), animal = a };
        if (a == Animal.picture) s.emoji = Pick("\U0001F438", "\U0001F43C", "\U0001F437", "\U0001F435", "\U0001F427", "\U0001F989", "\U0001F984", "\U0001F422");
        s.word = Word(s.animal); s.pattern = (Pattern)R.Next(6);
        double h = In(0, 1); bool dark = R.Next(2) == 0;
        s.fur = Hsb(h, In(0.15, 0.7), dark ? In(0.1, 0.35) : In(0.75, 1));
        s.fur2 = Hsb(h + In(-0.08, 0.08), In(0.2, 0.7), dark ? In(0.6, 1) : In(0.3, 0.6));
        s.eye = Hsb(h + 0.5, 0.65, 0.95); s.pupil = "101010"; s.pupilSize = (float)In(0.6, 0.85);
        s.inner = Hsb(0.98, 0.3, 0.92); s.nose = R.Next(2) == 0; s.accent = s.eye;
        s.accessory = Pick(Wears(a)); s.accessoryColor = Hsb(h + 0.35, 0.75, 0.85);
        s.chub = (float)In(0.88, 1.22); s.head = (float)In(0.9, 1.15); s.ears = (float)In(0.8, 1.25); s.tail = (float)In(0.7, 1.2);
        s.fluff = s.animal == Animal.fox ? 2.4f : (float)In(0.9, 1.9);
        if (a == Animal.person)
        {
            s.fur = Pick(Skins); s.fur2 = Pick(Hairs); s.pattern = Pattern.solid; s.eye = Pick("8A2F16", "5B3A1E", "2F6B4B", "2F62A8", "4A4A55"); s.pupilSize = (float)In(0.62, 0.78); s.head = (float)In(0.94, 1.08); s.inner = Hsb(0.02, 0.55, 0.92);
            s.top = Hsb(h, In(0.6, 0.85), In(0.65, 0.95)); s.bottom = Hsb(h + In(0.3, 0.7), In(0.3, 0.6), In(0.25, 0.5)); s.belt = Hsb(h + In(0.08, 0.2), In(0.65, 0.9), 0.96); s.accent = s.top;
        }
        return s;
    }
    static string Hsb(double h, double s, double b)
    {
        h = (h - Math.Floor(h)) * 6;
        double F(double n) { double k = (n + h) % 6; return b - b * s * Math.Max(0, Math.Min(Math.Min(k, 4 - k), 1)); }
        return Hex((int)Math.Round(F(5) * 255), (int)Math.Round(F(3) * 255), (int)Math.Round(F(1) * 255));
    }
    public static string Hex(int r, int g, int b) => $"{r:X2}{g:X2}{b:X2}";
    public static Color Rgb(string hex, double alpha = 1)
    {
        int.TryParse(hex, System.Globalization.NumberStyles.HexNumber, null, out var v);
        return Color.FromArgb((int)(Math.Max(0, Math.Min(1, alpha)) * 255), v >> 16 & 255, v >> 8 & 255, v & 255);
    }
    public static V4 Vec(string hex) { var c = Rgb(hex); return new V4(c.R / 255f, c.G / 255f, c.B / 255f, 1); }
}
