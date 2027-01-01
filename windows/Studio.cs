using System;
using System.Collections.Generic;
using System.Linq;
using System.Runtime.InteropServices;
using System.Windows;
using System.Windows.Automation;
using System.Windows.Controls;
using System.Windows.Controls.Primitives;
using System.Windows.Input;
using System.Windows.Markup;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using System.Windows.Shapes;
using System.Windows.Threading;
using Button = System.Windows.Controls.Button;
using CheckBox = System.Windows.Controls.CheckBox;
using ComboBox = System.Windows.Controls.ComboBox;
using HorizontalAlignment = System.Windows.HorizontalAlignment;
using Image = System.Windows.Controls.Image;
using Orientation = System.Windows.Controls.Orientation;
using TextBox = System.Windows.Controls.TextBox;
using Skin = global::Style;

/// The window where you pick, change and make characters.
sealed class Studio : Window
{
    Brush Gold => Toy.B(Toy.Accent(model)); Brush Page => Toy.B(Toy.Page(model)); Brush Card => Toy.B(Toy.Card(model)); Brush Soft => Toy.B(Toy.Soft(model)); Brush Dark => Toy.B("111111"); Brush Ink => Toy.B(Toy.Ink(model));
    static Brush B(string hex) { var c = Skin.Rgb(hex); var b = new SolidColorBrush(Color.FromRgb(c.R, c.G, c.B)); b.Freeze(); return b; }
    static readonly ResourceDictionary Look = (ResourceDictionary)XamlReader.Parse(@"
<ResourceDictionary xmlns='http://schemas.microsoft.com/winfx/2006/xaml/presentation' xmlns:x='http://schemas.microsoft.com/winfx/2006/xaml'>
  <Style x:Key='focus'><Setter Property='Control.Template'><Setter.Value><ControlTemplate><Border Margin='-2' CornerRadius='15' BorderThickness='2' BorderBrush='#1D1D1F'/></ControlTemplate></Setter.Value></Setter></Style>
  <Style x:Key='pill' TargetType='Button'>
    <Setter Property='Background' Value='#F5F5F3'/><Setter Property='Foreground' Value='#111111'/><Setter Property='FontSize' Value='12.5'/><Setter Property='FocusVisualStyle' Value='{StaticResource focus}'/>
    <Setter Property='Template'><Setter.Value><ControlTemplate TargetType='Button'>
      <Border x:Name='b' Background='{TemplateBinding Background}' CornerRadius='14' Height='28' Padding='13,0'><ContentPresenter VerticalAlignment='Center' HorizontalAlignment='Center'/></Border>
      <ControlTemplate.Triggers><Trigger Property='IsMouseOver' Value='True'><Setter TargetName='b' Property='Opacity' Value='.82'/></Trigger><Trigger Property='IsPressed' Value='True'><Setter TargetName='b' Property='Opacity' Value='.6'/></Trigger><Trigger Property='IsEnabled' Value='False'><Setter TargetName='b' Property='Opacity' Value='.45'/></Trigger></ControlTemplate.Triggers>
    </ControlTemplate></Setter.Value></Setter>
  </Style>
  <Style x:Key='tile' TargetType='Button'>
    <Setter Property='Background' Value='#F5F5F3'/><Setter Property='FocusVisualStyle' Value='{StaticResource focus}'/>
    <Setter Property='Template'><Setter.Value><ControlTemplate TargetType='Button'><Border Background='{TemplateBinding Background}' CornerRadius='12' Padding='4,6'><ContentPresenter/></Border></ControlTemplate></Setter.Value></Setter>
  </Style>
  <Style x:Key='page' TargetType='RepeatButton'><Setter Property='Focusable' Value='False'/><Setter Property='Template'><Setter.Value><ControlTemplate TargetType='RepeatButton'><Border Background='Transparent'/></ControlTemplate></Setter.Value></Setter></Style>
  <Style x:Key='grip' TargetType='Thumb'><Setter Property='Template'><Setter.Value><ControlTemplate TargetType='Thumb'><Border Background='Transparent'><Border x:Name='g' Background='#000000' Opacity='.2' CornerRadius='3' Margin='2'/></Border><ControlTemplate.Triggers><Trigger Property='IsMouseOver' Value='True'><Setter TargetName='g' Property='Opacity' Value='.4'/></Trigger></ControlTemplate.Triggers></ControlTemplate></Setter.Value></Setter></Style>
  <Style TargetType='ScrollBar'>
    <Setter Property='Width' Value='10'/><Setter Property='MinWidth' Value='10'/>
    <Setter Property='Template'><Setter.Value><ControlTemplate TargetType='ScrollBar'><Track x:Name='PART_Track' IsDirectionReversed='True'>
      <Track.DecreaseRepeatButton><RepeatButton Command='ScrollBar.PageUpCommand' Style='{StaticResource page}'/></Track.DecreaseRepeatButton><Track.IncreaseRepeatButton><RepeatButton Command='ScrollBar.PageDownCommand' Style='{StaticResource page}'/></Track.IncreaseRepeatButton><Track.Thumb><Thumb Style='{StaticResource grip}'/></Track.Thumb></Track></ControlTemplate></Setter.Value></Setter>
    <Style.Triggers><Trigger Property='Orientation' Value='Horizontal'>
      <Setter Property='Width' Value='Auto'/><Setter Property='Height' Value='10'/><Setter Property='MinHeight' Value='10'/>
      <Setter Property='Template'><Setter.Value><ControlTemplate TargetType='ScrollBar'><Track x:Name='PART_Track'>
        <Track.DecreaseRepeatButton><RepeatButton Command='ScrollBar.PageLeftCommand' Style='{StaticResource page}'/></Track.DecreaseRepeatButton><Track.IncreaseRepeatButton><RepeatButton Command='ScrollBar.PageRightCommand' Style='{StaticResource page}'/></Track.IncreaseRepeatButton><Track.Thumb><Thumb Style='{StaticResource grip}'/></Track.Thumb></Track></ControlTemplate></Setter.Value></Setter>
    </Trigger></Style.Triggers>
  </Style>
</ResourceDictionary>");

    readonly Model model; readonly Animator anim = new Animator(); Act act = Act.idle; bool bones, filling; int tab;
    readonly Image stage = new Image { Stretch = Stretch.Fill }, badge = new Image { Width = 36, Height = 36, VerticalAlignment = VerticalAlignment.Center };
    readonly StackPanel side = new StackPanel { Margin = new Thickness(14) }, gallery = new StackPanel { Orientation = Orientation.Horizontal, Margin = new Thickness(20, 0, 20, 14) };
    readonly ScrollViewer shelf = new ScrollViewer { HorizontalScrollBarVisibility = ScrollBarVisibility.Auto, VerticalScrollBarVisibility = ScrollBarVisibility.Disabled }, panel = new ScrollViewer { VerticalScrollBarVisibility = ScrollBarVisibility.Auto };
    readonly PlaySwitch power; readonly Button bone, delete; readonly Button[] tabs = new Button[Tabs.Length]; readonly Border card; readonly Popup talk = new Popup { StaysOpen = false, AllowsTransparency = true, PopupAnimation = PopupAnimation.Fade, Placement = PlacementMode.Bottom }; DateTime hushed; readonly Popup more = new Popup { StaysOpen = false, AllowsTransparency = true, PopupAnimation = PopupAnimation.Fade, Placement = PlacementMode.Bottom }; readonly Button other; readonly TextBlock chosen; readonly Border rest; DateTime folded; readonly List<Button> looks = new List<Button>(), kinds = new List<Button>();
    static readonly string[,] Names = { { "edit.coat", "coat" }, { "edit.face", "pupilSize" }, { "edit.shape", "ears" }, { "edit.extras", "extras" }, { "edit.sticker", "edge" }, { "tab.cursor", "size" } }; static readonly int[] Tabs = { 0, 1, 2, 3, 4, 5 };
    readonly Dictionary<Act, Button> moves = new Dictionary<Act, Button>(); readonly Ellipse floor; bool? human;
    WriteableBitmap frame; Surface canvas; TimeSpan last; string shown = "", listed = "", form = "", hello = ""; Button globe; readonly DispatcherTimer sign = new DispatcherTimer { Interval = TimeSpan.FromSeconds(0.3) }; readonly TextBlock turn; readonly List<Button> pills = new List<Button>(); readonly List<Action> words = new List<Action>();

    public Studio(Model m, int firstTab = 0)
    {
        model = m; tab = firstTab; Resources = Look; Title = "Pet Cursor"; Width = 1010; Height = 780; MinWidth = 910; MinHeight = 700; Background = Page; FontSize = 13; UseLayoutRounding = true;
        WindowStartupLocation = WindowStartupLocation.CenterScreen; MaxHeight = SystemParameters.WorkArea.Height; MaxWidth = Math.Max(1010, SystemParameters.WorkArea.Width);

        power = new PlaySwitch(model, "", true) { VerticalAlignment = VerticalAlignment.Center }; power.Words.FontSize = 13; AutomationProperties.SetName(power, "Pet cursor");
        power.Click += (o, e) => model.Toggle(power.IsChecked == true);
        var head = new DockPanel { Margin = new Thickness(20, 14, 20, 6) }; DockPanel.SetDock(power, Dock.Right); head.Children.Add(power);
        globe = Bare(null, Globe); globe.VerticalAlignment = VerticalAlignment.Center; globe.Margin = new Thickness(0, 0, 18, 0); DockPanel.SetDock(globe, Dock.Right); head.Children.Add(globe); talk.PlacementTarget = globe; talk.Closed += (o, e) => { talk.Child = null; hushed = DateTime.UtcNow; };
        var pair = new StackPanel { Orientation = Orientation.Horizontal, Margin = new Thickness(2) };
        foreach (var k in new[] { "yarn", "parts" })
        {
            var b = Bare(new Border { Width = 36, Height = 28, CornerRadius = new CornerRadius(14), Child = k == "yarn" ? new Pic(22, 22, (g, z) => Toy.Ball(g, 11, 11, 10, "C23A54", 0)) : new Pic(24, 24, (g, z) => Toy.Face(g, 12, 13.9, 0.55, model.Current)) }, () => { model.Dress(k); form = ""; Refresh(); });
            b.Tag = k; looks.Add(b); pair.Children.Add(b); words.Add(() => b.ToolTip = L("look.title") + ": " + L("look." + k));
        }
        Border Pocket(Panel p, double left, double right) => new Border { CornerRadius = new CornerRadius(16), Background = Toy.B("000000", 0.08), Child = p, VerticalAlignment = VerticalAlignment.Center, HorizontalAlignment = HorizontalAlignment.Left, Margin = new Thickness(left, 0, right, 0) };
        var both = Pocket(pair, 0, 14); DockPanel.SetDock(both, Dock.Right); head.Children.Add(both); head.Children.Add(badge);
        head.Children.Add(new TextBlock { Text = "Pet Cursor", FontSize = 17, FontWeight = FontWeights.Bold, Margin = new Thickness(10, 0, 0, 0), VerticalAlignment = VerticalAlignment.Center });
        // The kinds of pet. They decide which styles and toys there are to choose from.
        var herd = new StackPanel { Orientation = Orientation.Horizontal, Margin = new Thickness(2) };
        TextBlock Word() => new TextBlock { FontSize = 12.5, FontWeight = FontWeights.SemiBold, VerticalAlignment = VerticalAlignment.Center };
        Button Kind(Animal a, double round, double side)
        {
            var t = Word(); var b = Bare(new Border { Height = 28, CornerRadius = new CornerRadius(round), Padding = new Thickness(side, 0, side, 0), Child = t }, () => { more.IsOpen = false; model.Visit(a); });
            b.Tag = a; kinds.Add(b); words.Add(() => { t.Text = L("animal." + a); AutomationProperties.SetName(b, L("edit.character") + ": " + t.Text); }); return b;
        }
        foreach (var a in new[] { Animal.cat, Animal.dog, Animal.bear }) herd.Children.Add(Kind(a, 14, 11));
        // The rest of them are in a list that drops down.
        var list = new StackPanel { MinWidth = 116 }; foreach (var a in Rest) { var b = Kind(a, 9, 11); b.HorizontalContentAlignment = HorizontalAlignment.Stretch; b.MouseEnter += (o, e) => Mark(b, true); b.MouseLeave += (o, e) => Mark(b, false); list.Children.Add(b); }
        rest = new Border { CornerRadius = new CornerRadius(13), BorderBrush = Toy.B("000000", 0.14), BorderThickness = new Thickness(1), Padding = new Thickness(5), Margin = new Thickness(0, 6, 0, 0), Child = list };
        System.Windows.Documents.TextElement.SetForeground(rest, Toy.B("111111")); KeyboardNavigation.SetTabNavigation(rest, KeyboardNavigationMode.Cycle); KeyboardNavigation.SetDirectionalNavigation(rest, KeyboardNavigationMode.Cycle);
        rest.PreviewKeyDown += (o, e) => { if (e.Key == Key.Escape) { more.IsOpen = false; other.Focus(); e.Handled = true; } };
        chosen = Word(); var arrow = new Path { Data = Geometry.Parse("M0,0 L4,4 8,0"), Stroke = Toy.B("111111"), StrokeThickness = 1.6, StrokeStartLineCap = PenLineCap.Round, StrokeEndLineCap = PenLineCap.Round, StrokeLineJoin = PenLineJoin.Round, VerticalAlignment = VerticalAlignment.Center, Margin = new Thickness(6, 2, 0, 0) };
        var both2 = new StackPanel { Orientation = Orientation.Horizontal }; both2.Children.Add(chosen); both2.Children.Add(arrow);
        other = Bare(new Border { Height = 28, CornerRadius = new CornerRadius(14), Padding = new Thickness(11, 0, 10, 0), Child = both2 }, () => { if ((DateTime.UtcNow - folded).TotalSeconds >= 0.25) more.IsOpen = true; });
        herd.Children.Add(other); words.Add(Choose);
        more.PlacementTarget = other; more.Child = rest; more.Closed += (o, e) => folded = DateTime.UtcNow; more.Opened += (o, e) => (kinds.FirstOrDefault(b => Rest.Contains(model.Current.animal) && (Animal)b.Tag == model.Current.animal) ?? (Button)list.Children[0]).Focus();
        head.Children.Add(Pocket(herd, 16, 14));

        // The big preview
        var view = new Canvas { Width = 436, Height = 326, ClipToBounds = true, Background = Brushes.Transparent, Cursor = System.Windows.Input.Cursors.SizeWE, HorizontalAlignment = HorizontalAlignment.Center };
        floor = new Ellipse { Fill = new SolidColorBrush(Color.FromArgb(14, 0, 0, 0)) }; view.Children.Add(floor);
        stage.Width = 436; stage.Height = 400; Canvas.SetTop(stage, -57); view.Children.Add(stage);
        double grab = 0; view.MouseLeftButtonDown += (o, e) => { grab = e.GetPosition(view).X; view.CaptureMouse(); }; view.MouseLeftButtonUp += (o, e) => view.ReleaseMouseCapture();
        view.MouseMove += (o, e) => { if (!view.IsMouseCaptured) return; double x = e.GetPosition(view).X; anim.heading = M.wrapAngle(anim.heading + (float)(x - grab) * 0.014f); grab = x; };
        bone = Pill("stage.bones", () => { bones = !bones; Colours(); });
        var corner = new StackPanel { Orientation = Orientation.Horizontal, HorizontalAlignment = HorizontalAlignment.Right, VerticalAlignment = VerticalAlignment.Bottom };
        turn = new TextBlock { FontSize = 11.5, VerticalAlignment = VerticalAlignment.Center, Margin = new Thickness(0, 0, 8, 0) }; words.Add(() => turn.Text = L("stage.turn")); corner.Children.Add(turn); corner.Children.Add(bone);
        var top = new Grid { Height = 326 }; view.VerticalAlignment = VerticalAlignment.Bottom; top.Children.Add(view); top.Children.Add(corner);
        var wrap = new Rows { Margin = new Thickness(0, 12, 0, 0) };
        foreach (Act a in Enum.GetValues(typeof(Act))) { var b = Pill("", () => { Play(a); if (a != Act.treat) model.Sound(a); }); b.Margin = new Thickness(3); moves[a] = b; pills.Add(b); wrap.Children.Add(b); }
        var left = new StackPanel(); left.Children.Add(top); left.Children.Add(wrap);

        // Style and cursor settings
        var row = new UniformGrid { Rows = 1, Margin = new Thickness(-3, 0, -3, 8) };
        for (int i = 0; i < tabs.Length; i++)
        {
            int n = i; tabs[i] = Bare(new Border { Height = 44, CornerRadius = new CornerRadius(14), Child = new Pic(34, 34, (g, z) => Toy.Bit(g, n == 2 && model.Current.Human ? "body" : Names[n, 1], 34, 0.62, model.Current)) }, () => Tab(n)); tabs[i].Margin = new Thickness(3, 0, 3, 0); row.Children.Add(tabs[i]);
        }
        panel.Content = side; card = new Border { CornerRadius = new CornerRadius(16), Child = panel, Padding = new Thickness(0, 4, 2, 4) };
        var right = new DockPanel { Width = 340, Margin = new Thickness(18, 0, 0, 0) }; DockPanel.SetDock(row, Dock.Top); right.Children.Add(row); right.Children.Add(card);
        var mid = new DockPanel { Margin = new Thickness(20, 0, 20, 0) }; DockPanel.SetDock(right, Dock.Right); mid.Children.Add(right); mid.Children.Add(left);

        // The shelf of styles
        delete = Pill("gallery.delete", AskDelete);
        var bar = new DockPanel { Margin = new Thickness(20, 12, 20, 8), LastChildFill = false };
        var styles = new TextBlock { FontWeight = FontWeights.Bold, VerticalAlignment = VerticalAlignment.Center }; words.Add(() => styles.Text = L("gallery.title")); bar.Children.Add(styles);
        foreach (var b in new[] { delete, Pill("gallery.copy", model.Duplicate), Pill("gallery.surprise", () => model.Add(Skin.Surprise(model.Current.animal))) }) { b.Margin = new Thickness(8, 0, 0, 0); DockPanel.SetDock(b, Dock.Right); bar.Children.Add(b); }
        shelf.Content = gallery; shelf.PreviewMouseWheel += (o, e) => { shelf.ScrollToHorizontalOffset(shelf.HorizontalOffset - e.Delta); e.Handled = true; };
        var foot = new StackPanel(); foot.Children.Add(bar); foot.Children.Add(shelf);

        var all = new DockPanel(); DockPanel.SetDock(head, Dock.Top); DockPanel.SetDock(foot, Dock.Bottom); all.Children.Add(head); all.Children.Add(foot); all.Children.Add(mid); Content = all;
        sign.Tick += (o, e) => { sign.Stop(); Icon = Source(Still.AppIcon(model.Current, 128)); };       // the taskbar icon follows once things settle
        Speak(); Play(Act.idle); Tab(tab); Refresh();
        model.Changed += Refresh; model.Toggled += Refresh; model.Spoke += Speak; CompositionTarget.Rendering += Tick;
        Closed += (o, e) => { model.Changed -= Refresh; model.Toggled -= Refresh; model.Spoke -= Speak; CompositionTarget.Rendering -= Tick; sign.Stop(); talk.IsOpen = false; canvas?.Dispose(); model.Save(); };
    }

    static string L(string key, params string[] fill) => Lang.L(key, fill);
    Button Pill(string key, Action a, bool stays = true) { var b = new Button { Style = (System.Windows.Style)Look["pill"] }; if (key != "") { b.Content = L(key); if (stays) { words.Add(() => b.Content = L(key)); pills.Add(b); } } b.Click += (o, e) => a(); return b; }

    // ---- languages
    void Speak()
    {
        FontFamily = Lang.Family; var tip = new System.Windows.Style(typeof(ToolTip)); tip.Setters.Add(new Setter(FontFamilyProperty, FontFamily)); Resources[typeof(ToolTip)] = tip;      // tooltips would take the font of Windows
        System.Windows.Documents.TextElement.SetFontFamily(rest, FontFamily);      // and so would the list that drops down
        try { Language = XmlLanguage.GetLanguage(Lang.Now.code == "" ? "en" : Lang.Now.code); } catch (ArgumentException) { }
        foreach (var w in words) w();
        hello = ""; AutomationProperties.SetName(globe, L("language.title") + ": " + Lang.Now.name); listed = form = ""; Refresh();
    }
    static Button Bare(object content, Action a) { var b = new Button { Style = Toy.Get("bare"), Content = content }; b.Click += (o, e) => a(); return b; }
    static Grid Say(string word, double size, double h, string fill, string ink)
    {
        var g = new Grid { Height = h }; g.Children.Add(new Pic(0, 0, (d, z) => Toy.Bubble(d, z, Toy.B(fill))));
        g.Children.Add(new Viewbox { StretchDirection = StretchDirection.DownOnly, Margin = new Thickness(10, 0, 10, 7), Child = new TextBlock { Text = word, FontSize = size, FontWeight = FontWeights.Black, Foreground = Toy.B(ink) } }); return g;
    }
    /// The pet says hello in the language it speaks. People who can't read the current one still find it by its name.
    static StackPanel Hello(string word, string name)
    {
        var p = new StackPanel { Orientation = Orientation.Horizontal }; var b = Say(word, 11.5, 30, "FFFFFF", "111111"); b.Margin = new Thickness(0, 3, 7, 0); p.Children.Add(b);
        p.Children.Add(new TextBlock { Text = name, FontSize = 13, FontWeight = FontWeights.SemiBold, VerticalAlignment = VerticalAlignment.Center }); return p;
    }
    /// Every language shows how your pet says hello in it.
    public Border Languages()
    {
        var all = new StackPanel(); all.Children.Add(new TextBlock { Text = L("language.title"), FontSize = 15, FontWeight = FontWeights.Bold, Margin = new Thickness(0, 0, 0, 10) }); var grid = new UniformGrid { Columns = 2, Margin = new Thickness(-6, 0, -6, 0) };
        void Card(string id, global::Language l, string name)
        {
            bool on = id == "" ? Lang.All.All(x => x.id != model.set.language) : id == model.set.language; string word = model.Current.Greets(l);
            var p = new StackPanel(); p.Children.Add(Say(word, 17, 46, on ? Toy.Accent(model) : "FFFFFF", on ? Toy.Ink(model) : "111111"));
            var line = new DockPanel { Margin = new Thickness(0, 3, 0, 0) }; line.Children.Add(new Pic(22, 22, (g, z) => Toy.Face(g, 11, 12.8, 0.5, model.Current)) { Margin = new Thickness(0, 0, 5, 0) });
            line.Children.Add(new TextBlock { Text = name, FontSize = 12.5, FontWeight = on ? FontWeights.Bold : FontWeights.Medium, TextWrapping = TextWrapping.Wrap, VerticalAlignment = VerticalAlignment.Center }); p.Children.Add(line);
            var b = Bare(p, () => { talk.IsOpen = false; model.Speak(id); }); b.Tag = "language"; b.Margin = new Thickness(6, 0, 6, 12); AutomationProperties.SetName(b, name); if (on) AutomationProperties.SetItemStatus(b, L("state.on")); grid.Children.Add(b);
        }
        Card("", Lang.Match(System.Globalization.CultureInfo.CurrentUICulture.Name) ?? Lang.English, L("language.auto")); foreach (var l in Lang.All) Card(l.id, l, l.ToString());
        all.Children.Add(new ScrollViewer { Content = grid, MaxHeight = 330, VerticalScrollBarVisibility = ScrollBarVisibility.Auto });
        void Act(string key, Action a) { var b = Bare(new Border { Height = 30, CornerRadius = new CornerRadius(9), Background = Toy.B("000000", 0.06), Padding = new Thickness(11, 0, 11, 0), Child = new TextBlock { Text = L(key), FontSize = 12.5, FontWeight = FontWeights.SemiBold, VerticalAlignment = VerticalAlignment.Center } }, () => { talk.IsOpen = false; Dispatcher.BeginInvoke(a); }); b.Margin = new Thickness(0, 0, 0, 6); all.Children.Add(b); }
        Act("language.add", AddLanguage); Act("language.create", CreateLanguage); if (Lang.Now.file != null) Act("language.remove", () => Try(() => { Lang.Remove(Lang.Now); model.Speak(""); }));
        var box = new Border { Width = 316, Background = Toy.B(Toy.Card(model)), CornerRadius = new CornerRadius(16), BorderBrush = Toy.B("000000", 0.14), BorderThickness = new Thickness(1), Padding = new Thickness(16, 14, 16, 10), Margin = new Thickness(0, 6, 0, 0), Child = all };
        System.Windows.Documents.TextElement.SetFontFamily(box, FontFamily); System.Windows.Documents.TextElement.SetForeground(box, Toy.B("111111")); KeyboardNavigation.SetTabNavigation(box, KeyboardNavigationMode.Cycle);
        box.PreviewKeyDown += (o, e) => { if (e.Key == Key.Escape) { talk.IsOpen = false; globe.Focus(); e.Handled = true; } }; box.Loaded += (o, e) => box.MoveFocus(new TraversalRequest(FocusNavigationDirection.First)); return box;
    }
    void Globe() { if ((DateTime.UtcNow - hushed).TotalSeconds < 0.25) return; talk.Child = Languages(); talk.IsOpen = true; }
    void Tell(string s) => System.Windows.MessageBox.Show(this, s, "Pet Cursor");
    void Try(Action a) { try { a(); } catch (Exception e) when (e is System.IO.IOException || e is UnauthorizedAccessException) { Tell(e.Message); } }
    void AddLanguage()
    {
        var d = new Microsoft.Win32.OpenFileDialog { Title = L("language.pick"), Filter = "JSON|*.json" }; if (d.ShowDialog(this) != true) return;
        Try(() =>
        {
            try { var l = Lang.Add(d.FileName); model.Speak(l.id); Tell(L("language.added", "name", l.name, "done", l.texts.Keys.Count(k => Lang.English.texts.ContainsKey(k) && global::Language.Base(k) == k).ToString(), "total", Lang.English.texts.Keys.Count(k => global::Language.Base(k) == k).ToString())); }
            catch (global::Language.Problem e) { Tell(L("language.bad", "reason", L(e.Message))); }
        });
    }
    void CreateLanguage()
    {
        var d = new Microsoft.Win32.SaveFileDialog { FileName = "my-language.json", Filter = "JSON|*.json" }; if (d.ShowDialog(this) != true) return;
        Try(() => { System.IO.File.WriteAllText(d.FileName, Lang.Template()); System.Diagnostics.Process.Start("explorer.exe", "/select,\"" + d.FileName + "\""); Tell(L("language.created")); });
    }
    public void Play(Act a) { act = a; if (a == Act.play) { anim.suits = Toys.Of(model.Current); anim.toys = model.Game; } anim.play(a, true); Colours(); if (tab == 5 && updates.Count > 0) Fill(); }
    /// The chosen design colours the whole window.
    void Colours()
    {
        Background = Page; turn.Foreground = Soft;
        foreach (var p in pills) { bool on = anim.only == Fun.none && p == moves[act] || bones && p == bone; p.Background = on ? Gold : Card; p.Foreground = on ? Ink : Dark; }
    }
    void Tab(int i) { tab = i; form = ""; Fill(); panel.ScrollToTop(); }

    readonly System.Diagnostics.Stopwatch busy = new System.Diagnostics.Stopwatch(); TimeSpan cost;
    /// Whether it is too early for the next picture, `since` the last one was finished. Drawing never takes more than two thirds of the time, or a slow graphics card would leave none for the buttons. With only half of it, a flying pig missed every second picture.
    public static bool Early(double since, double cost) => since < cost / 2;
    void Tick(object o, EventArgs e)
    {
        var now = ((RenderingEventArgs)e).RenderingTime; if (now == last || busy.IsRunning && Early(busy.Elapsed.TotalMilliseconds, cost.TotalMilliseconds) || WindowState == WindowState.Minimized) return;
        float dt = last == TimeSpan.Zero ? 1 / 60f : M.clamp((float)(now - last).TotalSeconds, 0.001f, 0.1f); last = now; var clock = System.Diagnostics.Stopwatch.StartNew();
        anim.gait = act == Act.run ? 2.7f : 1.5f; float ate = anim.t; anim.step(dt); if (act == Act.treat && Toys.Crunch(ate, anim.t)) model.Sound(act);
        if (act.Duration() != null && anim.finished) { act = Act.idle; Colours(); anim.play(act); }
        double z = 436 / 240.0 * VisualTreeHelper.GetDpi(this).DpiScaleX; int w = (int)(240 * z), h = (int)(220 * z);
        if (canvas == null || canvas.w != w) { canvas?.Dispose(); canvas = new Surface(w, h); frame = new WriteableBitmap(w, h, 96, 96, PixelFormats.Pbgra32, null); stage.Source = frame; }
        Still.Live(canvas, anim, model.Current, (float)z, 0, model.Current.Human ? Raise : 0, bones);
        Native.GdiFlush(); frame.WritePixels(new Int32Rect(0, 0, w, h), canvas.bits, w * h * 4, w * 4); cost = clock.Elapsed; busy.Restart();
    }

    /// People are taller than pets, and what they say or throw goes higher still. So they stand this much lower in the preview.
    const float Raise = 27;
    void Stand()
    {
        if (anim.only != Fun.none && !Moves.Idle(model.Current).Contains(anim.only)) Play(Act.idle);      // somebody else, who does not do that
        bool h = model.Current.Human; if (human == h) return; human = anim.person = h;
        anim.heading = h ? -2 : -2.3f; if (act != Act.idle) Play(act);
        floor.Width = h ? 180 : 300; floor.Height = h ? 75 : 126; Canvas.SetLeft(floor, h ? 128 : 68); Canvas.SetTop(floor, h ? 249 : 174);
    }

    static readonly Dictionary<string, BitmapSource> thumbs = new Dictionary<string, BitmapSource>();
    public static BitmapSource Source(System.Drawing.Bitmap b)
    {
        using (b)
        {
            var d = b.LockBits(new System.Drawing.Rectangle(0, 0, b.Width, b.Height), System.Drawing.Imaging.ImageLockMode.ReadOnly, System.Drawing.Imaging.PixelFormat.Format32bppPArgb);
            try { var s = BitmapSource.Create(b.Width, b.Height, 96, 96, PixelFormats.Pbgra32, null, d.Scan0, d.Stride * d.Height, d.Stride); s.Freeze(); return s; } finally { b.UnlockBits(d); }
        }
    }
    /// People are shown from head to toe.
    public static System.Drawing.Bitmap ThumbPicture(Style s, int px) => s.Human ? Still.Image(s, heading: -1.85f, scale: px / 142f + 0.0001f, crop: new System.Drawing.RectangleF(49, 35, 142, 142)) : Still.Image(s, heading: -2.2f, scale: px / (s.animal == Animal.picture ? 136f : 142f) + 0.0001f, crop: s.animal == Animal.picture ? new System.Drawing.RectangleF(52, 40, 136, 136) : new System.Drawing.RectangleF(52, 38, 142, 142));
    /// `face`: up close, to see what a person wears.
    static BitmapSource Thumb(Style s, bool face = false)
    {
        string k = s.Key + face; if (thumbs.TryGetValue(k, out var hit)) return hit;
        if (thumbs.Count > 150) thumbs.Clear();
        return thumbs[k] = Source(face ? Still.Face(s, 144, 92) : ThumbPicture(s, 144));
    }

    /// The kinds of pet that are not used as often.
    static readonly Animal[] Rest = { Animal.fox, Animal.bunny, Animal.person, Animal.picture };
    void Mark(Button b, bool under) => ((Border)b.Content).Background = (Animal)b.Tag == model.Current.animal ? Brushes.White : under ? Toy.B("000000", 0.06) : Brushes.Transparent;
    /// The button of the list shows which of its pets you have, or else that there are others.
    void Choose()
    {
        var a = model.Current.animal; bool on = Rest.Contains(a); chosen.Text = L(on ? "animal." + a : "group.other"); ((Border)other.Content).Background = on ? Brushes.White : Brushes.Transparent;
        AutomationProperties.SetName(other, L("edit.character") + ": " + chosen.Text); AutomationProperties.SetItemStatus(other, on ? L("state.on") : "");
    }

    void Refresh()
    {
        var s = model.Current; Stand(); foreach (var m in moves) m.Value.Content = s.Text("move." + m.Key); power.IsChecked = model.set.enabled; power.Words.Text = L(model.set.enabled ? "state.on" : "state.off"); power.Redraw();
        foreach (var b in looks) { bool on = (string)b.Tag == "yarn" == Toy.Yarn(model); var f = (Border)b.Content; f.Background = on ? Brushes.White : Brushes.Transparent; f.Child.InvalidateVisual(); AutomationProperties.SetName(b, L("look.title") + ": " + L("look." + b.Tag)); AutomationProperties.SetItemStatus(b, on ? L("state.on") : ""); }
        foreach (var b in kinds) { Mark(b, false); AutomationProperties.SetItemStatus(b, (Animal)b.Tag == s.animal ? L("state.on") : ""); }
        string hi = s.Greets(Lang.Now); if (hello != hi) { hello = hi; globe.Content = Hello(hi, Lang.Now.name); }
        Choose(); rest.Background = Toy.B(Toy.Card(model));
        if (act == Act.play && anim.suits != Toys.Of(s)) Play(act);        // another pet, another toy
        delete.Visibility = s.IsBuiltin ? Visibility.Collapsed : Visibility.Visible; bone.IsEnabled = s.animal != Animal.picture;
        Colours(); string face = s.Key + model.set.look; if (shown != face) { shown = face; badge.Source = Source(Still.Badge(s, 72)); sign.Stop(); sign.Start(); }
        var list = model.Shelf(s.animal).ToList(); string now = model.set.look + s.id + string.Join("\n", list.Select(x => x.Key));
        if (listed != now)
        {
            listed = now; gallery.Children.Clear(); Button on = null;
            foreach (var x in list)
            {
                var c = new StackPanel { Width = 78 }; c.Children.Add(new Image { Source = Thumb(x), Width = 72, Height = 72 });
                c.Children.Add(new TextBlock { Text = x.Title, FontSize = 11.5, TextAlignment = TextAlignment.Center, TextTrimming = TextTrimming.CharacterEllipsis, FontWeight = x.id == s.id ? FontWeights.Bold : FontWeights.Normal, Foreground = x.id == s.id ? Ink : Dark });
                var b = new Button { Content = c, Style = (System.Windows.Style)Look["tile"], Margin = new Thickness(0, 0, 8, 0), Background = x.id == s.id ? Gold : Card }; AutomationProperties.SetName(b, x.Title);
                string id = x.id; b.Click += (o, e) => model.Select(id); gallery.Children.Add(b); if (x.id == s.id) on = b;
            }
            on?.Dispatcher.BeginInvoke(DispatcherPriority.Loaded, new Action(() => { if (on.IsDescendantOf(shelf)) on.BringIntoView(); }));
        }
        Fill();
    }
    void AskDelete()
    {
        var s = model.Current;
        if (System.Windows.MessageBox.Show(this, L("delete.ask", "name", s.Title) + " " + L("delete.warning"), L("delete.title"), MessageBoxButton.OKCancel, MessageBoxImage.Warning, MessageBoxResult.Cancel) == MessageBoxResult.OK) model.Remove(s);
    }

    // ---- the form on the right. It is only rebuilt when different rows are needed, so typing keeps its place.
    readonly List<Action<Style>> updates = new List<Action<Style>>();
    void Fill()
    {
        var s = model.Current;
        bool pic = s.animal == Animal.picture; int open = pic && tab > 0 && tab < 4 ? 0 : tab; card.Background = Toy.B(Toy.Card(model));
        for (int i = 0; i < tabs.Length; i++) { var b = (Border)tabs[i].Content; b.Background = Toy.B(i == open ? Toy.Accent(model) : Toy.Card(model)); b.Child.InvalidateVisual(); tabs[i].Visibility = pic && i > 0 && i < 4 ? Visibility.Collapsed : Visibility.Visible; string name = s.Text(Names[i, 0]); tabs[i].ToolTip = name; AutomationProperties.SetName(tabs[i], name); AutomationProperties.SetItemStatus(tabs[i], i == open ? L("state.on") : ""); }
        string need = open == 5 ? $"cursor {model.set.look} {s.animal} {s.Panda} {s.Pug} {(s.Human ? s.Key : "")}" : $"{open} {model.set.look} {s.animal} {s.pattern == Pattern.solid} {s.accessory == Accessory.none}";
        if (need != form)
        {
            string was = Keyboard.FocusedElement is FrameworkElement k && side.IsAncestorOf(k) ? AutomationProperties.GetName(k) : ""; form = need; side.Children.Clear(); updates.Clear();
            side.Children.Add(new TextBlock { Text = s.Text(Names[open, 0]), FontSize = 15, FontWeight = FontWeights.Bold, Margin = new Thickness(0, 0, 0, 10) });
            if (open == 5) CursorForm(); else StyleForm(s, open);
            if (was != "") Dispatcher.BeginInvoke(DispatcherPriority.Loaded, new Action(() => Inside(side).FirstOrDefault(x => x.Focusable && AutomationProperties.GetName(x) == was)?.Focus()));
        }
        filling = true; foreach (var u in updates) u(s); filling = false;
    }
    void Head(string t) => side.Children.Add(new TextBlock { Text = t, FontWeight = FontWeights.Bold, Margin = new Thickness(0, 10, 0, 6) });
    TextBlock Note(string t) { var n = new TextBlock { Text = t, FontSize = 12, Foreground = Soft, TextWrapping = TextWrapping.Wrap, Margin = new Thickness(0, -4, 0, 10), LineHeight = 18 }; side.Children.Add(n); return n; }
    static IEnumerable<FrameworkElement> Inside(DependencyObject o) { foreach (var c in LogicalTreeHelper.GetChildren(o).OfType<FrameworkElement>()) { yield return c; foreach (var d in Inside(c)) yield return d; } }
    void Row(string t, FrameworkElement e) { var l = Toy.Name(t); l.Margin = new Thickness(0, 0, 0, 4); AutomationProperties.SetName(e, t); side.Children.Add(l); e.Margin = new Thickness(0, 0, 0, 11); side.Children.Add(e); }
    void Words(string t, Func<Style, string> get, Action<Style, string> put, int max = 40)
    {
        var b = new TextBox { MaxLength = max, Height = 32, VerticalContentAlignment = VerticalAlignment.Center, Padding = new Thickness(7, 0, 7, 0), BorderBrush = Toy.B("000000", 0.2) }; b.Resources.Add(typeof(Border), new System.Windows.Style(typeof(Border)) { Setters = { new Setter(Border.CornerRadiusProperty, new CornerRadius(10)) } });
        b.TextChanged += (o, e) => { if (!filling && Whole(b.Text)) model.Edit(s => put(s, b.Text)); }; updates.Add(s => { if (b.Text != get(s)) { b.Text = get(s); b.CaretIndex = b.Text.Length; } }); Row(t, b);
    }
    /// Choices as pictures of the character itself.
    void Pick(string t, string[] names, Func<Style, int> get, Action<Style, int> put)
    {
        var grid = new UniformGrid { Columns = 4 }; var tiles = new List<Tuple<Button, Border, TextBlock, Image>>();
        for (int i = 0; i < names.Length; i++)
        {
            int n = i; var im = new Image { Width = 50, Height = 50 }; var l = new TextBlock { Text = names[i], FontSize = 10.5, TextAlignment = TextAlignment.Center, TextWrapping = TextWrapping.Wrap }; var p = new StackPanel(); p.Children.Add(im); p.Children.Add(l);
            var f = new Border { CornerRadius = new CornerRadius(10), Padding = new Thickness(3, 4, 3, 5), Child = p }; var b = Bare(f, () => model.Edit(s => put(s, n))); b.Tag = "tile"; b.Margin = new Thickness(0, 0, 6, 6); AutomationProperties.SetName(b, t + ": " + names[i]); grid.Children.Add(b); tiles.Add(Tuple.Create(b, f, l, im));
        }
        updates.Add(s =>
        {
            for (int i = 0; i < tiles.Count; i++)
            {
                bool on = get(s) == i; var x = tiles[i]; x.Item2.Background = Toy.B(on ? Toy.Accent(model) : Toy.Tile(model)); x.Item3.Foreground = Toy.B(on ? Toy.Ink(model) : "111111"); x.Item3.FontWeight = on ? FontWeights.Bold : FontWeights.Normal; AutomationProperties.SetItemStatus(x.Item1, on ? L("state.on") : "");
                var c = s.Copy(); put(c, i); c.id = c.name = ""; x.Item4.Source = Thumb(c, c.Human);
            }
        });
        Row(t, grid); grid.Margin = new Thickness(0, 0, -6, 6);
    }
    PlaySlider Slide(string t, string bit, double lo, double hi, Func<Style, double> get, Action<Style, double> put) => Slide(t, bit, lo, hi, get, v => model.Edit(s => put(s, v)));
    PlaySlider Slide(string t, string bit, double lo, double hi, Func<Style, double> get, Action<double> put)
    {
        var b = new PlaySlider(model, bit, lo, hi); b.ValueChanged += (o, e) => { if (!filling) put(b.Value); };
        updates.Add(s => { if (Math.Abs(b.Value - get(s)) > 1e-4) b.Value = get(s); b.InvalidateVisual(); }); Row(t, b); return b;
    }
    /// Ready-made colours, and a dialog for any other one.
    static readonly string[] Paints = { "050505", "FFFFFF", "8A5A3C", "F08A2C", "F3CB57", "D8382E", "F2A0B5", "8E4FD0", "3E86D0" };
    void Tint(string t, Func<Style, string> get, Action<Style, string> put, string[] paints = null)
    {
        var line = new StackPanel { Orientation = Orientation.Horizontal }; var dots = new List<Tuple<Button, Pic, string>>();
        var ring = new Pic(27, 27, (g, z) => { for (int i = 0; i < 24; i++) { double a = i * Math.PI / 12, b = a + 0.3; g.DrawGeometry(Hue(i * 15), null, Toy.Shape(new Point(13.5, 13.5), true, c => { c.LineTo(new Point(13.5 + 13.5 * Math.Sin(a), 13.5 - 13.5 * Math.Cos(a)), true, true); c.LineTo(new Point(13.5 + 13.5 * Math.Sin(b), 13.5 - 13.5 * Math.Cos(b)), true, true); })); } g.DrawEllipse(Toy.B(get(model.Current)), new Pen(Brushes.White, 1.5), new Point(13.5, 13.5), 8.5, 8.5); });
        var any = Bare(ring, () => { using (var d = new System.Windows.Forms.ColorDialog { FullOpen = true, Color = Skin.Rgb(get(model.Current)) }) if (d.ShowDialog(new Owner(this)) == System.Windows.Forms.DialogResult.OK) { string h = Skin.Hex(d.Color.R, d.Color.G, d.Color.B); model.Edit(s => put(s, h)); } });
        any.ToolTip = L("edit.anyColour"); AutomationProperties.SetName(any, t + ": " + L("edit.anyColour")); line.Children.Add(any);
        foreach (var h in paints ?? Paints)
        {
            var p = new Pic(27, 27, (g, z) => { var m = new Point(13.5, 13.5); if (Toy.Yarn(model)) Toy.Ball(g, 13.5, 13.5, 11, h, 0); else g.DrawEllipse(Toy.B(h), new Pen(Toy.B("000000", 0.18), 1), m, 11, 11); if (string.Equals(get(model.Current), h, StringComparison.OrdinalIgnoreCase)) g.DrawEllipse(null, new Pen(Toy.B("111111"), 2), m, 12.5, 12.5); });
            var b = Bare(p, () => model.Edit(s => put(s, h))); b.Tag = "tile"; b.Margin = new Thickness(2.5, 0, 0, 0); AutomationProperties.SetName(b, t + " #" + h); line.Children.Add(b); dots.Add(Tuple.Create(b, p, h));
        }
        updates.Add(s => { ring.InvalidateVisual(); foreach (var d in dots) { d.Item2.InvalidateVisual(); AutomationProperties.SetItemStatus(d.Item1, string.Equals(get(s), d.Item3, StringComparison.OrdinalIgnoreCase) ? L("state.on") : ""); } }); Row(t, line);
    }
    static Brush Hue(int h) { double x = 1 - Math.Abs(h / 60.0 % 2 - 1); byte A(double v) => (byte)(255 * v); var c = h < 60 ? Color.FromRgb(255, A(x), 0) : h < 120 ? Color.FromRgb(A(x), 255, 0) : h < 180 ? Color.FromRgb(0, 255, A(x)) : h < 240 ? Color.FromRgb(0, A(x), 255) : h < 300 ? Color.FromRgb(A(x), 0, 255) : Color.FromRgb(255, 0, A(x)); return new SolidColorBrush(c); }
    sealed class Owner : System.Windows.Forms.IWin32Window { readonly Window w; public Owner(Window w) { this.w = w; } public IntPtr Handle => new System.Windows.Interop.WindowInteropHelper(w).Handle; }
    PlaySwitch Check(string t, Func<bool> get, Action<bool> put)
    {
        var b = new PlaySwitch(model, t) { Margin = new Thickness(0, 0, 0, 7) }; b.Click += (o, e) => put(b.IsChecked == true);
        updates.Add(s => { b.IsChecked = get(); b.Redraw(); }); side.Children.Add(b); return b;
    }

    void StyleForm(Style s, int open)
    {
        if (open == 0)
        {
            Words(L("edit.name"), x => x.Title, (x, v) => { if (v != x.Title) x.name = v; });
            var note = Note(L("edit.copyNote")); updates.Add(x => note.Visibility = x.IsBuiltin ? Visibility.Visible : Visibility.Collapsed);
            if (s.animal == Animal.picture)
            {
                Words(L("edit.emoji"), x => x.emoji, (x, v) => { x.emoji = Newest(x.emoji ?? "", v); x.imageFile = null; });
                Note(L("edit.emojiNote"));
                var b = Pill("edit.ownPicture", ChoosePicture, false); b.HorizontalAlignment = HorizontalAlignment.Left; b.Background = Toy.B("000000", 0.08); side.Children.Add(b); return;
            }
            if (s.Human)
            {
                Tint(s.Text("edit.mainColour"), x => x.fur, (x, v) => x.fur = v, Skin.Skins); Tint(s.Text("edit.secondColour"), x => x.fur2, (x, v) => x.fur2 = v, Skin.Hairs);
                Tint(L("edit.top"), x => x.top, (x, v) => x.top = v); Tint(L("edit.bottom"), x => x.bottom, (x, v) => x.bottom = v); Tint(L("edit.belt"), x => x.belt, (x, v) => x.belt = v); return;
            }
            Pick(L("edit.pattern"), Skin.PatternLabels, x => (int)x.pattern, (x, i) => x.pattern = (Pattern)i);
            Tint(L("edit.mainColour"), x => x.fur, (x, v) => x.fur = v);
            if (s.pattern != Pattern.solid || s.animal == Animal.bear || s.Pug) Tint(L("edit.secondColour"), x => x.fur2, (x, v) => x.fur2 = v);
            Tint(L("edit.insideEars"), x => x.inner, (x, v) => x.inner = v);
        }
        else if (open == 1)
        {
            Slide(L("edit.eyeSize"), "eyeSize", 0.6, s.Human ? 1.3 : 1.4, x => x.eyeSize, (x, v) => x.eyeSize = (float)v); Slide(L("edit.pupilSize"), "pupilSize", 0.3, 0.95, x => x.pupilSize, (x, v) => x.pupilSize = (float)v);
            Tint(L("edit.eyes"), x => x.eye, (x, v) => x.eye = v); if (!s.Human) Tint(L("edit.pupils"), x => x.pupil, (x, v) => x.pupil = v);
            if (s.animal == Animal.cat || s.animal == Animal.bunny || s.animal == Animal.bear) Check(L("edit.nose"), () => model.Current.nose, v => model.Edit(x => x.nose = v));
        }
        else if (open == 2)
        {
            Slide(L("edit.body"), "body", 0.8, 1.35, x => x.chub, (x, v) => x.chub = (float)v); Slide(L("edit.head"), "head", 0.8, 1.25, x => x.head, (x, v) => x.head = (float)v);
            Slide(L("edit.ears"), "ears", 0.5, 1.5, x => x.ears, (x, v) => x.ears = (float)v); if (s.Human) return; Slide(L("edit.tail"), "tail", 0.4, 1.3, x => x.tail, (x, v) => x.tail = (float)v);
            if (s.animal != Animal.bunny && s.animal != Animal.bear) Slide(L("edit.fluff"), "fluff", 0.8, 3, x => x.fluff, (x, v) => x.fluff = (float)v);
        }
        else if (open == 3)
        {
            var wears = Skin.Wears(s.animal); Pick(L("edit.wearing"), wears.Select(x => L("wear." + x)).ToArray(), x => Array.IndexOf(wears, x.accessory), (x, i) => x.accessory = wears[i]);
            if (s.accessory != Accessory.none && s.accessory != Accessory.ring && s.accessory != Accessory.silk) Tint(L("edit.itsColour"), x => x.accessoryColor, (x, v) => x.accessoryColor = v);
        }
        else
        {
            Slide(L("edit.edgeWidth"), "edge", 0, 2, x => x.outlineWidth, (x, v) => x.outlineWidth = (float)v); Tint(L("edit.edgeColour"), x => x.outline, (x, v) => x.outline = v);
            Words(L("edit.says"), x => x.Says, (x, v) => { if (v != x.Says) x.word = v; }, 10); Tint(L("edit.hearts"), x => x.accent, (x, v) => x.accent = v);
        }
    }
    /// An emoji can come in as two halves. Between them the text isn't one yet.
    public static bool Whole(string s) { for (int i = 0; i < s.Length; i++) if (char.IsSurrogate(s[i])) { if (i + 1 == s.Length || !char.IsSurrogatePair(s, i)) return false; i++; } return true; }
    /// The emoji that was just typed, before or after the one that was there.
    public static string Newest(string was, string v) => Last(v.Length > was.Length && v.EndsWith(was, StringComparison.Ordinal) ? v.Substring(0, v.Length - was.Length) : v);
    /// The last emoji of a text. One emoji can be many characters: families, flags, skin tones.
    static string Last(string v)
    {
        var e = System.Globalization.StringInfo.GetTextElementEnumerator(v); string l = ""; int At(string s) => s.Length == 2 && char.IsSurrogatePair(s, 0) ? char.ConvertToUtf32(s, 0) : 0; bool Flag(string s) => At(s) >= 0x1F1E6 && At(s) <= 0x1F1FF;
        while (e.MoveNext()) { var t = e.GetTextElement(); l = l != "" && (l[l.Length - 1] == '\u200D' || t[0] == '\u200D' || t[0] == '\uFE0F' || At(t) >= 0x1F3FB && At(t) <= 0x1F3FF || Flag(l) && Flag(t)) ? l + t : t; }
        return l;
    }
    void ChoosePicture()
    {
        var d = new Microsoft.Win32.OpenFileDialog { Title = L("picture.pick"), Filter = L("picture.files").Replace("|", "") + "|*.png;*.jpg;*.jpeg;*.gif;*.bmp;*.tif;*.tiff" };
        if (d.ShowDialog(this) != true) return;
        try { using (System.Drawing.Image.FromFile(d.FileName)) { } model.UsePicture(d.FileName); }
        catch (Exception e) when (e is OutOfMemoryException || e is System.IO.IOException || e is UnauthorizedAccessException) { System.Windows.MessageBox.Show(this, L("picture.bad"), "Pet Cursor"); }
    }

    void CursorForm()
    {
        var c = model.set; PlaySlider vol = null; var kinds = new List<PlaySwitch>(); PlaySwitch dot = null; FrameworkElement kind = null; void Dots() { dot.IsEnabled = c.hidePointer; kind.IsEnabled = c.hidePointer && c.showDot; kind.Opacity = kind.IsEnabled ? 1 : 0.45; }
        PlaySlider Level(string t, string bit, double lo, double hi, Func<double> get, Action<double> put) => Slide(t, bit, lo, hi, s => get(), v => { put(v); model.SaveSoon(); });
        void Line() => side.Children.Add(new Border { Height = 1, Background = Toy.B("000000", 0.1), Margin = new Thickness(0, 4, 0, 12) });
        Level(L("cursor.size"), "size", 36, 150, () => c.size, v => c.size = v); Level(L("cursor.opacity"), "opacity", 0.3, 1, () => c.opacity, v => c.opacity = v); Line(); ToyTiles(); IdleTiles(); Line();
        Check(L("cursor.hideArrow"), () => c.hidePointer, v => { c.hidePointer = v; Dots(); model.SaveSoon(); });
        dot = Check(L("cursor.dot"), () => c.showDot, v => { c.showDot = v; Dots(); model.SaveSoon(); }); kind = DotTiles(); updates.Add(s => Dots());
        Check(L("cursor.typing"), () => c.hideTyping, v => { c.hideTyping = v; model.SaveSoon(); }); Check(L("cursor.naps"), () => c.naps, v => { c.naps = v; model.SaveSoon(); }); Line();
        Check(L("cursor.sounds"), () => c.sounds, v => { c.sounds = v; vol.IsEnabled = v; foreach (var k in kinds) k.IsEnabled = v; model.SaveSoon(); model.Sample(); });
        vol = Level(L("cursor.volume"), "volume", 0.05, 1, () => c.soundVolume, v => { c.soundVolume = v; model.Sample(); }); vol.IsEnabled = c.sounds;
        foreach (Noise n in Enum.GetValues(typeof(Noise)))      // one switch for every kind of sound. Switching one on lets you hear it
        {
            var k = Check(model.Current.Text("sound." + n), () => model.Hears(n), v => { model.Hear(n, v); if (v) model.Sample(n); }); k.Margin = new Thickness(18, 0, 0, 5); k.IsEnabled = c.sounds; kinds.Add(k);
        }
        Line();
        Check(L("cursor.login"), () => model.AtLogin, v => { try { model.AtLogin = v; } catch (Exception e) when (e is UnauthorizedAccessException || e is System.Security.SecurityException) { System.Windows.MessageBox.Show(this, L("cursor.loginRefused", "reason", e.Message), "Pet Cursor"); } Fill(); }); Line();
        Head(L("cursor.reactsTitle"));
        Note(string.Join("\n", new[] { "click", "drag", "scroll", "volume", "gentle", "hard", "opening", "alone" }.Select(k => model.Current.Text("reacts." + k))));
        Note(L("cursor.shortcut", "keys", "Ctrl + Alt + Shift + C"));
    }

    /// One choice with a picture above its name.
    /// Without a picture it is only a word.
    void Tile(Panel grid, string title, string name, System.Drawing.Bitmap pic, Func<bool> chosen, Action a)
    {
        var l = new TextBlock { Text = name, FontSize = 10.5, TextAlignment = TextAlignment.Center, TextWrapping = TextWrapping.Wrap }; var p = new StackPanel(); if (pic != null) p.Children.Add(new Image { Source = Source(pic), Width = 46, Height = 46 }); else { l.FontSize = 11.5; p.VerticalAlignment = VerticalAlignment.Center; }
        p.Children.Add(l); var f = new Border { CornerRadius = new CornerRadius(10), Padding = pic != null ? new Thickness(3, 4, 3, 5) : new Thickness(4, 8, 4, 9), Child = p }; var b = Bare(f, () => { a(); Fill(); }); b.Tag = "tile"; b.Margin = new Thickness(0, 0, 6, 6); AutomationProperties.SetName(b, title + ": " + name); grid.Children.Add(b);
        updates.Add(s => { bool on = chosen(); f.Background = Toy.B(on ? Toy.Accent(model) : Toy.Tile(model)); l.Foreground = on ? Ink : Dark; l.FontWeight = on ? FontWeights.Bold : FontWeights.Normal; AutomationProperties.SetItemStatus(b, on ? L("state.on") : ""); });
    }
    /// What marks the place where you click: a dark dot, or the light of a laser. A person has the tip of a spear instead.
    UniformGrid DotTiles()
    {
        var grid = new UniformGrid { Columns = 2, Margin = new Thickness(0, 0, -6, 6) }; side.Children.Add(grid);
        foreach (bool laser in new[] { false, true })
        {
            var i = new System.Drawing.Bitmap(92, 92, System.Drawing.Imaging.PixelFormat.Format32bppPArgb); using (var g = System.Drawing.Graphics.FromImage(i)) { g.SmoothingMode = System.Drawing.Drawing2D.SmoothingMode.AntiAlias; g.FillEllipse(System.Drawing.Brushes.White, 8, 8, 76, 76); if (laser && model.Current.Human) SystemPointer.Draw(g, "spear", 27, 3, 45); else SystemPointer.Draw(g, laser ? "laser" : "dot", 46, 3.4f, 36); }      // on white, because a chosen tile is red too
            Tile(grid, L("cursor.dot"), laser ? model.Current.Text("dot.laser") : L("dot.dark"), i, () => model.set.laser == laser, () => { model.set.laser = laser; model.SaveSoon(); });
        }
        return grid;
    }
    void ToyTiles()
    {
        var grid = new UniformGrid { Columns = 3 }; var s = model.Current; string title = s.Text("toy.title");
        foreach (var k in new[] { Plaything.none, Plaything.any }.Concat(Toys.Of(s))) Tile(grid, title, L("toy." + k), Toys.Picture(k, 92, s), () => model.Game == k, () => { model.Game = k; if (k != Plaything.none) Play(Act.play); });     // show it at once
        Row(title, grid); grid.Margin = new Thickness(0, 0, -6, 6); Note(L("toy.note"));
    }
    /// What it does by itself while nothing happens. A click shows one of them in the preview. The numbers of a person are those of the picture in the docs.
    void IdleTiles()
    {
        var all = Moves.Idle(model.Current); if (all.Length == 0) return; var grid = new UniformGrid { Columns = 3 }; string title = L("fun.title");
        for (int i = 0; i < all.Length; i++) { var f = all[i]; Tile(grid, title, i + 1 + ". " + L("fun." + f), null, () => anim.only == f, () => { act = Act.idle; anim.show(f); Colours(); }); }
        Row(title, grid); grid.Margin = new Thickness(0, 0, -6, 6);
    }

    /// For the tests: a picture of the window's contents.
    public void Snap(string path)
    {
        var root = (FrameworkElement)Content; var r = new RenderTargetBitmap((int)root.ActualWidth, (int)root.ActualHeight, 96, 96, PixelFormats.Pbgra32); var v = new DrawingVisual();
        using (var g = v.RenderOpen()) { g.DrawRectangle(Page, null, new Rect(0, 0, root.ActualWidth, root.ActualHeight)); g.DrawRectangle(new VisualBrush(root) { ViewboxUnits = BrushMappingMode.Absolute, Viewbox = new Rect(0, 0, root.ActualWidth, root.ActualHeight) }, null, new Rect(0, 0, root.ActualWidth, root.ActualHeight)); }
        r.Render(v); var e = new PngBitmapEncoder(); e.Frames.Add(BitmapFrame.Create(r)); using (var f = System.IO.File.Create(path)) e.Save(f);
    }
    public static void Snap(FrameworkElement e, string path)
    {
        e.Measure(new Size(double.PositiveInfinity, double.PositiveInfinity)); e.Arrange(new Rect(e.DesiredSize)); e.UpdateLayout(); var r = new RenderTargetBitmap((int)e.ActualWidth + 2, (int)e.ActualHeight + 8, 96, 96, PixelFormats.Pbgra32); r.Render(e);
        var p = new PngBitmapEncoder(); p.Frames.Add(BitmapFrame.Create(r)); using (var f = System.IO.File.Create(path)) p.Save(f);
    }
    public static int Count(FrameworkElement e, string tag) => Inside(e).Count(x => x is Button && (x.Tag as string) == tag);
    public void OpenTab(int i) => Tab(i);
    public void ScrollTo(double y) => panel.ScrollToVerticalOffset(y);
    public void Dress(string look) { foreach (var b in looks) if ((string)b.Tag == look) b.RaiseEvent(new RoutedEventArgs(ButtonBase.ClickEvent)); }
    public void OpenLanguages(bool open) { if (open) globe.RaiseEvent(new RoutedEventArgs(ButtonBase.ClickEvent)); else talk.IsOpen = false; }
    public bool LanguagesOpen => talk.IsOpen;
    public void OpenMore() => other.RaiseEvent(new RoutedEventArgs(ButtonBase.ClickEvent));
    public void CloseMore() => more.IsOpen = false;
    public bool MoreOpen => more.IsOpen;
    public string Chosen => chosen.Text;
    /// What the bubble at the top says.
    public string Greeting => hello;
    /// Opens the tooltip of every button that has one, and gives back their fonts.
    public string[] TipFonts(Action<ToolTip> shown) => Inside((FrameworkElement)Content).OfType<Button>().Where(b => b.IsVisible && b.ToolTip is string).ToArray().Select(b =>
    {
        var t = new ToolTip { Content = b.ToolTip, PlacementTarget = b, IsOpen = true }; shown(t); string font = t.FontFamily.Source; t.IsOpen = false; return font;
    }).ToArray();
    /// The kinds of pet in the row, and those in the list that drops down.
    public string Kinds => string.Join(" ", kinds.Where(b => !Rest.Contains((Animal)b.Tag)).Select(b => b.Tag)) + " | " + string.Join(" ", ((StackPanel)rest.Child).Children.OfType<Button>().Select(b => b.Tag));
    public FrameworkElement More => rest;
    public bool Offers(string toy) => Inside(side).OfType<TextBlock>().Any(x => x.Text == L(toy));
    public int Shown => gallery.Children.Count;
    /// For the tests: presses every tile, colour and switch, and moves every slider of a tab. Returns how many.
    public int ClickForm(int i)
    {
        Tab(i); int n = 0; var all = Inside(side).ToList();
        foreach (var x in all.OfType<PlaySlider>()) { double was = x.Value; x.Value = x.Maximum; x.Value = x.Minimum; x.Value = was; n++; }
        foreach (var x in all.OfType<Button>()) if ((x.Tag as string) == "tile") { x.RaiseEvent(new RoutedEventArgs(ButtonBase.ClickEvent)); n++; }
        return n;
    }
    Button[] IdleButtons() { if (tab != 5) Tab(5); UpdateLayout(); return Inside(side).OfType<Button>().Where(b => AutomationProperties.GetName(b).StartsWith(L("fun.title") + ": ")).ToArray(); }
    /// For the tests: shows the idle actions in the last tab, presses them all, and counts those that are shown, chosen and without a picture.
    public int PressIdle()
    {
        int n = 0; var all = IdleButtons(); var own = Moves.Idle(model.Current); if (all.Length != own.Length) return -all.Length;
        for (int i = 0; i < all.Length; i++) { all[i].RaiseEvent(new RoutedEventArgs(ButtonBase.ClickEvent)); if (anim.only == own[i] && all.Count(b => AutomationProperties.GetItemStatus(b) != "") == 1 && !Inside(all[i]).OfType<Image>().Any()) n++; }
        if (all.Length > 0) { panel.UpdateLayout(); panel.ScrollToVerticalOffset(panel.VerticalOffset + all[0].TranslatePoint(new Point(0, -60), panel).Y); } return n;
    }
    /// Whether every word on them is as wide as its tile, or less.
    public bool IdleFits => IdleButtons().All(b => { var l = Inside(b).OfType<TextBlock>().First(); var w = new TextBlock { Text = l.Text, FontSize = l.FontSize, FontFamily = l.FontFamily, FontWeight = FontWeights.Bold, TextWrapping = TextWrapping.Wrap }; w.Measure(new Size(l.ActualWidth, 999)); return l.ActualWidth > 0 && w.DesiredSize.Height < 54 && l.Text.Split(' ').All(x => { var o = new TextBlock { Text = x, FontSize = l.FontSize, FontFamily = l.FontFamily, FontWeight = FontWeights.Bold }; o.Measure(new Size(999, 999)); return Lang.Now.id == "km" || Lang.Now.id == "zh-Hans" || o.DesiredSize.Width <= ((FrameworkElement)l.Parent).ActualWidth + 1; }); });
    public IEnumerable<string> ClickEverything()     // for the tests: presses every move, tab, kind of pet and style
    {
        void Press(Button b) => b.RaiseEvent(new RoutedEventArgs(ButtonBase.ClickEvent));
        foreach (var m in moves) { Press(m.Value); yield return "move " + m.Key; }
        for (int i = 0; i < tabs.Length; i++) { Press(tabs[i]); yield return i == 5 ? "cursor tab" : "tab " + i; } foreach (var b in looks) { Press(b); yield return "look " + b.Tag; } Press(looks[0]); Press(tabs[0]); Press(bone); yield return "bones on"; Press(bone); yield return "bones off";
        Press(moves[Act.play]); foreach (var k in kinds) { Press(k); yield return "kind " + k.Tag; for (int i = 0; i < gallery.Children.Count; i++) { Press((Button)gallery.Children[i]); yield return "style " + model.Current.name; } }
    }
}

/// Rows that wrap, each one centred.
sealed class Rows : System.Windows.Controls.Panel
{
    Size Place(double width, bool put)
    {
        double y = 0; var row = new List<UIElement>(); double x = 0;
        void Flush() { double h = 0, at = (width - x) / 2; foreach (var c in row) { if (put) c.Arrange(new Rect(new Point(at, y), c.DesiredSize)); at += c.DesiredSize.Width; h = Math.Max(h, c.DesiredSize.Height); } y += h; row.Clear(); x = 0; }
        foreach (UIElement c in Children) { if (x + c.DesiredSize.Width > width && row.Count > 0) Flush(); row.Add(c); x += c.DesiredSize.Width; }
        Flush(); return new Size(width, y);
    }
    protected override Size MeasureOverride(Size s) { foreach (UIElement c in Children) c.Measure(new Size(double.PositiveInfinity, double.PositiveInfinity)); return Place(double.IsInfinity(s.Width) ? 480 : s.Width, false); }
    protected override Size ArrangeOverride(Size s) { Place(s.Width, true); return s; }
}
