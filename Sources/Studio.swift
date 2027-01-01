import SwiftUI
import UniformTypeIdentifiers

struct Pill: ButtonStyle {
    let look: Look
    var on = false, fill: Color? = nil
    func makeBody(configuration c: Configuration) -> some View {
        c.label.font(.app(size: 12, weight: on ? .semibold : .medium)).lineLimit(1).fixedSize()
            .padding(.horizontal, 12).frame(height: 28)
            .background(Capsule().fill(on ? look.accent : (fill ?? look.card))).overlay(Capsule().fill(.black.opacity(c.isPressed ? 0.12 : 0)))
            .foregroundStyle(on ? look.ink : .black).contentShape(Capsule())
    }
}

/// Drives the big preview.
final class Stage: ObservableObject {
    let anim = Animator()
    @Published var act = Act.idle
    @Published var only = Fun.none          // one of its idle actions
    @Published var bones = false
    var cue: Act?, again = false          // again: the move repeats, and is quiet from now on
    var toys = Plaything.yarn
    static weak var shown: Stage?          // for filming the window
    init() { Stage.shown = self }
    var gait: Float { act == .run ? 2.7 : 1.5 }
    func show(_ f: Fun) { act = .idle; only = f; again = false; anim.show(f) }
    func play(_ a: Act) { act = a; only = .none; cue = a; again = false; if a == .play { anim.toys = toys };  anim.play(a, restart: true) }
}

