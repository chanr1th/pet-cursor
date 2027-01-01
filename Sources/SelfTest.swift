import AppKit
import QuartzCore
import SwiftUI
import simd

/// Tests that use a scripted mouse, so the real pointer is never moved.
enum SelfTest {
    /// Runs the follower without any window and checks each reaction.
    static func logic() -> Bool {
        var ok = true
        func check(_ n: String, _ b: Bool, _ note: String = "") { print(b ? "PASS" : "FAIL", n, note); ok = ok && b }
        func run(_ secs: Double, _ f: Follower, _ g: (Double, Int) -> MouseSample) -> Set<Act> { var s = Set<Act>(); for i in 0..<Int(secs * 60) { f.step(1 / 60, g(Double(i) / 60, i)); s.insert(f.anim.act) }; return s }
        func at(_ x: CGFloat, _ y: CGFloat) -> MouseSample { var m = MouseSample(); m.p = CGPoint(x: x, y: y); return m }
        func fresh() -> Follower { let f = Follower(); f.size = 0.72; f.jump(to: CGPoint(x: 500, y: 500)); _ = run(1.5, f) { _, _ in at(500, 500) }; return f }

        var f = fresh(); check("settles to idle", f.anim.act == .idle, f.anim.act.rawValue)
        let paw = projectGround(cos(f.anim.heading) * 33, sin(f.anim.heading) * 33)
        check("paws rest on the pointer", hypot(f.pos.x + CGFloat(paw.x) * 0.72 - 500, f.pos.y + CGFloat(paw.y) * 0.72 - 501) < 2)
        for (n, x, y) in [("right", 900.0, 500.0), ("left", 100, 500), ("up", 500, 900), ("down", 500, 100)] {
            f = fresh(); let s = run(0.6, f) { _, _ in at(x, y) }
            check("runs \(n)", s.contains(.run)); check("catches up \(n)", hypot(f.pos.x - x, f.pos.y - y) < 45, "gap \(Int(f.gap))")
        }
        for (n, a) in [("right", Float(0)), ("left", .pi), ("up", .pi / 2), ("down", -.pi / 2)] { for v in [60.0, 150, 400] {
            f = fresh(); _ = run(1, f) { t, _ in at(500 + CGFloat(cos(a)) * v * t, 500 + CGFloat(sin(a)) * v * t) }
            check("faces \(n) when going \(n) at \(Int(v))", abs(wrapAngle(f.anim.heading - a)) < 0.3, "\(f.anim.heading)")
        } }
        f = fresh(); var worst: Float = 0; _ = run(20, f) { t, i in   // frantic use: the springs must never fly apart
            var m = at(500 + 380 * CGFloat(sin(t * 3.1) * cos(t * 1.7)), 500 + 300 * CGFloat(sin(t * 2.3))); m.leftClicks = i % 47 == 0 ? 1 : 0; m.scroll = i % 200 < 30 ? 6 : 0
            let p = f.anim.pose; worst = max(worst, simd_length(p.head), simd_length(p.hip), simd_length(p.chest), simd_length(p.fl)); if worst.isNaN { worst = 999 }; return m }
        check("body holds together", worst < 95, "\(worst)")
        f = fresh(); for _ in 0..<40 { var m = at(900, 500); m.leftClicks = 1; f.step(0.5, m) }
        check("survives a slow computer", simd_length(f.anim.pose.head) < 95)
        f = fresh(); check("slow move walks", run(1, f) { t, _ in at(500 + 90 * t, 500) }.contains(.walk))
        f = fresh(); check("left click", run(0.1, f) { _, i in var m = at(500, 500); m.leftClicks = i == 2 ? 1 : 0; return m }.contains(.leftPaw))
        f = fresh(); check("right click", run(0.1, f) { _, i in var m = at(500, 500); m.rightClicks = i == 2 ? 1 : 0; return m }.contains(.rightPaw))
        f = fresh(); check("middle click", run(0.1, f) { _, i in var m = at(500, 500); m.otherClicks = i == 2 ? 1 : 0; return m }.contains(.bothPaws))
        f = fresh(); check("drag", run(0.5, f) { t, i in var m = at(500 + 100 * t, 500); m.left = true; m.leftClicks = i == 0 ? 1 : 0; return m }.contains(.drag))
        _ = run(1, f) { _, _ in at(550, 500) }; check("drag ends", f.anim.act == .idle, f.anim.act.rawValue)
        f = fresh(); check("scroll rolls", run(0.4, f) { _, _ in var m = at(500, 500); m.scroll = 4; return m }.contains(.roll))
        _ = run(1, f) { _, _ in at(500, 500) }; check("roll ends", f.anim.act == .idle, f.anim.act.rawValue)
        f = fresh(); check("volume talks", run(0.1, f) { _, i in var m = at(500, 500); m.volume = i == 1 ? 0.5 : nil; return m }.contains(.meow))
        f = fresh(); check("busy waits", run(0.2, f) { _, _ in var m = at(500, 500); m.busy = true; return m }.contains(.loading))
        f = fresh(); var s = run(1.6, f) { t, _ in at(500 + 35 * CGFloat(sin(t * 2 * .pi * 3)), 500) }; check("gentle shake purrs", s.contains(.purr) && !s.contains(.fall))
        f = fresh(); s = run(1.6, f) { t, _ in at(500 + 150 * CGFloat(sin(t * 2 * .pi * 4)), 500) }; check("hard shake falls", s.contains(.fall) && !s.contains(.purr))
        for (n, wide, fast, a) in [("spinning", 150.0, 4.0, Act.fall), ("purring", 35.0, 3.0, Act.purr)] {
            f = fresh()
            for i in 0..<200 where f.anim.act != a { f.step(1 / 60.0, at(500 + CGFloat(wide * sin(Double(i) / 60 * 2 * .pi * fast)), 500)) }
            var stalls = 0, busy = 0, far: CGFloat = 0
            for i in 0..<100 {
                let q = Double(i) / 60 * 2.2, p = f.pos
                f.step(1 / 60.0, at(500 + CGFloat(400 * sin(q)), 900 - CGFloat(400 * cos(q))))
                if f.anim.act == a { busy += 1 }
                if i > 30 { far = max(far, f.gap); if hypot(f.pos.x - p.x, f.pos.y - p.y) < 2 { stalls += 1 } }
            }
            check("glides along while \(n)", stalls == 0 && busy == 100 && far < 260)
        }
        f = fresh(); s = run(60, f) { _, _ in at(500, 500) }; check("sits, then sleeps", s.contains(.sit) && f.anim.act == .sleep)
        check("wakes", run(0.3, f) { _, _ in at(530, 500) }.contains(.wake))
        f = fresh(); f.allowSleep = false; check("no nap when off", !run(60, f) { _, _ in at(500, 500) }.contains(.sleep))
        func left(_ toy: Plaything) -> Follower { let f = fresh(); f.toy = toy; return f }
        f = left(.yarn); check("does not play too soon", !run(8, f) { _, _ in at(500, 500) }.contains(.play)); s = run(40, f) { _, _ in at(500, 500) }
        check("plays when left alone, with breaks", s.contains(.play) && s.contains(.sit) && !s.contains(.sleep)); _ = run(40, f) { _, _ in at(500, 500) }; check("sleeps after playing", f.anim.act == .sleep)
        f = left(.fish); check("plays nothing while you type", !run(60, f) { _, i in var m = at(500, 500); m.typed = i % 60 == 0; return m }.contains(.play))
        for toy in Plaything.real {
            f = left(toy); _ = run(18, f) { _, _ in at(500, 500) }; check("plays with \(toy.rawValue)", f.anim.act == .play && f.anim.toy == toy && f.anim.toyShow > 0.95)
            var jump: Float = 0, body: Float = 0, was = toy.spot(0).p; for i in 1..<3000 { let p = toy.spot(Float(i) / 120).p; jump = max(jump, simd_length(p - was)); was = p }
            let a = Animator(); a.toys = toy; a.play(.play); for _ in 0..<1500 { a.step(1 / 60); body = max(body, simd_length(a.pose.head), simd_length(a.pose.fl), simd_length(a.pose.hl)) }
            check("\(toy.rawValue) moves smoothly", jump < 5 && body < 95, "\(jump) \(body)")
            _ = run(0.1, f) { _, _ in at(560, 500) }; check("drops the \(toy.rawValue) when the mouse moves", f.anim.act != .play); _ = run(0.4, f) { _, _ in at(560, 500) }; check("and it is gone", f.anim.toyShow < 0.02)
        }
        f = left(.none); check("no toy, no play", !run(39, f) { _, _ in at(500, 500) }.contains(.play)); f = left(.any); _ = run(18, f) { _, _ in at(500, 500) }; check("surprise picks a toy of the pet", f.anim.suits.contains(f.anim.toy) && f.anim.act == .play)
        let general: [Plaything] = [.none, .any, .juice, .bored], cats: [Plaything] = [.yarn, .mouse, .feather, .laser, .fish], dogs: [Plaything] = [.ball, .bone]
        for a in Animal.allCases {
            var picked = Set<Plaything>(); for _ in 0..<1000 { picked.insert(Plaything.any.pick(Plaything.of(a))) }
            check("and sooner or later every toy of a \(a.rawValue), but no other", picked == Set(Plaything.of(a)))
            check("some toys are for everybody", general.allSatisfy { $0.fit(Plaything.of(a)) == $0 })
        }
        check("cats and dogs have their own toys", Array(Plaything.of(.cat).prefix(5)) == cats && Array(Plaything.of(.dog).prefix(2)) == dogs)
        check("a toy that doesn't suit the pet is swapped", Plaything.yarn.fit(Plaything.of(.dog)) == .ball && Plaything.bone.fit(Plaything.of(.dog)) == .bone && Plaything.bone.fit(Plaything.of(.cat)) == .yarn)
        let panda = Style.builtins.first { $0.id == "panda" }!, bear = Style.builtins.first { $0.id == "bear" }!, treats = Plaything.of(panda)
        check("a panda eats bamboo, and a bear doesn't", Plaything.ball.fit(treats) == .bamboo && Plaything.juice.fit(treats) == .juice && !Plaything.of(bear).contains(.bamboo) && treats.count > 3)
        func patched(_ s: Style) -> Float { buildRig(Animator().pose, style: s, heading: -1.57, eyes: .open, spinner: -1, time: 0).u.fur2.w }
        check("a panda keeps its patches when saved", panda.isPanda && (try? JSONDecoder().decode(Style.self, from: JSONEncoder().encode(panda))) == panda && !bear.isPanda && patched(panda) == 2 && patched(bear) == 1)
        let stalk = Plaything.munch(0), stub = Plaything.munch(4.6), fresh2 = Plaything.munch(7.39)
        check("the bamboo gets eaten, and there is a new one", stalk.left == 1 && stub.left < 0.25 && stub.left > 0 && fresh2.left > 0.98 && fresh2.bite < 0.01 && fresh2.down < 0.01, "\(stub.left) \(fresh2.left)")
        let full = Plaything.drink(0), little = Plaything.drink(4.6), refill = Plaything.drink(7.99)
        check("the juice goes down, and the glass is filled again", full.level == 1 && little.level < 0.2 && little.level > 0 && refill.level > 0.98 && refill.sip < 0.01 && refill.down < 0.01, "\(little.level) \(refill.level)")
        // Treats
        func who(_ id: String) -> Style { Style.builtins.first { $0.id == id }! }
        func likes(_ what: Plaything, _ l: [String]) -> Bool { l.allSatisfy { Plaything.treat(who($0)) == what } }
        check("cats get a fish, dogs a bone, bears bamboo, and everybody else a fish", likes(.fish, ["midnight", "voltpaw", "fox", "bunny", "frog"]) && likes(.bone, ["puppy", "pug", "foldedpug", "bulldog"]) && likes(.bamboo, ["bear", "panda"]))
        f = fresh(); _ = run(60, f) { _, _ in at(500, 500) }; let slept = f.anim.act == .sleep; f.feed()
        var heard = 0, always = true
        for i in 0..<325 { var m = at(500, 500); m.leftClicks = i % 40 == 7 ? 1 : 0; m.scroll = i % 50 == 9 ? 4 : 0; f.step(1 / 60, m); if f.cue == .treat { heard += 1 }; always = always && f.anim.act == .treat }
        check("wakes up for a treat, and clicks don't take it away", slept && always, f.anim.act.rawValue); check("three bites can be heard", heard == 3, "\(heard)")
        _ = run(1, f) { _, _ in at(500, 500) }; check("and then it goes on as before", f.anim.act == .idle && f.anim.toyShow < 0.02, f.anim.act.rawValue)
        f = fresh(); f.feed(); _ = run(1, f) { _, _ in at(500, 500) }; s = run(1.6, f) { t, _ in at(500 + 150 * CGFloat(sin(t * 2 * .pi * 4)), 500) }; check("a hard shake does take it away", s.contains(.fall))
        f = fresh(); _ = run(0.5, f) { t, _ in at(500, 500 + 500 * t) }; f.feed(); _ = run(1, f) { _, _ in at(500, 750) }; check("nobody eats with their back to you", sin(f.anim.heading) < 0, "\(f.anim.heading)")
        do {
            f = fresh(); f.feed(); var stalls = 0, busy = 0, far: CGFloat = 0
            for i in 0..<100 {
                let q = Double(i) / 60 * 2.2, p = f.pos
                f.step(1 / 60.0, at(500 + CGFloat(400 * sin(q)), 900 - CGFloat(400 * cos(q))))
                if f.anim.act == .treat { busy += 1 }
                if i > 30 { far = max(far, f.gap); if hypot(f.pos.x - p.x, f.pos.y - p.y) < 2 { stalls += 1 } }
            }
            check("glides along while eating", stalls == 0 && busy == 100 && far < 260, "\(stalls) \(busy) \(far)")
            var rest: Float = 1, body: Float = 0, less = true
            for i in 0..<700 { let now = Plaything.eat(Float(i) / 125).left; less = less && now <= rest + 1e-5; rest = now }
            let a = Animator(); a.play(.treat); for _ in 0..<340 { a.step(1 / 60); body = max(body, simd_length(a.pose.head), simd_length(a.pose.fl), simd_length(a.pose.hl)) }
            let end = Plaything.eat(Plaything.meal); check("a treat gets smaller with every bite, until nothing is left", Plaything.eat(0).left == 1 && less && end.left == 0 && end.bite < 0.01 && body < 95, "\(body)")
        }
        func cues(_ secs: Double, _ g: (Double, Int) -> MouseSample) -> [Act] { let f = fresh(); var l: [Act] = []; for i in 0..<Int(secs * 60) { f.step(1 / 60, g(Double(i) / 60, i)); if let c = f.cue { l.append(c) } }; return l }
        check("one sound per click", cues(1) { _, i in var m = at(500, 500); m.leftClicks = i == 2 ? 1 : 0; return m } == [.leftPaw])
        check("one sound per scroll", cues(1) { _, _ in var m = at(500, 500); m.scroll = 4; return m } == [.roll])
        check("one sound per volume change", cues(1) { _, i in var m = at(500, 500); m.volume = i == 1 ? 0.5 : nil; return m } == [.meow])
        check("hard shake sounds once", cues(1.6) { t, _ in at(500 + 150 * CGFloat(sin(t * 2 * .pi * 4)), 500) } == [.fall])
        check("moving and resting are silent", cues(60) { t, _ in at(500 + min(400, 300 * t), 500) }.isEmpty)
        check("every sound belongs to one kind", Act.allCases.allSatisfy { (Sounds.kind($0) != nil) == (Sounds.name($0, .cat) != nil) } && Noise.allCases.allSatisfy { Sounds.kind($0.sample) == $0 } && Sounds.kind(.purr) != Sounds.kind(.meow))
        let broken = Sounds.shared.broken(); check("every sound file plays", broken.isEmpty, broken.joined(separator: " "))
        for i in 0..<200 { let a = Animal.allCases[i % Animal.allCases.count], r = Style.random(a); if r.animal != a || (try? JSONDecoder().decode(Style.self, from: JSONEncoder().encode(r))) != r { check("style round trip", false) } }
        f = fresh(); _ = run(0.6, f) { _, _ in at(900, 500) }; _ = run(1.5, f) { _, _ in at(900, 500) }
        check("turns back to face you", abs(wrapAngle(f.anim.heading + 0.8)) < 0.1, "\(f.anim.heading)")
        if ProcessInfo.processInfo.environment["PETCURSOR_DIR"] != nil {
            let q = Model(), was = (q.sounds, q.soundVolume); q.sounds = false; q.soundVolume = 0.3
            check("sound settings are remembered", { let r = Model(); return !r.sounds && r.soundVolume == 0.3 }()); (q.sounds, q.soundVolume) = was
            let allOn = Noise.allCases.allSatisfy(q.hears); q.hear(.purr, false); q.hear(.click, false); q.hear(.click, false); let r = Model()
            check("every kind of sound has its own switch, which is remembered", allOn && Noise.allCases.allSatisfy { r.hears($0) == ($0 != .purr && $0 != .click) } && r.mute.count == 2); Noise.allCases.forEach { q.hear($0, true) }
            let l = Model(), off = !l.lasers; l.showDot = false; l.hidePointer = false; l.lasers = true
            check("the laser is remembered, and brings the dot back", off && l.showDot && l.hidePointer && Model().lasers); l.showDot = false; let dark = l.lasers; l.showDot = true; l.lasers = false
            let worn = l.selected; l.selected = "nezha"; let his = l.spear && l.current.text("dot.laser") != L("dot.laser"); l.selected = "puppy"; check("a person points with a spear where a pet has the laser", his && !l.spear && l.current.text("dot.laser") == L("dot.laser")); l.selected = worn
            check("without a dot there is no laser", !dark && !Model().lasers)
            let a = Model(); a.selected = "marmalade"; a.edit { $0.fur = "3366FF" }; a.edit { $0.name = "Blue" }
            check("editing a built-in makes one copy", a.custom.count == 1 && a.current.name == "Blue" && Style.builtins[1].fur == "F08C2E")
            a.save(); let b = Model(); check("custom style survives a restart", b.custom == a.custom && b.current == a.current)
            b.remove(b.current); check("delete falls back to Midnight", b.custom.isEmpty && b.current.id == "midnight")
            b.add(.random(.dog)); let mine = b.selected; b.selected = "pug"; b.visit(.cat); let cat = b.selected; b.visit(.dog)
            check("a kind brings back the pet you had", cat == "midnight" && b.selected == "pug", "\(cat) \(b.selected)")
            let shelves = Animal.allCases.map { b.shelf($0) }, dogShelf = b.shelf(.dog)
            check("every kind of pet has its own shelf, with yours first", shelves.map(\.count).reduce(0, +) == b.all.count && dogShelf.allSatisfy { $0.animal == .dog } && dogShelf[0].id == mine)
            b.selected = mine; b.remove(b.current); check("deleting one shows the next of its kind", b.current.id == "puppy", b.current.id); b.selected = "midnight"
            let fm = FileManager.default, old = Store.folder.appendingPathComponent("old"), new = Store.folder.appendingPathComponent("new")
            func note(_ u: URL) -> URL { u.appendingPathComponent("in/a.txt") }
            func read(_ u: URL) -> String? { try? String(contentsOf: note(u), encoding: .utf8) }
            try? fm.createDirectory(at: old.appendingPathComponent("in"), withIntermediateDirectories: true); try? "1".write(to: note(old), atomically: true, encoding: .utf8)
            let first = Store.adopt(old, new); try? "2".write(to: note(old), atomically: true, encoding: .utf8); let second = Store.adopt(old, new)
            check("takes along what Cat Cursor had saved, once, and leaves it there", first && !second && read(new) == "1" && read(old) == "2")
            try? fm.removeItem(at: old); try? fm.removeItem(at: new)
        }
        if let en = Lang.english {     // only inside the finished app, where the language files are
            let ids = Lang.all.filter { $0.file == nil }.map(\.id); check("ships five languages", Set(ids).isSuperset(of: ["en", "zh-Hans", "fr", "km", "ko"]), "\(ids)"); check("Khmer comes first, then English", ids.prefix(2) == ["km", "en"], "\(ids)")
            for l in Lang.all where l.file == nil && l.id != "en" { let gone = en.texts.keys.filter { Language.base($0) == $0 && l.texts[$0] == nil }; check("\(l.name) is complete", gone.isEmpty, gone.joined(separator: " ")) }
            var missing: [String] = []; func need(_ k: String) { if en.texts[k] == nil { missing.append(k) } }
            Act.allCases.forEach { need("move.\($0.rawValue)") }; Plaything.allCases.forEach { need("toy.\($0.rawValue)") }; Animal.allCases.forEach { need("animal.\($0.rawValue)") }; Pattern.allCases.forEach { need("pattern.\($0)") }; Accessory.allCases.forEach { need("wear.\($0.rawValue)") }; Noise.allCases.forEach { need("sound.\($0.rawValue)") }; Fun.allCases.filter { $0 != .none }.forEach { need("fun.\($0)") }; Power.allCases.forEach { need("power.\($0.rawValue)") }; Style.builtins.forEach { need("style.\($0.id)") }
            check("every move and style has a text", missing.isEmpty, missing.joined(separator: " "))
            Lang.use("en"); check("English stays as it was", Style.builtins.allSatisfy { $0.title == $0.name && $0.says == $0.word } && Animal.cat.label == "Cat" && L("menu.off") == "Turn Off" && L("cursor.login") == "Open when I log in")
            func finds(_ w: [String]) -> String? { Lang.match(w)?.id }
            let heads = [("cat", Style.builtins.first { $0.id == "midnight" }), ("dog", Style.builtins.first { $0.id == "puppy" }), ("pug", Style.builtins.first { $0.id == "pug" }), ("folds", Style.builtins.first { $0.id == "foldedpug" }), ("bulldog", Style.builtins.first { $0.id == "bulldog" }), ("bear", Style.builtins.first { $0.id == "bear" }), ("panda", Style.builtins.first { $0.id == "panda" }), ("fox", Style.builtins.first { $0.id == "fox" }), ("bunny", Style.builtins.first { $0.id == "bunny" }), ("person", Style.builtins.first { $0.id == "nezha" })]
            check("the switch has the head of the pet, not always a cat's", heads.allSatisfy { k, s in s.map { Bit.kind($0) } == k })
            let snow = Style.builtins.first { $0.id == "frog" }
            check("the emoji pet is a snowman at first", snow?.emoji == "⛄" && Style().emoji == "⛄" && snow?.word == "BRRR!")
            let shout = Effects.bubbleFont(20, "\u{1798}"), next = (shout.fontDescriptor.object(forKey: .cascadeList) as? [NSFontDescriptor] ?? []).compactMap { $0.object(forKey: .family) as? String }
            check("Khmer is drawn in Nokora, which is inside the app, normal and bold", next == ["Nokora"] && ["Nokora-Regular", "Nokora-Bold"].allSatisfy { Bundle.main.url(forResource: $0, withExtension: "ttf", subdirectory: "Fonts") != nil && NSFont(name: $0, size: 12) != nil }, "\(next)")
            check("follows the computer", finds(["fr-CA"]) == "fr" && finds(["zh-CN"]) == "zh-Hans" && finds(["zh-Hans-SG"]) == "zh-Hans" && finds(["km_KH"]) == "km" && finds(["ko"]) == "ko" && finds(["xx", "ko-KR"]) == "ko" && finds(["es-MX"]) == nil && finds(["en-GB", "fr"]) == "en")
            check("Traditional Chinese readers don't get Simplified", finds(["zh-Hant-TW"]) == nil && finds(["zh-HK"]) == nil)
            func spoken(_ id: String) -> Language? { Lang.all.first { $0.id == id } }
            var typed = who("puppy"), blank = who("puppy"); typed.word = "Hi"; blank.word = " "
            check("every pet says hello in its own way, in every language", who("puppy").greets(en) == "WOOF!" && who("midnight").greets(en) == "MEOW!" && who("bear").greets(en) == "ROAR!" && who("puppy").greets(spoken("ko")) == spoken("ko")?.texts["word.woof"]
                && who("puppy").greets(spoken("km")) != who("midnight").greets(spoken("km")) && typed.greets(spoken("fr")) == "Hi" && blank.greets(en) == "WOOF!")
            Lang.use("fr"); var mine = Style.builtins[8]; let shown = mine.title; mine.id = "X"; mine.name = "Bear"; mine.word = "Hello"
            check("built-in styles are translated, own names and words are not", shown == "Ours" && mine.title == "Bear" && mine.says == "Hello" && Style.builtins[8].says == "GROAR !")
            check("a copy of a copy keeps its name", Model.copyName("Ours") == "Ours à moi" && Model.copyName("Ours à moi") == "Ours à moi")
            check("fills in words", L("delete.ask", ["name": "{name} $1"]) == "Supprimer « {name} $1 » ?")
            func read(_ s: String) -> Language? { try? Language(Data(s.utf8), id: "t", english: en.texts) }
            let bits = read(#"{"language":"Test","code":"xx","texts":{"tab.style":"Look","delete.ask":"Gone?","nonsense":"x","tab.cursor":5,"edit.nose":" ","menu.off.mac":"Uit"}}"#)
            check("keeps only the good lines of a file", bits?.texts == ["tab.style": "Look", "menu.off.mac": "Uit"], "\(bits?.texts ?? [:])")
            check("refuses broken files", read("{") == nil && read("[]") == nil && read(#"{"texts":{"tab.style":"x"}}"#) == nil && read(#"{"language":"A","texts":{}}"#) == nil)
            check("the file to translate opens again", read(Lang.template())?.texts.count == en.texts.count && Lang.template().contains("My language"))
            if ProcessInfo.processInfo.environment["PETCURSOR_DIR"] != nil {
                let u = Store.folder.appendingPathComponent("in.json"); try? #"{"language":"Nederlands","code":"nl","author":"../../An na","texts":{"tab.style":"Stijl"}}"#.write(to: u, atomically: true, encoding: .utf8)
                let l = try? Lang.add(u), m = Model(); m.language = l?.id ?? ""
                check("somebody's own language works", L("tab.style") == "Stijl" && L("tab.cursor") == "Cursor" && finds(["nl-BE"]) == l?.id, l?.id ?? "")
                check("its file stays in its folder", l?.file?.deletingLastPathComponent().resolvingSymlinksInPath().path == Lang.folder.resolvingSymlinksInPath().path)
                check("the language is remembered", { _ = Model(); return Lang.now?.id == l?.id }()); let had = Lang.all.count; _ = try? Lang.add(u); check("adding it again replaces it", Lang.all.count == had)
                try? FileManager.default.removeItem(at: Lang.folder); m.language = ""
                check("yarn is the first design", m.look == .yarn); m.look = .parts; check("the chosen design is remembered", Model().look == .parts); m.look = .yarn
                var gone = 0; let bar = NSStatusBar.system.statusItem(withLength: 24); var p: MenuPanel? = bar.button.map { MenuPanel(CatMenu(model: m, yarnOut: false, treat: {}, throwYarn: {}, customize: {}, quit: {}), under: $0) { gone += 1 } }
                let z = p?.frame.size ?? .zero; check("the menu has a size and can take keys", z.width == 336 && z.height > 400 && z.height < 680 && p?.canBecomeKey == true, "\(z)")
                p?.close(); p?.close(); check("the menu closes once", gone == 1, "\(gone)"); p = nil; NSStatusBar.system.removeStatusItem(bar)
            }
            Lang.use("en")
        }
        // Heroes
        check("six heroes", Style.builtins.filter { $0.power != .none }.count == 6)
        let old = #"{"pattern":1,"name":"Old","accent":"E5B437","accessory":"collar","fluff":1,"outline":"FAFAF7","ears":1,"word":"MEOW!","head":1,"emoji":"🐸","pupil":"15181C","eye":"F2D24B","accessoryColor":"D8392F","animal":"cat","eyeSize":1,"outlineWidth":1,"fur2":"59626F","pupilSize":0.8,"inner":"C8A3A6","nose":true,"chub":1,"tail":1,"id":"OLD","fur":"8E97A3"}"#
        check("styles saved before heroes still open", (try? JSONDecoder().decode(Style.self, from: Data(old.utf8)))?.power == Power.none)
        let pug = Style.builtins.first { $0.id == "pug" }!
        check("a pug keeps its face when saved", pug.flat == true && (try? JSONDecoder().decode(Style.self, from: JSONEncoder().encode(pug))) == pug)
        let bulldog = Style.builtins.first { $0.id == "bulldog" }!
        func drawn(_ x: Style) -> Float { buildRig(Animator().pose, style: x, heading: -1.57, eyes: .open, spinner: -1, time: 0).u.p3.w }
        check("a bulldog keeps its jaw when saved, and a pug has none", bulldog.isPug && (try? JSONDecoder().decode(Style.self, from: JSONEncoder().encode(bulldog))) == bulldog && drawn(bulldog) == 3 && drawn(pug) == 2)
        let folded = Style.builtins.first { $0.id == "foldedpug" }!
        check("a pug with folds keeps them when saved, and has a shader of its own", folded.isFolded && (try? JSONDecoder().decode(Style.self, from: JSONEncoder().encode(folded))) == folded && drawn(folded) == 4 && !pug.isFolded && !bulldog.isFolded)
        let words = Lang.english?.texts ?? [:]
        check("the old pug is called Puppy, and the old puppy Pointer", words["style.foldedpug"] == "Pug" && words["style.pug"] == "Puppy" && words["style.puppy"] == "Pointer" && folded.name == "Pug" && pug.name == "Puppy")
        // Its parts come with a number and a layer, and what it wears with a layer only.
        var right = true, capped = true, hat = folded; hat.accessory = .santa
        let places: [Part: ClosedRange<Int>] = [.body: 0...0, .neck: 0...0, .foreleg: 1...4, .forelow: 1...4, .hindleg: 1...4, .hindlow: 1...4, .paw: 1...4, .head: 5...5, .ear: 6...7, .tail: 8...8, .muzzle: 9...9]
        for act in Act.allCases { for k in 0..<24 {
            let a = Animator(); a.play(act); a.seek(0.6)
            let p = buildRig(a.pose, style: hat, heading: Float(k) * .pi / 12, eyes: a.eyes, spinner: -1, time: 0.6).prims
            for q in p {
                guard let part = Part(rawValue: q.info.x) else { right = false; continue }
                if let place = places[part] { if !place.contains(Int(q.info.w)) { right = false } } else if part == .eye || part == .nose || part == .line { right = false }
            }
            let high = p.first { $0.info.x == Part.head.rawValue }!.info.w, skull: Float = (high - floor(high)) * 64 - 20
            for q in p where q.info.x == Part.white.rawValue && q.info.w <= skull { capped = false }
        } }
        check("every part of a pug with folds has its number", right); check("and its Santa hat is on its head", capped)
        func tongue(_ act: Act, _ t: Float) -> Bool { let a = Animator(); a.play(act); a.seek(t); return buildRig(a.pose, style: pug, heading: -1.57, eyes: a.eyes, spinner: -1, time: t).prims.contains { $0.info.x == Part.tongue.rawValue } }
        check("a pug's tongue comes out now and then, not always", !tongue(.idle, 1) && !tongue(.run, 1) && !tongue(.sleep, 2) && tongue(.meow, 0.3) && tongue(.purr, 0.5))
        // When nothing happens it drools three quarters of the way to the ground, pulls that back in, and then pants with its whole body.
        for (dog, act) in [(pug, Act.idle), (pug, .sit), (folded, .idle), (folded, .sit), (bulldog, .idle), (bulldog, .sit)] {
            let a = Animator(); a.play(act)
            var threads = 0, loose = 0, far: Float = 0, gap: Float = 99, low: Float = 99, short: Float = 99, long: Float = 0, thin: Float = 99, wide: Float = 0
            for i in 0..<660 {
                a.step(1 / 60); far = max(far, a.pose.drool)
                let p = buildRig(a.pose, style: dog, heading: -1.57, eyes: a.eyes, spinner: -1, time: a.time).prims
                threads = max(threads, p.filter { $0.info.x == Part.drool.rawValue }.count / 2)
                for q in p where q.info.x == Part.drool.rawValue { gap = min(gap, q.b.y - q.sh.w - 1 - q.b.w) }        // from the drop down to the ground
                let drops = p.filter { $0.info.x == Part.slobber.rawValue }
                if drops.count > 4 { loose += 1 }
                for q in drops { low = min(low, q.b.y - q.sh.w - 1) }
                guard i > 480, i < 580 else { continue }
                var out: Float = 0
                for q in p where q.info.x == Part.tongue.rawValue { out = q.a.y - q.b.y }
                short = min(short, out); long = max(long, out)
                for q in p where q.info.x == Part.body.rawValue { thin = min(thin, q.b.w); wide = max(wide, q.b.w) }
            }
            check("a \(dog.id) drools while it can \(act.rawValue), and stays well above the floor", threads == (dog.bull == true ? 3 : 1) && far > 0.95 && gap > 10 && gap < (dog.bull == true ? 30 : 16) && a.pose.drool < 0.01, "\(far) \(gap)")
            if dog.bull == true { check("now and then a drop lets go, and falls to the floor", loose > 10 && loose < 80 && low > 0 && low < 6, "\(loose) \(low)") }
            check("and then it pants", short > 0 && long - short > 2 && wide > thin * 1.05, "\(short) \(long)")
        }
        f = fresh(); _ = run(2.7, f) { _, _ in at(500, 500) }
        let wet = f.anim.pose.drool > 0.8, puppy = Style.builtins.first { $0.id == "puppy" }!
        let dry = buildRig(f.anim.pose, style: puppy, heading: -1.57, eyes: f.anim.eyes, spinner: -1, time: 0).prims
        check("only a pug drools", !dry.contains { $0.info.x == Part.drool.rawValue || $0.info.x == Part.tongue.rawValue })
        _ = run(0.2, f) { _, _ in at(560, 500) }
        check("the drool is gone when the mouse moves", wet && f.anim.pose.drool < 0.02, "\(f.anim.pose.drool)")
        var spilt = 0
        for act in [Act.walk, .run, .play, .sleep, .drag] { let a = Animator(); a.play(act); for _ in 0..<900 { a.step(1 / 60); if a.pose.drool > 0 { spilt += 1 } } }
        check("no drool on the go", spilt == 0, "\(spilt)")
        // A bulldog's jowls hang beside its chin, which is the round bottom of its head. They stay behind when the head moves, swing back when it stops, and come to rest. A pug has none.
        func lowest(_ who: Style, _ p: Pose, _ part: Part) -> Float {
            var y: Float = 999
            for q in buildRig(p, style: who, heading: -1.57, eyes: .open, spinner: -1, time: 0).prims where q.info.x == part.rawValue { y = min(y, q.b.y - q.b.w) }
            return y
        }
        let calmly = Animator(); calmly.play(.sit); calmly.seek(0.6)
        let flaps = lowest(bulldog, calmly.pose, .jowl), lips = lowest(bulldog, calmly.pose, .muzzle)
        check("a bulldog's jowls hang down from its lips", flaps < lips - 5 && lowest(pug, calmly.pose, .jowl) == 999, "\(flaps) \(lips)")
        let bottom = lowest(bulldog, calmly.pose, .head)
        check("its chin is the bottom of its head, not a part of its own", bottom < flaps - 4, "\(bottom) \(flaps)")
        let wetly = Animator(); wetly.play(.sit); wetly.seek(4.4)
        for h in [Float(-1.57), -0.8, -2.35] {
            let p = buildRig(wetly.pose, style: bulldog, heading: h, eyes: .closed, spinner: -1, time: 4.4).prims
            let cheeks = p.filter { $0.info.x == Part.jowl.rawValue }, drops = p.filter { $0.info.x == Part.drool.rawValue }
            guard cheeks.count == 4, drops.count == 6 else { check("its drool hangs from under both jowls, not from the middle", false, "\(cheeks.count) \(drops.count)"); continue }
            func under(_ end: Int, _ top: Int) -> Bool {
                let jowl = cheeks[end].b, start = drops[top].a
                let off: Float = simd_length(V2(jowl.x - start.x, jowl.y - start.y)) / jowl.w                 // 1 = on the edge of the jowl
                return off > 0.75 && off < 1.05 && start.y < jowl.y
            }
            let apart: Float = abs(drops[0].a.x - drops[2].a.x), pair: Float = abs(drops[2].a.x - drops[4].a.x)
            let hung = under(1, 0) && under(3, 2) && under(3, 4)
            check("its drool hangs from under both jowls, not from the middle", hung && pair > 3 && apart > 10, "\(h) \(apart)")
        }
        let face = buildRig(calmly.pose, style: bulldog, heading: -1.57, eyes: .open, spinner: -1, time: 0).prims, skull = face.filter { $0.info.x == Part.head.rawValue }
        let whole = face.filter { $0.info.x == Part.jowl.rawValue }.allSatisfy { j in skull.contains { $0.a == j.a && $0.b == j.b } }
        check("its jowls are a part of its head, with one outline", whole)
        func slobber(_ who: Style, _ h: Float) -> Int { buildRig(calmly.pose, style: who, heading: h, eyes: .open, spinner: -1, time: 0).prims.filter { $0.info.x == Part.slobber.rawValue || $0.info.x == Part.drool.rawValue }.count }
        check("its jowls are always wet, with five short drops, but not seen from behind, and a pug's face is dry", slobber(bulldog, -1.57) == 10 && slobber(bulldog, 1.57) == 0 && slobber(pug, -1.57) == 0, "\(slobber(bulldog, -1.57))")
        func open(_ who: Style, _ eyes: EyeMode) -> Float { buildRig(calmly.pose, style: who, heading: -1.57, eyes: eyes, spinner: -1, time: 0).u.p2.x }
        check("it grins, but not in its sleep, and a pug doesn't", open(bulldog, .open) > 0.5 && open(bulldog, .closed) < 0.1 && open(pug, .open) < 0.1)
        f = fresh(); _ = run(3, f) { _, _ in at(500, 500) }
        let quiet = simd_length(f.anim.pose.jowlL)
        var late = 0, trailing: Float = 0, back: Float = 0, farthest: Float = 0, before = f.anim.heading
        _ = run(0.25, f) { t, _ in
            let turned = wrapAngle(f.anim.heading - before), side = f.anim.pose.jowlL.y
            before = f.anim.heading
            if abs(turned) > 0.02, turned * side < 0 { late += 1 }
            trailing = max(trailing, simd_length(f.anim.pose.jowlL))
            return at(500 + 1600 * t, 500)
        }
        _ = run(1.2, f) { _, _ in back = max(back, simd_length(f.anim.pose.jowlL - f.anim.pose.jowlR)); return at(900, 500) }
        _ = run(3, f) { _, _ in at(900, 500) }
        check("the jowls stay behind when it turns, and wobble", quiet < 0.6 && late > 3 && trailing > 1.5 && back > 0.3, "\(quiet) \(late) \(trailing) \(back)")
        check("and come to rest", simd_length(f.anim.pose.jowlL) < 0.6, "\(simd_length(f.anim.pose.jowlL))")
        f = fresh()
        _ = run(20, f) { t, _ in
            farthest = max(farthest, max(simd_length(f.anim.pose.jowlL), simd_length(f.anim.pose.jowlR)))
            let x: Double = 500 + 380 * sin(t * 9) * cos(t * 1.7), y: Double = 500 + 300 * sin(t * 5)
            return at(x, y)
        }
        check("but never fly off", farthest > 3 && farthest < 9.01, "\(farthest)")
        // A pug is painted shape by shape, so what it wears must never end up in the same layer as the pug.
        func kind(_ part: Float) -> Float { if part == Part.jowl.rawValue { return Part.muzzle.rawValue }; if part == Part.slobber.rawValue { return Part.drool.rawValue }; if part <= 1 { return 0 }; return part >= 3 && part <= 7 ? 3 : part }
        func sort(_ i: SIMD4<Float>) -> Float { (i.x == Part.acc.rawValue || i.x == Part.white.rawValue) && i.y > 0 ? 99 : Float(kind(i.x)) }      // the red and the white of a Santa hat are one thing
        var mixed = 0
        let scenes: [(Act, Float, Plaything)] = [(.sit, 0.6, .yarn), (.sit, 4.4, .yarn), (.walk, 0.6, .yarn), (.roll, 0.6, .yarn), (.play, 2, .juice), (.play, 2, .bored)]
        let wearers: [(Style, Accessory)] = Accessory.allCases.map { (pug, $0) } + Accessory.allCases.map { (bulldog, $0) }
        for (dog, w) in wearers {
            for (act, sec, toy) in scenes {
                for k in 0..<16 {
                    var worn = dog; worn.accessory = w; let a = Animator(); a.toys = toy; a.play(act); a.seek(sec)
                    let p = buildRig(a.pose, style: worn, heading: Float(k) * .pi / 8, eyes: a.eyes, spinner: -1, time: sec).prims
                    for i in 1..<p.count { let was = p[i - 1].info, now = p[i].info; if now.w < was.w || (now.w == was.w && sort(now) != sort(was)) { mixed += 1 } }
                }
            }
        }
        check("a pug's shapes are painted one at a time", mixed == 0, "\(mixed)")
        // Glasses and hats fit everybody, and dark glasses hide the eyes.
        func dressed(_ who: Style, _ w: Accessory) -> RigFrame { var c = who; c.accessory = w; let a = Animator(); a.play(.sit); a.seek(0.6); return buildRig(a.pose, style: c, heading: -1.57, eyes: a.eyes, spinner: -1, time: 0.6) }
        func has(_ r: RigFrame, _ part: Part) -> Bool { r.prims.contains { $0.info.x == part.rawValue } }
        var bare = 0, blind = 0
        for s in Style.builtins where s.animal != .picture && !s.isHuman {
            let clear = dressed(s, .glasses), dark = dressed(s, .sunglasses), party = dressed(s, .birthday)
            if !has(clear, .glass) || !has(dark, .glass) || !has(party, .hat) { bare += 1 }
            if clear.u.headU.w != 0 || dark.u.headU.w != 1 { blind += 1 }
        }
        check("everybody can wear glasses and a party hat", bare == 0, "\(bare)")
        check("only dark glasses hide the eyes", blind == 0 && !has(dressed(pug, .sunglasses), .eye) && has(dressed(pug, .glasses), .eye), "\(blind)")
        // The nose is in front of all glasses, and a snout is in front of dark ones. On a pug the layers say so, and on the others the glasses know where the snout is.
        let ways: [Float] = [-2.35, -1.57, -0.8]
        func layers(_ r: RigFrame, _ part: Part) -> [Float] { r.prims.filter { $0.info.x == part.rawValue }.map { $0.info.w } }
        func seen(_ who: Style, _ w: Accessory, _ act: Act, _ sec: Float, _ heading: Float) -> RigFrame {
            var c = who; c.accessory = w; let a = Animator(); a.toys = .juice; a.heading = heading; a.play(act); a.seek(sec)
            return buildRig(a.pose, style: c, heading: heading, eyes: a.eyes, spinner: -1, time: sec)
        }
        var tucked = true, alone = true
        func cloth(_ q: Prim) -> Bool { q.info.x == Part.acc.rawValue || q.info.x == Part.white.rawValue }
        for x in Style.builtins where x.isPug && !x.isFolded {
            let r = seen(x, .santa, .sit, 0.6, -1.57), hat = r.prims.filter(cloth), high: Float = hat.map { $0.info.w }.max() ?? 99, low: Float = hat.map { $0.info.w }.min() ?? -99
            tucked = tucked && hat.count > 10 && hat.allSatisfy { $0.info.y > 0 } && high < layers(r, .ear).min()! && low > layers(r, .head).min()!
            for act in Act.allCases { for k in 0..<24 {
                let r = seen(x, .santa, act, 0.6, Float(k) * .pi / 12), worn = Set(r.prims.filter { cloth($0) && $0.info.y > 0 }.map { $0.info.w })
                for q in r.prims where !cloth(q) { for w in worn where abs(w - q.info.w) < 0.03 { alone = false } }
            } }
        }
        check("the Santa hat of a pug and a bulldog is soft, on the head and under the ears", tucked); check("and never melts into another part", alone)
        check("no line of ink on the big bow of a pug and a bulldog", Style.builtins.filter { $0.isPug }.allSatisfy { x in
            let a = Animator(); a.toys = .bored; a.play(.play); a.seek(2); var tied = a.pose; tied.ribbon = 1; var plain = tied; plain.ribbon = 0
            func lines(_ p: Pose) -> Int { buildRig(p, style: x, heading: -1.57, eyes: a.eyes, spinner: -1, time: 2).prims.filter { $0.info.x == Part.line.rawValue }.count }
            return lines(tied) == lines(plain)
        })
        var covered = 0, lost = 0
        for h in ways {
            let clear = seen(pug, .glasses, .sit, 0.6, h), dark = seen(pug, .sunglasses, .sit, 0.6, h), snout = layers(dark, .muzzle)
            if layers(clear, .glass).max()! >= layers(clear, .nose).min()! { covered += 1 }
            if layers(dark, .glass).max()! >= snout.min()! || snout.max()! >= layers(dark, .nose).min()! { covered += 1 }
        }
        for s in Style.builtins where s.animal != .picture && !s.isPug && !s.isHuman {
            let long = s.animal == .fox || s.animal == .dog || s.animal == .bear, lenses = layers(seen(s, .sunglasses, .sit, 0.6, -1.57), .glass)
            if long != lenses.allSatisfy({ $0 > 0 }) { lost += 1 }
        }
        check("a pug's nose is in front of its glasses", covered == 0, "\(covered)")
        check("other snouts are in front of sunglasses", lost == 0, "\(lost)")
        // The straw ends in the mouth while somebody drinks. When the glass is down, it leans on the rim.
        func gap(_ who: Style, _ sec: Float, _ heading: Float) -> Float {
            let r = seen(who, .none, .play, sec, heading), c: Float = cos(r.lean), n: Float = sin(r.lean)
            let x: Float = r.cup.x + r.tip.x * c - r.tip.y * n - r.mouth.x, y: Float = r.cup.y + r.tip.x * n + r.tip.y * c - r.mouth.y
            return sqrt(x * x + y * y)
        }
        var sips: Float = 0, rests: Float = 99
        for s in Style.builtins where !s.isHuman { for h in ways { sips = max(sips, gap(s, 1.6, h)); if s.animal != .picture { rests = min(rests, gap(s, 5.6, h)) } } }
        check("the straw is in the mouth while drinking", sips < 8, "\(sips)")
        check("and out of it when the glass is down", rests > 8, "\(rests)")
        // Two games bring something to wear, and take it away again.
        for toy in [Plaything.juice, .bored] {
            var hat = pug; hat.accessory = .birthday; f = left(toy); _ = run(18, f) { _, _ in at(500, 500) }
            let juice = toy == .juice, lid = f.anim.pose.lid, during = buildRig(f.anim.pose, style: hat, heading: -1.57, eyes: f.anim.eyes, spinner: -1, time: 0)
            _ = run(1, f) { _, _ in at(560, 500) }
            let after = buildRig(f.anim.pose, style: hat, heading: -1.57, eyes: f.anim.eyes, spinner: -1, time: 0)
            let wore = has(during, juice ? .glass : .ribbon) && has(during, .hat) == juice && (lid > 0.3) != juice
            let tidy = !has(after, .glass) && !has(after, .ribbon) && has(after, .hat) && f.anim.pose.lid < 0.02
            check("\(toy.rawValue) dresses up and tidies up", wore && tidy, "\(lid) \(f.anim.pose.lid)")
        }
        people { n, b, note in check(n, b, note) }
        for s in Style.builtins {
            let p = Powers(), hero = s.power != .none; f = fresh(); var most = 0, slow = 0.0
            func go(_ secs: Double, _ g: (Double, Int) -> MouseSample) { for i in 0..<Int(secs * 60) { f.step(1 / 60, g(Double(i) / 60, i)); let t = CACurrentMediaTime(); p.step(1 / 60, s.power, style: s, feet: f.pos, k: 0.72, act: f.anim.act, cue: f.cue, paw: f.pos); most = max(most, p.sparks(s, k: 0.72).count); slow = max(slow, CACurrentMediaTime() - t) } }
            go(3) { t, _ in at(500 + 700 * sin(t * 4), 500 + 300 * cos(t * 5)) }; let trail = most
            most = 0; go(3) { _, _ in at(500, 500) }; most = 0; go(0.4) { _, i in var m = at(500, 500); m.leftClicks = i == 2 ? 1 : 0; return m }
            check("\(s.name): trail and tap", hero ? trail > 15 && most > 3 : trail == 0 && most == 0, "trail \(trail), tap \(most), slowest \(String(format: "%.2f", slow * 1000)) ms")
            go(45) { _, _ in at(500, 500) }; check("\(s.name): nothing left while asleep", p.empty)
            _ = trail
        }
        return ok
    }

    /// People are no pets: they fly on a ring of fire, have a face and hands, and games of their own.
    private static func people(_ say: (String, Bool, String) -> Void) {
        func check(_ n: String, _ b: Bool, _ note: String = "") { say(n, b, note) }
        let nezha = Style.builtins.first { $0.id == "nezha" }!, midnight = Style.builtins[0], games = Plaything.of(nezha)
        func at(_ x: Double, _ y: Double) -> MouseSample { var m = MouseSample(); m.p = CGPoint(x: x, y: y); return m }
        @discardableResult func go(_ secs: Double, _ f: Follower, _ g: (Double, Int) -> MouseSample) -> Set<Act> { var s = Set<Act>(); for i in 0..<Int(secs * 60) { f.step(1 / 60, g(Double(i) / 60, i)); s.insert(f.anim.act) }; return s }
        func flying() -> Follower { let f = Follower(); f.size = 0.72; f.anim.person = true; f.anim.suits = games; f.toy = .none; f.jump(to: CGPoint(x: 500, y: 500)); go(1.5, f) { _, _ in at(500, 500) }; return f }
        func flyer(_ heading: Float) -> Animator { let a = Animator(); a.person = true; a.suits = games; a.heading = heading; return a }
        func seen(_ a: Animator, _ who: Style, _ heading: Float) -> RigFrame { Person.build(a.pose, a.mood, style: who, heading: heading, time: a.time, prop: a.prop) }
        func posed(_ act: Act, _ sec: Float, _ heading: Float, _ toy: Plaything = .shuttlecock, _ wears: Accessory = .none, _ fun: Fun = .none) -> RigFrame {
            var c = nezha; c.accessory = wears
            let a = flyer(heading); a.toys = toy; a.play(act); a.seek(sec)
            if fun != .none { a.fun = fun; for i in 0..<90 { a.funTime = Float(i) / 60; a.step(1 / 60) } }
            return seen(a, c, heading)
        }
        check("people have their own games, and pets don't get them", games == [.shuttlecock, .spear, .club, .pig, .soup, .opera, .pee, .juice, .bored] && Animal.allCases.allSatisfy { $0 == .person || Set(Plaything.of($0)).isDisjoint(with: [.shuttlecock, .spear, .pig]) } && Plaything.yarn.fit(games) == .shuttlecock)
        if ProcessInfo.processInfo.environment["PETCURSOR_DIR"] != nil {
            let l = Model(), had = l.selected; l.selected = "midnight"; l.pastime = .mouse; l.selected = "nezha"; let own = l.pastime == .shuttlecock; l.pastime = .bored; l.selected = "midnight"; let kept = l.pastime == .mouse
            let m = Model(); m.selected = "nezha"; check("and what you choose for them leaves the pets' toy alone", own && kept && m.pastime == .bored && m.toy == .mouse); m.toy = .yarn; m.game = .shuttlecock; m.selected = had
        }
        var dyed = nezha; dyed.vest = "112233"; let again = try? JSONDecoder().decode(Style.self, from: JSONEncoder().encode(dyed))
        check("his clothes survive saving", again == dyed && again?.vest == "112233" && again?.isHuman == true && nezha.top == nil)
        check("he giggles where a pet purrs", nezha.word == "HELLO!" && Sounds.name(.purr, .person) == "voice-person" && Sounds.name(.meow, .person) == "voice-person" && Sounds.name(.purr, .cat) == "purr" && Sounds.name(.meow, .cat) == "voice-cat")
        for (n, x, y) in [("right", 900.0, 500.0), ("left", 100, 500), ("up", 500, 900), ("down", 500, 100)] {
            let f = flying(), r = go(0.6, f) { _, _ in at(x, y) }; check("flies \(n) and catches up", r.contains(.run) && hypot(f.pos.x - x, f.pos.y - y) < 45, "gap \(Int(f.gap))")
            go(2, f) { _, _ in at(x, y) }; check("then he shows his face", seen(f.anim, nezha, f.anim.heading).look.headF.z > 0.8, "\(f.anim.heading)")
        }
        var f = flying(), reach: Float = 0, height: Float = 999
        go(20, f) { t, i in
            let x: Double = 500 + 380 * sin(t * 3.1) * cos(t * 1.7), y: Double = 500 + 300 * sin(t * 2.3); var m = at(x, y); m.leftClicks = i % 47 == 0 ? 1 : 0; m.scroll = i % 200 < 30 ? 6 : 0
            let p = f.anim.pose, neck = simd_length(p.head - p.chest), back = simd_length(p.chest - p.hip) + 10, arms = max(simd_length(p.fl - p.chest), simd_length(p.fr - p.chest)), legs = max(simd_length(p.hl - p.hip), simd_length(p.hr - p.hip))
            reach = max(reach, neck, back, max(arms, legs)); height = min(height, neck); if (reach + f.anim.mood.open + f.anim.mood.fire).isNaN { reach = 999 }; return m
        }
        check("a person holds together as well", reach < 46 && height > 22, "\(reach) \(height)")
        f = flying(); for _ in 0..<40 { var m = at(900, 500); m.leftClicks = 1; f.step(0.5, m) }
        check("and survives a slow computer", simd_length(f.anim.pose.head) < 95 && abs(f.anim.mood.open) < 2)
        for act in [Act.leftPaw, .rightPaw, .bothPaws] { for h in [Float(-2), -1.14] {
            let a = flyer(h); a.play(act); for _ in 0..<13 { a.step(1 / 60) }
            let hand = seen(a, nezha, h).paw - originU, dot = projectGround(cos(h) * 33, sin(h) * 33), off = hypot(hand.x - Float(dot.x), hand.y - Float(dot.y)); check("punches the pointer: \(act.rawValue) at \(h)", off < 13, "\(off)")
        } }
        // Nobody is asked to be funny while there is work to do.
        let a = flyer(-2), all = Fun.of(nezha); var shown: [Fun] = [], calm: Float = 99, faults = 0
        for i in 0..<60 * 90 { a.step(1 / 60); if a.fun != .none, shown.last != a.fun { shown.append(a.fun) }; if shown.isEmpty { calm = Float(i) / 60 } }
        a.play(.run); for _ in 0..<300 { a.step(1 / 60); if a.fun != .none { faults += 1 } }
        check("makes one funny face after the other while nothing happens, and none on the go", Array(shown.prefix(all.count)) == all && calm > 2 && faults == 0, "\(shown)")
        let cat = Animator(); cat.heading = -2; for _ in 0..<1200 { cat.step(1 / 60) }; check("pets don't", cat.fun == .none)
        let single = Animator(); single.person = true; single.show(.heart); var others = false, repeats = 0, earlier = Fun.none
        for _ in 0..<1200 { single.step(1 / 60); if single.fun != .none && single.fun != .heart { others = true }; if single.fun != earlier && single.fun == .heart { repeats += 1 }; earlier = single.fun }
        single.play(.idle, restart: true); check("an idle action that somebody wants to see repeats, until something else is chosen", !others && repeats >= 4 && single.only == .none, "\(repeats)")
        let show = Animator(); show.person = true; var asked: [Fun] = []; for _ in all { show.play(.idle, restart: true); show.step(1 / 60); asked.append(show.fun) }; check("asking for one shows the next one right away", asked == all, "\(asked)")
        // A pet shows its own idle actions when somebody asks, one at a time.
        for who in Style.builtins where !who.isHuman && !Fun.of(who).isEmpty {
            let b = Animator(), does = Fun.of(who); b.heading = -2; var odd = ""
            for f in does {
                b.show(f); var wet: Float = 0, puffs: Float = 0, ear: Float = 0, lids: Float = 1, turns = 0, was = false
                for i in 0..<60 * 13 {
                    b.step(1 / 60); if i == 30 { wet = 0; puffs = 0; ear = 0; lids = 1 }       // the one before has faded by now
                    wet = max(wet, b.pose.drool); puffs = max(puffs, b.pose.pant); ear = max(ear, b.pose.earBack); lids = min(lids, b.pose.eyeOpen)
                    if b.fun == f && !was { turns += 1 }; was = b.fun == f
                }
                let right = [(wet > 0.9) == (f == .drool), (puffs > 0.9) == (f == .pant), (ear > 0.2) == (f == .ears), (lids < 0.3) == (f == .blink)]
                if turns < 2 || right.contains(false) { odd += "\(f) \(turns) \(wet) \(puffs) \(ear) \(lids); " }
            }
            b.play(.idle, restart: true); var later: Float = 0; for _ in 0..<300 { b.step(1 / 60); later = max(later, b.pose.drool) }
            check("\(who.id) shows each idle action on its own, and then goes on as always", odd.isEmpty && later > 0.9 && b.fun == .none && does.contains(.drool) == who.isPug, odd)
        }
        // A whole pot of soup: the pot is in his hands while he drinks, his stomach gets round, and later it is gone again.
        let bronze = NSColorCache.rgba("94805A")
        for pan: Float in [-2, -1.14] {
            let who = flyer(pan); who.toys = .soup; who.play(.play); var before: Float = 0, round: Float = 0, after: Float = 9, loose: Float = 0, bare: Float = 99
            for _ in 0..<597 {
                who.step(1 / 60); let u: Float = who.t, q = who.pose, r = seen(who, nezha, pan); after = who.mood.belly
                if u < 2 { before = max(before, after) }
                if u > 5 && u < 8.5 { round = max(round, after) }
                if u > 1.6 && u < 4.7 {
                    let ball = r.prims.first { $0.info.x == Stuff.paint.rawValue && $0.b.w == -1 && abs($0.sh.y - bronze.x) + abs($0.sh.z - bronze.y) < 0.01 }!, mid: V3 = Person.spot(q, nezha, pan, mix(q.fl, q.fr, 0.5))
                    loose = max(loose, hypot(ball.a.x - mid.x, ball.a.y - mid.y))
                }
                if u > 6.6 && u < 8.3 {
                    let skin = r.prims.filter { $0.info.x == Stuff.skin.rawValue && $0.b.w == -1 }.max { $0.a.w < $1.a.w }!, vest = r.prims.first { $0.info.x == Stuff.vest.rawValue }!
                    let wide: Float = simd_length(V3(vest.up.x, vest.up.y, vest.up.z)), tummy: Float = simd_length(V3(skin.up.x, skin.up.y, skin.up.z)); bare = min(bare, wide - tummy)
                }
            }
            check("he holds the pot with both hands while he drinks, at \(pan)", loose < 6, "\(loose)"); check("his stomach gets round, and is flat again when the next pot comes", before < 0.05 && round > 0.95 && after < 0.06, "\(before) \(round) \(after)"); check("and his vest still goes around it", bare > 2, "\(bare)")
        }
        let eater = flying(); eater.toy = .soup; var leftover: Float = -1, meals = 0, ate = false
        for _ in 0..<60 * 78 {
            let t = eater.anim.t; eater.step(1 / 60, at(500, 500)); let now = eater.anim.act == .play
            if ate && !now { meals += 1; leftover = max(leftover, Moves.meal - fmod(t, Moves.meal)) }; ate = now
        }
        check("nobody takes the soup away before he has finished", meals > 0 && leftover < 0.15, "\(meals) \(leftover)")
        // The big club: it lands on the ground twice, rests on his shoulder behind his head, and never goes through the floor.
        var blows = 0, deep: Float = 99, landed: Float = 0, behind: Float = 99, hitting = false
        for i in 0..<588 {
            let u: Float = Float(i) / 60, c = Moves.club(u), end: V3 = c.at + c.way * (Moves.tip - 11.5 - c.slide); deep = min(deep, end.z); if c.hit >= 0 && !hitting { blows += 1 }; hitting = c.hit >= 0
            if c.hit > 0.05 && c.hit < 0.4 { landed = max(landed, end.z) }; if u < 2.4 { behind = min(behind, -end.x) }; if abs(simd_length(c.way) - 1) > 0.01 { blows = 99 }
        }
        check("the club lands on the ground twice, and rests behind his head", blows == 2 && deep > 10.5 && landed < 18 && behind > 5, "\(blows) \(deep) \(landed) \(behind)")
        // Arms that fit him: he never has to reach far, and an arm that does is neither thin nor fat. The club goes around his head, not through his face.
        func armReach(_ a: Animator) -> Float { let mid: V3 = a.pose.chest + V3(-0.3, 0, 3), out = V3(0, 8.2, 0); return max(simd_length(a.pose.fl - mid - out), simd_length(a.pose.fr - mid + out)) }
        func arms(_ a: Animator) -> (thin: Float, fat: Float) {
            let all = seen(a, nezha, -2).prims; var thin: Float = 9, fat: Float = 0
            for i in 0..<all.count - 1 {
                let q = all[i], n = all[i + 1], skin = Stuff.skin.rawValue; guard q.info.x == skin, n.info.x == skin, q.b.w > 0, n.a.w == q.b.w, q.a.w / q.b.w > 1.2, q.a.w / q.b.w < 1.23 else { continue }
                let upper = V3(q.a.x - q.b.x, q.a.y - q.b.y, q.a.z - q.b.z), lower = V3(n.a.x - n.b.x, n.a.y - n.b.y, n.a.z - n.b.z); thin = min(thin, q.a.w / (simd_length(upper) + simd_length(lower))); fat = max(fat, q.a.w / 3.4)
            }
            return (thin, fat)
        }
        for (toy, fun, sec) in [(Plaything.soup, Fun.none, Float(9.9)), (.club, .none, 9.7), (.none, .shy, 3.8)] {
            let a = flyer(-2); if fun == .none { a.toys = toy; a.play(.play) } else { a.show(fun) }
            var far: Float = 0, thin: Float = 9, fat: Float = 0, face: Float = 99
            for _ in 0..<Int(60 * sec) {
                a.step(1 / 60); far = max(far, armReach(a)); let arm = arms(a); thin = min(thin, arm.thin); fat = max(fat, arm.fat); if toy != .club { continue }
                let c = Moves.club(a.t)
                for i in 0..<23 { let d: Float = 14 + 2 * Float(i), near: V3 = a.pose.fr + c.way * (d - c.slide) - a.pose.head, thick: Float = d < 46 ? 4 + 8 * clamp01((d - 26) / 20) : 12; if near.x > 8 { face = min(face, simd_length(near) - 20 - thick) } }
            }
            check("his arms fit his body: \(fun == .none ? "\(toy)" : "\(fun)")", far < 45 && thin > 0.085 && fat < 1.25, "\(far) \(thin) \(fat)"); if toy == .club { check("and the club never goes through his face", face > -2, "\(face)") }
        }
        // His kung fu: one whirl, without a jump, always on a foot, and back to where he stood. It is for when somebody is away, and no idle action.
        for h: Float in [-2, -1.14] {
            let op = flyer(h); op.toys = .opera; op.play(.play); var was: Float = 0, jump: Float = 0, sum: Float = 0, high: Float = 0, reach: Float = 0, low: Float = 99, top: Float = 0
            for _ in 0..<558 {
                op.step(1 / 60); let by = wrapAngle(op.spin - was); was = op.spin; jump = max(jump, abs(by)); sum += by
                let q = op.pose; high = max(high, min(q.hl.z, q.hr.z)); low = min(low, q.hip.z); top = max(top, max(q.fl.z, q.fr.z))
                reach = max(reach, max(max(simd_length(q.fl - q.chest), simd_length(q.fr - q.chest)), max(simd_length(q.hl - q.hip), simd_length(q.hr - q.hip))))
            }
            let once = abs(sum - 2 * .pi) < 0.05 && jump < 0.25 && abs(wrapAngle(op.spin)) < 0.02
            check("kung fu: one whirl, always on a foot, high and low at \(h)", once && high < 6 && reach < 46 && low < 15.5 && top > 50, "\(sum) \(jump) \(high) \(reach) \(low) \(top)")
        }
        let actor = flying(); actor.toy = .opera; var cutShort: Float = -1, showsSeen = 0, on = false
        for _ in 0..<60 * 78 {
            let t = actor.anim.t; actor.step(1 / 60, at(500, 500)); let now = actor.anim.act == .play
            if on && !now { showsSeen += 1; cutShort = max(cutShort, Moves.stage - fmod(t, Moves.stage)) }; on = now
        }
        check("he shows his kung fu while you are away, and always to the end", showsSeen > 0 && cutShort < 0.15 && !Fun.of(nezha).contains { "\($0)" == "opera" }, "\(showsSeen) \(cutShort)")
        let halted = flyer(-2); halted.toys = .opera; halted.play(.play); for _ in 0..<264 { halted.step(1 / 60) }
        var turnedTo = halted.spin, snapBack: Float = 0; let gone = abs(turnedTo); halted.play(.walk)
        for _ in 0..<90 { halted.step(1 / 60); snapBack = max(snapBack, abs(wrapAngle(halted.spin - turnedTo))); turnedTo = halted.spin }
        check("and turns back smoothly when he is stopped halfway", gone > 1.5 && snapBack < 0.6 && abs(halted.spin) < 0.01, "\(gone) \(snapBack)")
        check("a picture has no idle actions", Style.builtins.filter { $0.animal == .picture }.allSatisfy { Fun.of($0).isEmpty })
        // His games
        let around = flyer(-2); around.toys = .shuttlecock; around.play(.play); var close: Float = 99
        for _ in 0..<1110 { around.step(1 / 60); let k = Moves.kick(around.t); for i in 0..<5 { let part: V3 = k.at + k.up * (4 * Float(i)); close = min(close, simd_length(part - around.pose.head)) } }
        check("the shuttlecock flies around his head, not through his cheeks", close > 24.5, "\(close)")
        var jump: Float = 0, miss: Float = 0, body: Float = 0, kicks = 0, was = Moves.kick(0).at
        for i in 1..<2400 { let now = Moves.kick(Float(i) / 120).at; jump = max(jump, simd_length(now - was)); was = now }
        let b = flyer(-2); b.toys = .shuttlecock; b.play(.play)
        for _ in 0..<60 * 19 {
            b.step(1 / 60); let p = b.pose, u = fmod(b.t, 9.2); body = max(body, simd_length(p.head), max(simd_length(p.fl), simd_length(p.hl)))
            for k in 1..<6 where u >= Float(k) * 0.92 && u < Float(k) * 0.92 + 1 / 60 { miss = max(miss, simd_length(Moves.kick(b.t).at - (k % 2 == 0 ? p.hr : p.hl))); kicks += 1 }
        }
        check("the shuttlecock flies smoothly", jump < 5 && body < 110, "\(jump) \(body)"); check("and meets his foot", kicks >= 9 && miss < 12, "\(kicks) kicks, \(miss)")
        func sip(_ sec: Float, _ h: Float) -> Float { let r = posed(.play, sec, h, .juice); return hypot(r.tip.x - r.mouth.x, r.tip.y - r.mouth.y) }
        let fronts: [Float] = [-2, -1.57, -1.14], drinking = fronts.map { sip(1.6, $0) }.max()!, resting = fronts.map { sip(5.6, $0) }.min()!
        check("he drinks through the straw, and then puts the glass down", drinking < 3 && resting > 5, "\(drinking) \(resting)")
        let dull = posed(.play, 2, -2, .bored).look.lids
        check("when he is bored, straight and heavy lids cut his eyes in half", dull.x > 0.2 && dull.x < 0.4 && abs(dull.w) < 0.1 && posed(.play, 2, -2, .shuttlecock).look.lids.x > 0.7, "\(dull.x) \(dull.w)")
        func still(_ act: Act, _ sec: Float, _ toy: Plaything = .shuttlecock) -> Animator { let a = flyer(-2); a.toys = toy; a.play(act); a.seek(sec); return a }
        let d = still(.play, 2, .bored); check("and he lies flat on his side with a blade of grass between his lips", hypot(d.pose.head.x - d.pose.hip.x, d.pose.head.y - d.pose.hip.y) > 35 && abs(d.pose.chest.z - d.pose.hip.z) < 3 && d.pose.head.z < 40 && d.mood.stalk == 1)
        var away: Float = 0, apart: Float = 99, pushes = 0
        for i in 0..<60 {
            let a = still(.run, Float(i) / 30), r = Person.build(a.pose, a.mood, style: nezha, heading: -2, time: Float(i) / 30).look
            apart = min(apart, hypot(r.ring.x - r.wheel.x, r.ring.y - r.wheel.y)); away = max(away, abs(a.pose.hl.x - a.pose.hr.x)); if min(a.pose.hl.x, a.pose.hr.x) < -10 { pushes += 1 }
        }
        let rest = posed(.walk, 0.3, -1.57).look
        check("a wheel burns under each foot", rest.ring.w > 0.5 && rest.wheel.w > 0.5 && rest.ring.z == 0 && abs(rest.ring.x - rest.wheel.x) > 10 && apart > 5, "\(apart)"); check("and he skates on them, one leg after the other", away > 20 && pushes > 10, "\(away) \(pushes)")
        func isWheel(_ q: Prim) -> Bool { q.info.x == Stuff.gold.rawValue && q.info.y == 1 }
        func isOff(_ a: Act, _ x: Plaything = .shuttlecock) -> Bool { let r = posed(a, 2, -2, x); return r.look.ring.w == 0 && r.look.wheel.w == 0 && !r.prims.contains(where: isWheel) }
        func isBehind(_ x: Act, _ h: Float) -> Bool {
            var near: Float = -999, far: Float = 999
            for q in posed(x, 1.2, h).prims { if isWheel(q) { near = max(near, q.a.z + max(q.a.w, abs(q.b.z) + abs(q.up.z))) } else { far = min(far, q.b.w >= 0 ? min(q.a.z, q.b.z) : q.a.z) } }
            return near < far
        }
        let up: [Act] = [.walk, .run, .drag, .roll]; check("he has them only while he flies, and puts them away to stand, sit, wait, sleep and play", games.allSatisfy { isOff(.play, $0) } && Act.allCases.allSatisfy { isOff($0) == !up.contains($0) })
        let loud = still(.meow, 0.5).mood; check("he talks with a laugh from ear to ear, with small pointed teeth", loud.wide > 10 && loud.open > 0.7 && loud.teeth > 2.5, "\(loud.wide) \(loud.open) \(loud.teeth)")
        func face(_ f: Fun, _ sec: Float) -> Mood { let a = still(.idle, 0.1); a.fun = f; for _ in 0..<90 { a.funTime = sec; a.step(1 / 60); a.fun = f }; return a.mood }
        check("his normal face has round eyes and a crooked smile with teeth", [Act.idle, .walk, .sit].allSatisfy { let q = still($0, 0.6).mood; return q.wide > 8 && q.open > 0.1 && q.teeth == 1 && q.lidL > 0.9 && abs(q.smirk) > 0.7 })
        let glee = still(.purr, 0.6).mood
        check("he laughs with his eyes shut and a wide grin of pointed teeth", glee.lidL < 0.1 && glee.lidR < 0.1 && glee.teeth > 2.7 && glee.wide > 9 && glee.smile > 2.2, "\(glee.wide)")
        let bashful = face(.shy, 1), hello = face(.wave, 1.2)
        check("he says hello and smiles shyly with round teeth, and only the shy one stares", bashful.teeth > 3.9 && hello.teeth > 3.9 && hello.open < 0.45 && bashful.open > 0.5 && bashful.stare > 0.9 && hello.stare < 0.05 && bashful.blush > 1.4)
        for h: Float in [-2, -1.14] {
            let a = still(.idle, 0.1); a.heading = h; a.show(.shy); for _ in 0..<80 { a.step(1 / 60) }
            let hand: V3 = Person.spot(a.pose, nezha, h, h < -1.6 ? a.pose.fr : a.pose.fl), c = seen(a, nezha, h).look.headC, x: Float = hand.x - c.x, y: Float = hand.y - c.y, z: Float = hand.z - c.z
            check("he scratches his head where the hair is, at \(h)", y > 7 && y < 24 && abs(x) < 23 && z > 7, "\(x) \(y) \(z)")
        }
        let funny = face(.laugh, 1), full = face(.puff, 2.3), cool = face(.cool, 2.5), cry = face(.cry, 2)
        check("his funny laugh is the one from ear to ear, and he holds his breath with a small mouth and worried brows", funny.wide > 10 && funny.teeth > 2.5 && funny.lidL > 0.85 && full.puff > 0.8 && full.lidL > 0.85 && full.wide < 3.3 && full.cross > 0.6 && full.frownL < -0.5 && full.browL > 1.2)
        func faceSize(_ f: Fun) -> SIMD2<Float> {
            let r = posed(.idle, 0.5, -1.57, .shuttlecock, .none, f), c = r.look.headC; var size = SIMD2<Float>(0, 0)
            for q in r.prims where q.info.x == Stuff.face.rawValue && q.b.w == -1 { size.x = max(size.x, abs(q.a.x - c.x) + abs(q.up.x)); size.y = max(size.y, c.y - q.a.y + q.a.w) }
            return size
        }
        let plainFace = faceSize(.none), fullFace = faceSize(.puff)
        check("full cheeks hang lower, but are no wider than his face", fullFace.x < plainFace.x * 1.02 && fullFace.y > plainFace.y + 0.5, "\(plainFace) \(fullFace)")
        check("he cries with open eyes, and grins below the sunglasses", cry.tears > 0.8 && cry.lidL > 0.8 && cry.smile < -1.5 && cry.open > 0.6 && cool.teeth > 2.5 && cool.frownL > 0.7 && cool.lidL > 0.8)
        var turned = true, wet = 0
        for h in [Float(-2), -1.14, 0, 1, 3] {
            let a = flyer(h); a.toys = .pee; a.play(.play); a.seek(4); if sin(h + a.spin) <= 0.5 { turned = false }
            let dry = Person.build(a.pose, a.mood, style: nezha, heading: h + a.spin).prims.count
            if Person.build(a.pose, a.mood, style: nezha, heading: h + a.spin, prop: a.prop).prims.count > dry + 15 { wet += 1 }
            a.seek(7.1); if abs(a.spin) >= 0.02 { turned = false }
        }
        check("for a pee break he turns his back on us, and comes back", turned); check("and it goes into the pot", wet == 5, "\(wet)")
        // As in the film, one thing after the other: off he trots, his hand, the water. Nothing is shown that isn't there, and the pot stays where it is.
        func since(_ what: (Moves.Break) -> Float) -> Float { for i in 0..<360 where what(Moves.pee(Float(i) * 0.02)) > 0.5 { return Float(i) * 0.02 }; return 99 }
        let trotAt = since { $0.trot }, handAt = since { $0.spread }, wetAt = since { $0.flow }
        check("he trots off at once, spreads out his hand, and then the water runs", trotAt < 0.6 && trotAt < handAt && handAt < 2 && handAt < wetAt && wetAt < 3, "\(trotAt) \(handAt) \(wetAt)")
        func partsIn(_ r: RigFrame, _ hex: String) -> [V3] {
            let dye = NSColorCache.rgba(hex)
            return r.prims.filter { abs($0.sh.y - dye.x) + abs($0.sh.z - dye.y) + abs($0.sh.w - dye.z) < 1e-3 }.map { V3($0.a.x, $0.a.y, $0.a.z) }
        }
        func peeAt(_ sec: Float) -> (r: RigFrame, p: Pose) { let a = flyer(-2); a.toys = .pee; a.play(.play); a.seek(sec); return (Person.build(a.pose, a.mood, style: nezha, heading: -2 + a.spin, time: a.time, prop: a.prop), a.pose) }
        func potIn(_ sec: Float) -> V3 { partsIn(peeAt(sec).r, "16804A").first ?? V3(99, 99, sec) }
        let wide = peeAt(4), slid = max(simd_length(potIn(0.8) - potIn(4)), simd_length(potIn(5.7) - potIn(4)))
        check("the pot is on the left, and stays where it is when he turns around", slid < 0.1 && potIn(4).x < wide.r.look.headC.x - 15, "\(slid)")
        let facing: Float = -2 + wrapAngle(Moves.potAt + 2), arm: V3 = wide.p.fl - wide.p.chest, across: Float = arm.x * cos(facing) - arm.y * sin(facing)
        check("his left hand is spread out to the left, and not raised", across < -18 && arm.z < -5, "\(across) \(arm.z)")
        // His treat falls in front of his face, never into his cheek
        var inside: Float = 99, fruits = 0
        for h in [Float(-2.6), -2, -1.57, -1.14, -0.6] { for i in 1..<40 {
            let a = flyer(h); a.play(.treat); a.seek(Float(i) * 0.1); let r = Person.build(a.pose, a.mood, style: nezha, heading: h, time: a.time, prop: a.prop)
            for q in partsIn(r, "D81E2C") { inside = min(inside, (q.z - r.look.headC.z) / r.look.headC.w); fruits += 1 }
        } }
        check("his treat falls in front of his cheeks, not into them", inside > 29 && fruits > 200, "\(inside) \(fruits)")
        let shy = flyer(-2); shy.toys = .pee; shy.play(.play); var jump2: Float = 0, was2: Float = 0
        for i in 0..<400 { if i == 180 { shy.play(.idle) }; shy.step(1 / 60); jump2 = max(jump2, abs(shy.spin - was2)); was2 = shy.spin }
        check("and turns smoothly, also when somebody comes back too early", jump2 < 0.5 && abs(shy.spin) < 0.01, "\(jump2)")
        check("without them he is on the ground", [Act.idle, .sit, .loading, .sleep].allSatisfy { still($0, 2).pose.lift < 1.5 })
        let busy = still(.loading, 1); check("sparks go round while the computer is busy", Person.build(busy.pose, busy.mood, style: nezha, heading: -2, spinner: 0.3).prims.count == Person.build(busy.pose, busy.mood, style: nezha, heading: -2).prims.count + 8)
        check("and they are always behind him", [Act.walk, .run, .drag].allSatisfy { x in [Float(-2), -0.4, 1.57].allSatisfy { isBehind(x, $0) } })
        var grip: Float = 0, seat: Float = 0
        for i in 0..<200 {
            let t = Float(i) * 0.05, k = Moves.spear(t), a = still(.play, t, .spear)
            for h in [a.pose.fl, a.pose.fr] { let near = [Float(1), -1].map { simd_length(simd_cross(V3(h.x, h.y * $0, h.z) - k.at, k.way)) }; grip = max(grip, near.min()!) }
            let c = still(.play, t, .pig); seat = max(seat, c.mood.wheel != 0 ? 99 : abs(c.pose.hip.z - 42))
        }
        check("he holds the spear with both hands", grip < 1, "\(grip)"); check("and the pig carries him without his wheels", seat < 1, "\(seat)")
        check("and a bell and a bow are for pets only", [Accessory.collar, .bow].allSatisfy { x in !Accessory.of(.person).contains(x) && Accessory.of(.cat).contains(x) && (0..<200).allSatisfy { _ in Style.random(.person).accessory != x } })
        // The Huntian Ling: a wide arch on both sides, never in front of his face, and no second red scarf while he flies
        func cloth(_ q: Prim) -> Bool { q.info.x == Stuff.red.rawValue && q.info.y == 12 }
        func scarf(_ q: Prim) -> Bool { q.info.x == Stuff.red.rawValue && q.b.w == -2 && q.a.w > 1.9 }
        do {
            let surprises: [Accessory] = (0..<300).map { _ in Style.random(.cat).accessory }, bare = posed(.idle, 1, -2, .shuttlecock)
            check("the Huntian Ling is for people only", Accessory.of(.person).contains(.silk) && !Accessory.of(.cat).contains(.silk) && !surprises.contains(.silk) && !bare.prims.contains(where: cloth))
            var leftArch: Float = 0, rightArch: Float = 0, covered: Float = 99
            for h in [Float(-2.3), -2, -1.57, -1.14, -0.85] { for act in [Act.idle, .walk, .run, .sit] { for n in 0..<7 {
                let r = posed(act, 0.2 + 0.4 * Float(n), h, .shuttlecock, .silk), c = r.look.headC, fx: Float = r.look.headF.x * 8, fy: Float = r.look.headF.y * 8
                for q in r.prims where cloth(q) {
                    if act == .idle { leftArch = max(leftArch, c.x - q.a.x); rightArch = max(rightArch, q.a.x - c.x) }
                    if q.a.z > c.z { let dx: Float = q.a.x - c.x - fx, dy: Float = (q.a.y - c.y + 8 - fy) * 1.1; covered = min(covered, hypot(dx, dy) - q.a.w) }
                }
            } } }
            check("it floats in a wide arch on both sides", leftArch > 32 && rightArch > 32, "\(leftArch) \(rightArch)"); check("and never in front of his face", covered > 12, "\(covered)")
            let band: Float = posed(.idle, 1, -2, .shuttlecock, .silk).prims.filter(cloth).map { $0.a.w }.max() ?? 0; check("it is a thin ribbon", band > 1.4 && band < 1.8, "\(band)")
            var bends = 99, flips = 99
            for n in 0..<8 {
                let l = posed(.idle, 0.3 + 0.5 * Float(n), -1.57, .shuttlecock, .silk).prims.filter(cloth), half = l.count / 2
                for part in 0..<2 {
                    var bend = 0, flip = 0, last: Float = 0
                    for i in (part * half + 1)..<((part + 1) * half) {
                        let q = l[i - 1], n = l[i], ax: Float = q.b.x - q.a.x, ay: Float = q.b.y - q.a.y, bx: Float = n.b.x - n.a.x, by: Float = n.b.y - n.a.y, turn: Float = ax * by - ay * bx
                        if abs(turn) > 0.05 { if turn * last < 0 { bend += 1 }; last = turn }
                        if (n.up.x > 0.66) != (q.up.x > 0.66) { flip += 1 }
                    }
                    bends = min(bends, bend); flips = min(flips, flip)
                }
            }
            check("and it snakes and turns over", bends >= 3 && flips >= 4, "\(bends) \(flips)")
            check("and then he flies without the other scarf", posed(.run, 1, -2, .shuttlecock).prims.contains(where: scarf) && !posed(.run, 1, -2, .shuttlecock, .silk).prims.contains(where: scarf))
        }
        check("the Qiankun Ring is for people only", Accessory.of(.person).contains(.ring) && !Accessory.of(.cat).contains(.ring) && (0..<300).allSatisfy { _ in Style.random(.cat).accessory != .ring } && posed(.idle, 0.1, -1.57, .shuttlecock, .ring).prims.count > posed(.idle, 0.1, -1.57).prims.count)
        // Everything he can be and wear, from all sides
        var crowd = 0, left: Float = 999, right: Float = 0, top: Float = 0, low: Float = 999, widest = "", seen = 0, missed = 0
        func measure(_ r: RigFrame, _ what: String) {
            for q in r.prims {      // points all around the shape: the shader must not pass over any of them
                let c = Renderer.reach(q, 0.01), a = V3(q.a.x, q.a.y, 0), b = V3(q.b.x, q.b.y, q.b.z), up = V3(q.up.x, q.up.y, q.up.z)
                for i in 0..<24 {
                    let x: Float = cos(Float(i) * .pi / 12), y: Float = sin(Float(i) * .pi / 12), way = V3(x, y, 0); var at: V3 = a
                    if q.b.w >= 0 { at = i % 2 == 0 ? a + way * q.a.w : b + way * q.b.w }
                    else if q.b.w < -1.5 { at += b * x; at += up * y; at += way * q.a.w }
                    else { let z: Float = sin(Float(i) * 1.7), o: Float = cos(Float(i) * 1.7), side: V3 = simd_normalize(simd_cross(b, up)); at += b * (x * o); at += up * (y * o); at += side * (q.a.w * z) }
                    seen += 1; if hypot(at.x - c.x, at.y - c.y) > c.z.squareRoot() { missed += 1 }
                }
            }
            crowd = max(crowd, r.prims.count)
            func see(_ c: SIMD4<Float>, _ z: Float) { if c.y + z > top { widest = what }; left = min(left, c.x - z); right = max(right, c.x + z); top = max(top, c.y + z); low = min(low, c.y - z) }
            for q in r.prims { if q.b.w >= 0 { see(q.a, q.a.w); see(q.b, q.b.w) } else { let x = simd_length(V3(q.b.x, q.b.y, q.b.z)), y = simd_length(V3(q.up.x, q.up.y, q.up.z)); see(q.a, max(q.a.w, x, y)) } }
        }
        for k in 0..<6 { let h: Float = Float(k) * .pi / 3 + 0.4; for w in Accessory.allCases {
            for act in Act.allCases where act != .play { for sec in [Float(0.15), 1.4] where act != .treat || sec > 1 { measure(posed(act, sec, h, .shuttlecock, w), "\(act) \(w)") } }
            for toy in games { for sec in [Float(0.7), 1.5, 3.6, 5.35, 6.6, 8.6] { measure(posed(.play, sec, h, toy, w), "\(toy) \(w)") } }
        } }
        for toy in [Plaything.club, .soup] { for h in [Float(-2.6), -2, -1.14, -0.5] { for i in 0..<66 { let sec: Float = 0.1 + 0.15 * Float(i); measure(posed(.play, sec, h, toy), "\(toy) \(sec)") } } }      // the longest swings
        for fun in Fun.allCases { for w in [Accessory.none, .santa, .glasses] { measure(posed(.idle, 0.1, -2, .shuttlecock, w, fun), "\(fun) \(w)") } }
        check("a person never has too many parts", crowd > 60 && crowd <= Renderer.most, "\(crowd)"); check("the shader knows how far each of them reaches", seen > 100000 && missed == 0, "\(missed) of \(seen)"); check("and is never cut off at the edge", left > 0 && right < canvasW && low > 0 && top < canvasH, "\(left) to \(right), \(low) to \(top) (\(widest))")
        check("his things have no wheels and no shadow", (games.filter { $0 != .bored } + [.none]).allSatisfy { let r = Person.alone($0, nezha); return r.person && r.look.ring.w == 0 && r.look.wheel.w == 0 && r.look.extra.w == 0 && r.prims.count > 2 && r.prims.count < 60 })
        guard Lang.english != nil else { return }      // the texts are only inside the finished app
        for id in ["en", "km"] {
            Lang.use(id); let own = ["move.walk", "edit.mainColour", "reacts.alone"].allSatisfy { nezha.text($0) != midnight.text($0) && midnight.text($0) == L($0) }
            check("texts for people and for pets differ in \(id)", own && nezha.text("move.sleep") == midnight.text("move.sleep"))
        }
        Lang.use("en"); check("he says hello", nezha.greets(Lang.english) == "HELLO!" && nezha.greets(Lang.all.first { $0.id == "km" }) != "HELLO!")
    }

    /// Plays every reaction on screen with a scripted pointer, saving pictures of the overlay window only.
    static func run(_ o: Overlay, _ m: Model) {
        let s = NSScreen.main!.frame, c = CGPoint(x: s.midX, y: s.midY)
        o.script = { t in
            var x = MouseSample(); x.p = c
            switch t {
            case ..<1.5: x.p = CGPoint(x: c.x + 300 * cos(t * 3), y: c.y + 160 * sin(t * 3))
            case ..<3: x.leftClicks = 0; if abs(t - 2.2) < 0.009 { x.leftClicks = 1 }
            case ..<4: x.scroll = 5
            case ..<5.5: if abs(t - 4.4) < 0.009 { x.volume = 0.8 }
            case ..<7: x.p = CGPoint(x: c.x + 160 * sin(t * 25), y: c.y)
            case ..<(CommandLine.arguments.contains("--long") ? 25 : 10): break       // "--long" also waits for the toy
            default: return nil
            }
            return x
        }
        o.start()
        guard let i = CommandLine.arguments.firstIndex(of: "--selftest"), CommandLine.arguments.count > i + 1 else { return }
        let dir = CommandLine.arguments[i + 1]; var n = 0
        Timer.scheduledTimer(withTimeInterval: 0.31, repeats: true) { _ in n += 1; snap(o.windowNumber, "\(dir)/f\(n).png"); if o.power.showing { snap(o.power.windowNumber, "\(dir)/p\(n).png") } }
    }

    /// Films the real window for the promo while styles are picked in it: 30 pictures a second, 8 seconds.
    static func film(_ a: App, _ dir: String) {
        a.model.selected = "midnight"; a.model.sounds = false
        var todo: [(Double, () -> Void)] = [(1.55, { a.model.selected = "voltpaw" }), (2.4, { Stage.shown?.play(.run) }), (4.4, { a.model.selected = "emberfox" }), (4.95, { a.model.selected = "frostbun" }), (5.5, { a.model.selected = "bouldor" }), (6.05, { a.model.selected = "duskclaw" }), (6.6, { a.model.selected = "novahound" })]
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            typealias Fn = @convention(c) (CGRect, UInt32, UInt32, UInt32) -> Unmanaged<CGImage>?
            let f = unsafeBitCast(dlsym(dlopen(nil, RTLD_NOW), "CGWindowListCreateImage"), to: Fn.self), id = UInt32(a.window!.windowNumber), t0 = CACurrentMediaTime(); var shots: [CGImage] = []
            Timer.scheduledTimer(withTimeInterval: 1 / 120, repeats: true) { tm in
                let t = CACurrentMediaTime() - t0
                while let n = todo.first, t >= n.0 { n.1(); todo.removeFirst() }
                while Double(shots.count) / 30 <= t, shots.count < 240 { if let i = f(.null, CGWindowListOption.optionIncludingWindow.rawValue, id, CGWindowImageOption.boundsIgnoreFraming.rawValue)?.takeRetainedValue() { shots.append(i) } else { break } }
                if shots.count >= 240 { tm.invalidate(); a.window?.orderOut(nil); DispatchQueue.concurrentPerform(iterations: shots.count) { n in autoreleasepool { try? NSBitmapImageRep(cgImage: shots[n]).representation(using: .png, properties: [.compressionFactor: 0.2])?.write(to: URL(fileURLWithPath: String(format: "%@/ui%03d.png", dir, n))) } }; NSApp.terminate(nil) }
            }
        }
    }

    /// Pictures of the settings, the language picker and the menu in every language, drawn without showing a window. "--quick" does English only.
    static func langSheet(_ dir: String) {
        let m = Model(), was = (m.language, m.selected, m.look), quick = CommandLine.arguments.contains("--quick")
        func shot<V: View>(_ v: V, _ name: String, _ size: CGSize? = nil, then: () -> Void = {}) {
            let h = NSHostingView(rootView: v), z = size ?? h.fittingSize, w = NSWindow(contentRect: CGRect(origin: .zero, size: z), styleMask: size == nil ? [.borderless] : [.titled, .fullSizeContentView], backing: .buffered, defer: false)
            w.isReleasedWhenClosed = false; w.contentView = h; h.layoutSubtreeIfNeeded(); RunLoop.main.run(until: Date() + 0.12); then(); RunLoop.main.run(until: Date() + 0.3)
            if let r = h.bitmapImageRepForCachingDisplay(in: h.bounds) { h.cacheDisplay(in: h.bounds, to: r); try? r.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: "\(dir)/\(name).png")) }
            w.contentView = nil
        }
        for l in Lang.all where !quick || l.id == "en" {
            for k in Look.allCases { for tab in 0..<6 where l.id == "en" || (k == .yarn) == (tab % 2 == 0) || tab == 5 {
                m.look = k; m.selected = ["bear", "fox", "marmalade", "voltpaw", "midnight", "smoke"][tab]; m.language = l.id == "en" ? "fr" : "en"
                shot(Studio(model: m, tab: tab), "\(l.id)-\(k.rawValue)-\(tab)", CGSize(width: 940, height: 730)) { m.language = l.id }       // switched while open
            } }
            m.selected = "frog"; shot(Studio(model: m, tab: 2), "\(l.id)-emoji", CGSize(width: 940, height: 730))
            for (k, id) in [(Look.yarn, "marmalade"), (.parts, "midnight")] { m.look = k; m.selected = id; shot(LanguagePicker(model: m) {}, "\(l.id)-picker-\(k.rawValue)"); shot(CatMenu(model: m, yarnOut: false, treat: {}, throwYarn: {}, customize: {}, quit: {}), "\(l.id)-menu-\(k.rawValue)") }
            m.look = .yarn; m.selected = "nezha"; for tab in l.id == "en" ? [0, 1, 2, 3, 5] : [0, 5] { shot(Studio(model: m, tab: tab), "\(l.id)-nezha-\(tab)", CGSize(width: 940, height: 730)) }
            for s in Style.builtins.filter({ ["midnight", "voltpaw", "novahound"].contains($0.id) }) { if let i = Still.image(s, act: .meow, t: 0.5, scale: 2) { Still.png(i, "\(dir)/\(l.id)-says-\(s.id).png") } }
        }
        (m.language, m.selected, m.look) = was
    }

    /// Picture of one of this app's own windows (needs no Screen Recording permission).
    static func snap(_ id: Int, _ path: String) {
        typealias Fn = @convention(c) (CGRect, UInt32, UInt32, UInt32) -> Unmanaged<CGImage>?
        guard let f = dlsym(dlopen(nil, RTLD_NOW), "CGWindowListCreateImage") else { return }
        if let i = unsafeBitCast(f, to: Fn.self)(.null, CGWindowListOption.optionIncludingWindow.rawValue, UInt32(id), CGWindowImageOption.boundsIgnoreFraming.rawValue)?.takeRetainedValue() { Still.png(i, path) }
    }
}