struct StageView: NSViewRepresentable {
    let stage: Stage, model: Model
    final class Host: NSView {
        let cat = CatView(frame: .zero), sparks = SparkView(frame: .zero), powers = Powers(); var lit = false, link: CADisplayLink?, last: CFTimeInterval = 0, stage: Stage!, model: Model!
        override init(frame: NSRect) { super.init(frame: frame); addSubview(sparks); addSubview(cat) }
        required init?(coder: NSCoder) { fatalError() }
        override func layout() { super.layout(); cat.frame = bounds; sparks.frame = bounds }
        override func viewDidMoveToWindow() {
            link?.invalidate(); link = nil
            if window != nil { link = displayLink(target: self, selector: #selector(tick(_:))); link?.add(to: .main, forMode: .common) }
        }
        override func mouseDragged(with e: NSEvent) { stage.anim.heading = wrapAngle(stage.anim.heading + Float(e.deltaX) * 0.014) }
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
        override var mouseDownCanMoveWindow: Bool { false }
        @objc func tick(_ l: CADisplayLink) {
            let dt = last == 0 ? 1 / 60.0 : min(0.05, l.timestamp - last), human = model.current.isHuman; last = l.timestamp
            if stage.anim.person != human { stage.anim.person = human; stage.anim.heading = human ? -2 : -2.3 }      // somebody else, who looks best from another side
            if stage.only != .none, !Fun.of(model.current).contains(stage.only) { let s = stage!; DispatchQueue.main.async { s.play(.idle) } }      // and who does not do that
            stage.anim.gait = stage.gait
            if stage.anim.finished { stage.anim.play(stage.act, restart: true); stage.again = true }
            let ate = stage.anim.t
            stage.anim.step(Float(dt)); if stage.anim.act == .treat, !stage.again, Plaything.crunch(ate, stage.anim.t) { model.sound(.treat) }; cat.render(stage.anim, model.current, bones: stage.bones)
            // The preview runs on the spot, so its trail is carried backwards instead.
            let s = model.current, a = stage.anim, k = bounds.width / CGFloat(canvasW), h = CGFloat(a.heading), v: CGFloat = a.act == .run ? 420 : 0, feet = CGPoint(x: 120 * k, y: 58 * k)
            powers.step(dt, s.animal == .picture ? .none : s.power, style: s, feet: feet, k: k, act: a.act, cue: stage.cue, paw: CGPoint(x: feet.x + cos(h) * 33 * k, y: feet.y + sin(h) * 14 * k), drift: CGVector(dx: -cos(h) * v * k, dy: -sin(h) * v * 0.42 * k)); stage.cue = nil
            if !powers.empty || lit { lit = !powers.empty; sparks.show(powers.sparks(s, k: k), bounds) }
        }
    }
    func makeNSView(context: Context) -> Host { let h = Host(frame: .zero); h.stage = stage; h.model = model; return h }
    func updateNSView(_ v: Host, context: Context) {}
}

/// Left-aligned rows that wrap.
struct Flow: Layout {
    var gap: CGFloat = 6
    private func place(_ w: CGFloat, _ s: Subviews) -> (CGSize, [CGRect]) {
        var rows: [[(Int, CGSize)]] = [[]], x: CGFloat = 0
        for (i, v) in s.enumerated() { let z = v.sizeThatFits(.unspecified); if x + z.width > w, x > 0 { rows.append([]); x = 0 }; rows[rows.count - 1].append((i, z)); x += z.width + gap }
        var out = [CGRect](repeating: .zero, count: s.count), y: CGFloat = 0
        for r in rows {
            let total = r.reduce(0) { $0 + $1.1.width } + gap * CGFloat(max(0, r.count - 1)); var px = (w - total) / 2; let h = r.map(\.1.height).max() ?? 0
            for (i, z) in r { out[i] = CGRect(x: px, y: y, width: z.width, height: z.height); px += z.width + gap }
            y += h + gap
        }
        return (CGSize(width: w, height: max(0, y - gap)), out)
    }
    func sizeThatFits(proposal p: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize { place(p.width ?? 480, subviews).0 }
    func placeSubviews(in b: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (i, r) in place(b.width, subviews).1.enumerated() { subviews[i].place(at: CGPoint(x: b.minX + r.minX, y: b.minY + r.minY), proposal: .init(r.size)) }
    }
}

enum Thumbs {
    private static var cache: [String: NSImage] = [:]
    /// The look of a style, whatever it is called.
    static func key(_ s: Style) -> String { var k = s; k.id = ""; k.name = ""; return "\(k)" }
    /// `face`: up close, to see what a person wears.
    static func image(_ s: Style, _ side: CGFloat = 72, face: Bool = false) -> NSImage {
        let k = "\(side) \(face) \(key(s))"; if let i = cache[k] { return i }
        if cache.count > 220 { cache.removeAll() }
        let i = draw(s, side, face); cache[k] = i; return i
    }
    private static func draw(_ s: Style, _ side: CGFloat, _ face: Bool) -> NSImage {
        let pic = CGRect(x: 52, y: 40, width: 136, height: 136), pet = CGRect(x: 52, y: 38, width: 142, height: 142), whole = CGRect(x: 49, y: 35, width: 142, height: 142)       // people are shown from head to toe
        let crop = s.isHuman ? whole : s.animal == .picture ? pic : pet, i = face ? Still.face(s, px: 2 * side, side: 92) : Still.image(s, heading: s.isHuman ? -1.85 : -2.2, scale: 2 * side / crop.width, crop: crop)
        return i.map { NSImage(cgImage: $0, size: NSSize(width: side, height: side)) } ?? NSImage()
    }
}

struct Studio: View {
    @ObservedObject var model: Model
    @StateObject var stage = Stage()
    @State var tab = CommandLine.arguments.contains("--cursortab") ? 5 : 0
    @State private var confirmDelete: Style?
    @State private var speaking = false
    @State private var more = false

    var body: some View {
        let human = model.current.isHuman       // taller than a pet, and what they throw goes higher still. So people stand lower in the preview
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Image(nsImage: Still.badge(model.current, px: 72, look: model.look).map { NSImage(cgImage: $0, size: NSSize(width: 36, height: 36)) } ?? NSImage()).accessibilityHidden(true)
                Text("Pet Cursor").font(.app(size: 17, weight: .bold)).lineLimit(1).fixedSize()
                kinds
                Spacer(minLength: 0)
                looks; languages
                Toggle(isOn: $model.enabled) { Text(L(model.enabled ? "state.on" : "state.off")).font(.app(size: 13, weight: .semibold)) }.toggleStyle(PlayToggle(look: model.look, style: model.current, plain: true))
                    .accessibilityLabel("Pet cursor")
            }.padding(.horizontal, 20).padding(.top, 14).padding(.bottom, 6)

            HStack(alignment: .top, spacing: 18) {
                VStack(spacing: 12) {
                    ZStack(alignment: .bottomTrailing) {
                        ZStack {
                            Ellipse().fill(Color.black.opacity(0.055)).frame(width: human ? 180 : 300, height: human ? 75 : 126).offset(y: human ? 123.5 : 74)
                            StageView(stage: stage, model: model).frame(width: 436, height: 400).offset(y: human ? 29 : -20)
                        }.frame(maxWidth: .infinity).frame(height: 326, alignment: .bottom).clipped()
                        HStack(spacing: 6) {
                            Text(L("stage.turn")).font(.app(size: 11)).foregroundStyle(model.look.soft)
                            Button(L("stage.bones")) { stage.bones.toggle() }.buttonStyle(Pill(look: model.look, on: stage.bones)).disabled(model.current.animal == .picture)
                        }
                    }
                    Flow { ForEach(Act.allCases) { a in Button(model.current.text("move.\(a.rawValue)")) { play(a); if a != .treat { model.sound(a) } }.buttonStyle(Pill(look: model.look, on: stage.act == a && stage.only == .none)) } }
                }.frame(maxWidth: .infinity)

                Settings(model: model, stage: stage, tab: $tab).frame(width: 330)
            }.padding(.horizontal, 20)

            gallery.padding(.top, 12)
        }
        .frame(minWidth: 940, minHeight: 690).background(model.look.page).preferredColorScheme(.light).tint(model.look.accent)
        .onChange(of: model.toy) { _, n in if n != .none { play(.play) } }      // show it at once
        .onChange(of: model.game) { _, n in if n != .none { play(.play) } }
        .onChange(of: Plaything.of(model.current)) { _, _ in if stage.act == .play { play(.play) } }      // another pet, another toy
        .confirmationDialog(L("delete.ask", ["name": confirmDelete?.name ?? ""]), isPresented: Binding(get: { confirmDelete != nil }, set: { if !$0 { confirmDelete = nil } })) {
            Button(L("delete.title"), role: .destructive) { if let s = confirmDelete { model.remove(s) }; confirmDelete = nil }
        } message: { Text(L("delete.warning")) }
    }

    private func play(_ a: Act) { stage.anim.suits = Plaything.of(model.current); stage.toys = model.pastime; stage.play(a) }

    /// The white pill behind the chosen one.
    private func knob(_ on: Bool) -> some View { Capsule().fill(on ? Color.white : .clear).shadow(color: .black.opacity(on ? 0.2 : 0), radius: 1.5, y: 0.5) }

    /// The kinds of character. They decide which styles and toys there are to choose from.
    private var kinds: some View {
        HStack(spacing: 0) { ForEach([Animal.cat, .dog, .bear]) { kind($0) }; others }.padding(2).background(Capsule().fill(.black.opacity(0.08)))
    }
    private func kind(_ a: Animal) -> some View {
        let on = model.current.animal == a
        return Button { model.visit(a) } label: {
            Text(a.label).font(.app(size: 12.5, weight: .semibold)).lineLimit(1).fixedSize().padding(.horizontal, 10).frame(height: 28).background(knob(on)).contentShape(Capsule())
        }.buttonStyle(.plain).foregroundStyle(.black).accessibilityLabel(L("edit.character") + ": " + a.label).accessibilityAddTraits(on ? .isSelected : [])
    }

    /// The rest of them are in a list that drops down.
    private var others: some View {
        let rest: [Animal] = [.fox, .bunny, .person, .picture], on = rest.contains(model.current.animal), name = on ? model.current.animal.label : L("group.other")      // called after the one you chose from it
        return Button { more.toggle() } label: {
            HStack(spacing: 6) {
                Text(name).font(.app(size: 12.5, weight: .semibold)).lineLimit(1)
                Image(systemName: "chevron.down").font(.system(size: 8.5, weight: .bold))
            }.fixedSize().padding(.horizontal, 10).frame(height: 28).background(knob(on)).contentShape(Capsule())
        }.buttonStyle(.plain).foregroundStyle(.black).accessibilityLabel(L("edit.character") + ": " + name).accessibilityAddTraits(on ? .isSelected : [])
        .popover(isPresented: $more, arrowEdge: .bottom) {
            VStack(spacing: 0) {
                ForEach(rest) { a in
                    let now = model.current.animal == a
                    Button { more = false; model.visit(a) } label: {
                        Text(a.label).font(.app(size: 12.5, weight: .semibold)).lineLimit(1).frame(minWidth: 94, alignment: .leading).padding(.horizontal, 11).frame(height: 28).background(RoundedRectangle(cornerRadius: 9).fill(now ? Color.white : .clear)).contentShape(Rectangle())
                    }.buttonStyle(.plain).foregroundStyle(.black).accessibilityLabel(L("edit.character") + ": " + a.label).accessibilityAddTraits(now ? .isSelected : [])
                }
            }.padding(5).background(model.look.card).preferredColorScheme(.light)
        }
    }

    /// Which way the settings look and move.
    private var looks: some View {
        HStack(spacing: 2) {
            ForEach(Look.allCases) { k in
                Button { withAnimation(.easeOut(duration: 0.15)) { model.look = k } } label: {
                    Group { if k == .yarn { Ball(side: 22) } else { FaceView(style: model.current, side: 24) } }.frame(width: 36, height: 28).background(knob(model.look == k)).contentShape(Capsule())
                }.buttonStyle(.plain).help(L("look.title") + ": " + L("look.\(k.rawValue)")).accessibilityLabel(L("look.title") + ": " + L("look.\(k.rawValue)")).accessibilityAddTraits(model.look == k ? .isSelected : [])
            }
        }.padding(2).background(Capsule().fill(.black.opacity(0.08)))
    }

    /// The pet says hello in the language it speaks. People who can't read the current one still find it by its name.
    private var languages: some View {
        Button { speaking.toggle() } label: {
            HStack(spacing: 6) {
                Text(model.current.greets(Lang.now)).font(.app(size: 11.5, weight: .black, design: .rounded)).lineLimit(1).padding(.horizontal, 9).padding(.bottom, 6).frame(height: 28).background(Bubble().fill(.white)).background(Bubble().stroke(.black.opacity(0.14), lineWidth: 1)).offset(y: 2)
                Text(Lang.now?.name ?? "English").font(.app(size: 13, weight: .semibold)).lineLimit(1)
            }.fixedSize().contentShape(Rectangle())
        }.buttonStyle(.plain).foregroundStyle(.black).padding(.horizontal, 6).accessibilityLabel(L("language.title") + ": " + (Lang.now?.name ?? "English"))
        .popover(isPresented: $speaking, arrowEdge: .bottom) { LanguagePicker(model: model) { speaking = false } }
    }

    private var gallery: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Text(L("gallery.title")).font(.app(size: 13, weight: .bold))
                Spacer()
                Button(L("gallery.surprise")) { model.add(.random(model.current.animal)) }.buttonStyle(Pill(look: model.look))
                Button(L("gallery.copy")) { model.duplicate() }.buttonStyle(Pill(look: model.look))
                if !model.current.isBuiltin { Button(L("gallery.delete")) { confirmDelete = model.current }.buttonStyle(Pill(look: model.look)) }
            }.padding(.horizontal, 20)
            ScrollViewReader { sc in
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(model.shelf(model.current.animal)) { s in
                            Button { model.selected = s.id } label: {
                                VStack(spacing: 2) {
                                    Image(nsImage: Thumbs.image(s)).frame(width: 78, height: 72)
                                    Text(s.title).font(.app(size: 11, weight: s.id == model.selected ? .bold : .regular)).lineLimit(1).frame(width: 78).foregroundStyle(s.id == model.selected ? model.look.ink : .black)
                                }.padding(.vertical, 6).padding(.horizontal, 4)
                                .background(RoundedRectangle(cornerRadius: 12).fill(s.id == model.selected ? model.look.accent : model.look.card)).contentShape(Rectangle())
                            }.buttonStyle(.plain).id(s.id).accessibilityLabel(s.title).accessibilityAddTraits(s.id == model.selected ? .isSelected : [])
                        }
                    }.padding(.horizontal, 20).padding(.bottom, 16)
                }.onAppear { let first = CommandLine.arguments.contains("--film") ? "voltpaw" : model.selected; DispatchQueue.main.async { sc.scrollTo(first, anchor: .center) } }
                .onChange(of: model.selected) { _, n in withAnimation { sc.scrollTo(n, anchor: .center) } }
            }
        }
    }
}

/// The settings, a few at a time. The tabs are drawn from the character itself.
struct Settings: View {
    @ObservedObject var model: Model
    let stage: Stage
    @Binding var tab: Int
    static let tabs: [(key: String, part: Bit)] = [("edit.coat", .coat), ("edit.face", .pupilSize), ("edit.shape", .ears), ("edit.extras", .extras), ("edit.sticker", .edge), ("tab.cursor", .size)]
    var body: some View {
        let s = model.current, pic = s.animal == .picture, open = pic && (1...3).contains(tab) ? 0 : tab, look = model.look
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                ForEach(Array(Self.tabs.enumerated()).filter { !pic || !(1...3).contains($0.offset) }, id: \.offset) { i, t in
                    Button { tab = i } label: { BitView(part: i == 2 && s.isHuman ? .body : t.part, f: 0.62, style: s, side: 34).frame(maxWidth: .infinity).frame(height: 44).background(RoundedRectangle(cornerRadius: 14).fill(open == i ? look.accent : look.card)).contentShape(Rectangle()) }
                        .buttonStyle(.plain).help(s.text(t.key)).accessibilityLabel(s.text(t.key)).accessibilityAddTraits(open == i ? .isSelected : [])
                }
            }
            VStack(alignment: .leading, spacing: 0) {
                Text(s.text(Self.tabs[open].key)).font(.app(size: 15, weight: .bold)).padding(.horizontal, 14).padding(.top, 12).padding(.bottom, 2).accessibilityAddTraits(.isHeader)
                ScrollView { Group { if open == 5 { CursorSettings(model: model, stage: stage) } else { StyleEditor(model: model, tab: open) } }.padding(14) }.id(open)
            }.background(RoundedRectangle(cornerRadius: 16).fill(look.card))
        }
    }
}

struct StyleEditor: View {
    @ObservedObject var model: Model
    let tab: Int
    @State private var shown: Style?
    @State private var wait: DispatchWorkItem?       // the pictures on the tiles follow a moment later, so dragging stays smooth
    private func bind<T>(_ k: WritableKeyPath<Style, T>) -> Binding<T> { Binding(get: { model.current[keyPath: k] }, set: { v in model.edit { $0[keyPath: k] = v } }) }
    private func color(_ t: String, _ k: WritableKeyPath<Style, String>, _ ready: [String] = Swatches.all) -> some View { Swatches(label: t, look: model.look, hex: bind(k), ready: ready) }
    private func slider(_ t: String, _ p: Bit, _ k: WritableKeyPath<Style, Float>, _ r: ClosedRange<Double>) -> some View {
        PlaySlider(label: t, part: p, look: model.look, style: model.current, range: r, value: Binding(get: { Double(model.current[keyPath: k]) }, set: { v in model.edit { $0[keyPath: k] = Float(v) } }))
    }
    private func field(_ t: String, _ b: Binding<String>, _ hint: String) -> some View {
        VStack(alignment: .leading, spacing: 5) { Text(t).font(.app(size: 12.5, weight: .semibold)); TextField(hint, text: b).textFieldStyle(.plain).font(.app(size: 13)).padding(.horizontal, 10).frame(height: 32).background(RoundedRectangle(cornerRadius: 10).fill(.white)).overlay(RoundedRectangle(cornerRadius: 10).stroke(.black.opacity(0.16))).accessibilityLabel(t) }
    }
    private func tiles<T: Identifiable & Equatable>(_ t: String, _ all: [T], _ now: T, _ label: (T) -> String, _ picture: (inout Style, T) -> Void, _ put: @escaping (inout Style, T) -> Void) -> some View where T.ID: LosslessStringConvertible {
        let base = shown ?? model.current
        return Tiles(label: t, look: model.look, tint: .black, items: all.map { x in var p = base; picture(&p, x); return .init(id: String(x.id), label: label(x), style: p, on: x == now, pick: { model.edit { put(&$0, x) } }) })
    }
    private static let powers: [Power: String] = [.none: "circle.slash", .lightning: "bolt.fill", .fire: "flame.fill", .ice: "snowflake", .quake: "mountain.2.fill", .shadow: "cloud.fill", .stars: "sparkles"]

    var body: some View {
        let s = model.current, pic = s.animal == .picture
        VStack(alignment: .leading, spacing: 13) {
            switch tab {
            case 0:
                VStack(alignment: .leading, spacing: 5) {
                    field(L("edit.name"), Binding(get: { model.current.title }, set: { v in if v != model.current.title { model.edit { $0.name = v } } }), L("edit.name"))
                    if s.isBuiltin { Text(L("edit.copyNote")).font(.app(size: 11)).foregroundStyle(.black.opacity(0.6)) }
                }
                if pic {
                    HStack(alignment: .bottom) { field(L("edit.emoji"), Binding(get: { s.emoji }, set: { v in model.edit { $0.emoji = v.last.map(String.init) ?? ""; $0.imageFile = nil } }), "⛄").frame(width: 90); Button(L("edit.emojiList")) { NSApp.orderFrontCharacterPalette(nil) }.buttonStyle(Pill(look: model.look)) }
                    Button(L("edit.ownPicture")) { model.choosePicture() }.buttonStyle(Pill(look: model.look, fill: .black.opacity(0.08)))
                } else if s.isHuman {
                    color(s.text("edit.mainColour"), \.fur, Style.skins); color(s.text("edit.secondColour"), \.fur2, Style.hairs)
                    color(L("edit.top"), \.vest); color(L("edit.bottom"), \.trousers); color(L("edit.belt"), \.sash)
                } else {
                    tiles(L("edit.pattern"), Pattern.allCases, s.pattern, \.label, { $0.pattern = $1 }) { $0.pattern = $1 }
                    color(L("edit.mainColour"), \.fur)
                    if s.pattern != .solid || s.animal == .bear || s.isPug { color(L("edit.secondColour"), \.fur2) }
                    color(L("edit.insideEars"), \.inner)
                }
            case 1:
                slider(L("edit.eyeSize"), .eyeSize, \.eyeSize, 0.6...(s.isHuman ? 1.3 : 1.4)); slider(L("edit.pupilSize"), .pupilSize, \.pupilSize, 0.3...0.95)
                color(L("edit.eyes"), \.eye); if !s.isHuman { color(L("edit.pupils"), \.pupil) }
                if s.animal == .cat || s.animal == .bunny || s.animal == .bear { Toggle(isOn: bind(\.nose)) { Text(L("edit.nose")).font(.app(size: 12.5, weight: .semibold)) }.toggleStyle(PlayToggle(look: model.look, style: s)) }
            case 2:
                slider(L("edit.body"), .body, \.chub, 0.8...1.35); slider(L("edit.head"), .head, \.head, 0.8...1.25); slider(L("edit.ears"), .ears, \.ears, 0.5...1.5)
                if !s.isHuman { slider(L("edit.tail"), .tail, \.tail, 0.4...1.3) }
                if s.animal != .bunny && s.animal != .bear && !s.isHuman { slider(L("edit.fluff"), .fluff, \.fluff, 0.8...3) }
            case 3:
                tiles(L("edit.wearing"), Accessory.of(s.animal), s.accessory, { s.text("wear.\($0.rawValue)") }, { $0.accessory = $1 }) { $0.accessory = $1 }
                if (s.accessory != .none && s.accessory != .ring && s.accessory != .silk) || s.pattern.rawValue >= 6 { color(L("edit.itsColour"), \.accessoryColor) }
                Tiles(label: L("edit.power"), look: model.look, tint: .hex(s.accent), items: Power.allCases.map { p in .init(id: "\(p)", label: p.label, symbol: Self.powers[p], on: p == s.power, pick: { model.edit { $0.power = p } }) })
                if s.power != .none { color(L("edit.powerColour"), \.accent) }
            default:
                slider(L("edit.edgeWidth"), .edge, \.outlineWidth, 0...2); color(L("edit.edgeColour"), \.outline)
                field(L("edit.says"), Binding(get: { model.current.says }, set: { v in if v != model.current.says { model.edit { $0.word = String(v.prefix(10)) } } }), model.current.greets(Lang.now))
                if s.power == .none { color(L("edit.hearts"), \.accent) }
            }
        }.font(.app(size: 12.5)).foregroundStyle(.black).frame(maxWidth: .infinity, alignment: .leading)
        .onChange(of: model.current, initial: true) { _, n in
            guard shown != nil else { shown = n; return }
            wait?.cancel(); let w = DispatchWorkItem { shown = n }; wait = w; DispatchQueue.main.asyncAfter(deadline: .now() + 0.18, execute: w)
        }
    }
}

struct CursorSettings: View {
    @ObservedObject var model: Model
    @ObservedObject var stage: Stage
    private func slider(_ t: String, _ p: Bit, _ b: Binding<Double>, _ r: ClosedRange<Double>, _ done: (() -> Void)? = nil) -> some View { PlaySlider(label: L(t), part: p, look: model.look, style: model.current, range: r, value: b, done: done) }
    private func toggle(_ t: String, _ b: Binding<Bool>) -> some View { Toggle(isOn: b) { Text(L(t)) }.toggleStyle(PlayToggle(look: model.look, style: model.current)) }
    /// One switch for every kind of sound. Switching one on lets you hear it.
    private func noise(_ n: Noise) -> some View {
        Toggle(isOn: Binding(get: { model.hears(n) }, set: { model.hear(n, $0); if $0 { model.sample(n) } })) { Text(model.current.text("sound.\(n.rawValue)")) }.toggleStyle(PlayToggle(look: model.look, style: model.current))
    }
    /// What this character can play with.
    private var toys: [Tiles.Item] {
        let s = model.current, now = model.pastime, all = [Plaything.none, .any] + Plaything.of(s)
        return all.map { k in Tiles.Item(id: k.rawValue, label: k.label, picture: Plaything.picture(k, 46, s), on: k == now, pick: { model.pastime = k }) }
    }
    /// What it does by itself while nothing happens. A click shows one of them in the preview. The numbers of a person are those of the picture in the docs.
    private var idles: [Tiles.Item] {
        Fun.of(model.current).enumerated().map { i, f in Tiles.Item(id: "\(f)", label: "\(i + 1). " + L("fun.\(f)"), on: stage.only == f, pick: { stage.show(f) }) }
    }
    /// What the dot looks like.
    private var dots: [Tiles.Item] {
        [(false, "dot.dark"), (true, "dot.laser")].map { l, k in Tiles.Item(id: k, label: model.current.text(k), picture: SystemPointer.picture(l, 46, spear: model.spear), on: model.laser == l, pick: { model.laser = l }) }
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            slider("cursor.size", .size, $model.size, 36...150); slider("cursor.opacity", .opacity, $model.opacity, 0.3...1)
            Divider()
            Tiles(label: model.current.text("toy.title"), look: model.look, tint: model.look.accent, items: toys, across: 3)
            Text(L("toy.note")).font(.app(size: 11.5)).foregroundStyle(.black.opacity(0.65)).fixedSize(horizontal: false, vertical: true)
            if !idles.isEmpty { Tiles(label: L("fun.title"), look: model.look, tint: model.look.accent, items: idles, across: 3) }
            Divider()
            toggle("cursor.hideArrow", $model.hidePointer)
            toggle("cursor.dot", $model.showDot).disabled(!model.hidePointer)
            Tiles(label: "", look: model.look, tint: model.look.accent, items: dots, across: 3).disabled(!model.hidePointer || !model.showDot).opacity(model.hidePointer && model.showDot ? 1 : 0.45)
            toggle("cursor.typing", $model.hideTyping); toggle("cursor.naps", $model.naps)
            Divider()
            toggle("cursor.sounds", Binding(get: { model.sounds }, set: { model.sounds = $0; model.sample() }))
            slider("cursor.volume", .volume, $model.soundVolume, 0.05...1) { model.sample() }.disabled(!model.sounds).opacity(model.sounds ? 1 : 0.45)
            VStack(alignment: .leading, spacing: 7) { ForEach(Noise.allCases, id: \.self) { n in noise(n) } }.padding(.leading, 18).disabled(!model.sounds).opacity(model.sounds ? 1 : 0.45)
            Divider()
            toggle("cursor.login", Binding(get: { model.atLogin }, set: { model.atLogin = $0 }))
            if let e = model.loginError { Text(e).font(.app(size: 11)).foregroundStyle(.red) }
            Divider()
            Text(L("cursor.reactsTitle")).font(.app(size: 12.5, weight: .bold))
            Text(["click", "drag", "scroll", "volume", "gentle", "hard", "opening", "alone"].map { model.current.text("reacts.\($0)") }.joined(separator: "\n")).font(.app(size: 12)).lineSpacing(4).foregroundStyle(.black.opacity(0.65))
            Text(L("cursor.shortcut", ["keys": "Control-Option-Command-C"])).font(.app(size: 12)).foregroundStyle(.black.opacity(0.65))
        }.font(.app(size: 12.5, weight: .medium)).foregroundStyle(.black).frame(maxWidth: .infinity, alignment: .leading)
    }
}
