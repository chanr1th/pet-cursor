import AppKit
import CoreAudio
import QuartzCore

/// Hides the real arrow system-wide. A background app needs this window-server property for the hide to stick.
enum SystemPointer {
    private typealias Conn = @convention(c) () -> Int32
    private typealias SetProp = @convention(c) (Int32, Int32, CFString, CFTypeRef) -> Int32
    private static var hidden = 0
    private static let ready: Bool = {
        let h = dlopen(nil, RTLD_NOW)
        guard let a = dlsym(h, "_CGSDefaultConnection") ?? dlsym(h, "CGSMainConnectionID"), let b = dlsym(h, "CGSSetConnectionProperty") else { return false }
        let c = unsafeBitCast(a, to: Conn.self)()
        return unsafeBitCast(b, to: SetProp.self)(c, c, "SetsCursorInBackground" as CFString, kCFBooleanTrue) == 0
    }()
    private static let isVisible: (@convention(c) () -> UInt32)? = dlsym(dlopen(nil, RTLD_NOW), "CGCursorIsVisible").map { unsafeBitCast($0, to: (@convention(c) () -> UInt32).self) }
    static var visible: Bool { (isVisible?() ?? 1) != 0 }

    static func hide() {
        guard ready else { return }
        if hidden == 0 { if CGDisplayHideCursor(CGMainDisplayID()) == .success { hidden = 1 } }
        else if visible {       // macOS brings the arrow back when apps activate: release our hide and take it again
            CGDisplayShowCursor(CGMainDisplayID()); CGDisplayHideCursor(CGMainDisplayID())
        }
    }
    /// The Fire-tipped Spear as he holds it, with a shorter shaft: a golden blade with two barbs, a red tassel and a silver shaft. It points up and to the left like an arrow. The point itself is at `tip`.
    static func spear(_ tip: CGPoint, _ k: CGFloat) {
        func at(_ along: CGFloat, _ aside: CGFloat) -> CGPoint { CGPoint(x: tip.x + (along + aside) * 0.7071 * k, y: tip.y - (along - aside) * 0.7071 * k) }
        func shape(_ from: CGPoint, _ curves: [[CGPoint]]) -> NSBezierPath {
            let p = NSBezierPath(); p.move(to: from)
            for c in curves { if c.count == 1 { p.line(to: c[0]) } else { p.curve(to: c[2], controlPoint1: c[0], controlPoint2: c[1]) } }
            p.close(); p.lineJoinStyle = .round; return p
        }
        let blade = shape(at(0, 0), [[at(2.6, 0.5), at(3.6, 3.4), at(7, 2.8)], [at(8.6, 2.5), at(9.4, 1.6), at(10.5, 1.1)], [at(10.5, -1.1)], [at(9.4, -1.6), at(8.6, -2.5), at(7, -2.8)], [at(3.6, -3.4), at(2.6, -0.5), at(0, 0)]])
        let barbs = [CGFloat(1), -1].map { s in shape(at(5.6, 5 * s), [[at(7.4, 3.8 * s), at(8, 2.6 * s), at(8.4, 0)], [at(11.4, 0)], [at(10.8, 2.6 * s), at(8.6, 4.4 * s), at(5.6, 5 * s)]]) }
        // Everything three times: a white edge, so that it can be seen on everything, a thin dark one for white windows, and then the colours
        for i in 0..<3 {
            let more: CGFloat = [2.4, 0.8, 0][i]
            func dye(_ dark: String, _ hex: String) -> NSColor { NSColor(hex: ["FFFFFF", dark, hex][i]) }
            func line(_ c: NSColor, _ a: CGPoint, _ b: CGPoint, _ wide: CGFloat) { let p = NSBezierPath(); p.move(to: a); p.line(to: b); p.lineWidth = (wide + more) * k; p.lineCapStyle = .round; c.setStroke(); p.stroke() }
            func fill(_ c: NSColor, _ p: NSBezierPath) { c.setFill(); p.fill(); if i < 2 { p.lineWidth = more * k; c.setStroke(); p.stroke() } }
            let red = dye("8E0F0D", "E31B18"), gold = dye("9A5F0E", "F4AE2C")
            line(dye("868DA0", "E9EBF1"), at(13, 0), at(23.2, 0), 1.7); line(red, at(13, 0.5), at(16.8, 1.5), 2.3); line(red, at(13, -0.5), at(17.6, -1.3), 2.3)
            for b in barbs { fill(dye("9A5F0E", "E99A1F"), b) }
            fill(gold, blade); line(gold, at(10.6, 0), at(12, 0), 2.4)
        }
        let light = NSBezierPath(); light.move(to: at(3, 0.3)); light.curve(to: at(7.6, 1.2), controlPoint1: at(4.4, 0.8), controlPoint2: at(5.6, 1.5))       // it shines
        light.lineWidth = 0.9 * k; light.lineCapStyle = .round; NSColor(hex: "FFE27A").setStroke(); light.stroke()
    }
    /// The dot, the laser, or the tip of the spear, for the settings.
    static func picture(_ laser: Bool, _ side: CGFloat, spear tip: Bool = false) -> NSImage {
        NSImage(size: NSSize(width: side, height: side), flipped: false) { r in
            func disc(_ c: NSColor, _ d: CGFloat) { c.setFill(); NSBezierPath(ovalIn: CGRect(x: r.midX - d, y: r.midY - d, width: 2 * d, height: 2 * d)).fill() }
            let k = side / 26; disc(.white, side * 0.41)      // on white, because a chosen tile is red too
            if laser && tip { spear(CGPoint(x: side * 0.29, y: side * 0.71), side / 36) }
            else if laser { for (d, a) in [(11, 0.08), (8, 0.14), (5.5, 0.3)] as [(CGFloat, CGFloat)] { disc(NSColor(hex: "FF3B30").withAlphaComponent(a), d * k) }; disc(NSColor(hex: "FF2A20"), 3.7 * k); disc(NSColor(hex: "FFE4DE"), 1.7 * k) }
            else { disc(NSColor(white: 0, alpha: 0.18), 5 * k); disc(.white, 4.5 * k); disc(NSColor(white: 0.25, alpha: 1), 3 * k) }
            return true
        }
    }
    static func show() { if hidden > 0 { CGDisplayShowCursor(CGMainDisplayID()); hidden = 0 } }
}

enum SystemVolume {
    static func read() -> Float? {
        var dev = AudioDeviceID(0), n = UInt32(MemoryLayout<AudioDeviceID>.size)
        var a = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyDefaultOutputDevice, mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
        guard AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &a, 0, nil, &n, &dev) == noErr else { return nil }
        var v = Float32(0); n = 4
        a = AudioObjectPropertyAddress(mSelector: AudioObjectPropertySelector(0x766D7663) /* 'vmvc' main volume */, mScope: kAudioDevicePropertyScopeOutput, mElement: kAudioObjectPropertyElementMain)
        guard AudioObjectGetPropertyData(dev, &a, 0, nil, &n, &v) == noErr else { return nil }
        var mute = UInt32(0); n = 4
        a.mSelector = kAudioDevicePropertyMute
        if AudioObjectGetPropertyData(dev, &a, 0, nil, &n, &mute) == noErr, mute == 1 { return 0 }
        return v
    }
}

func overlayWindow(_ size: CGSize, level: Int) -> NSWindow {
    let w = NSPanel(contentRect: CGRect(origin: .zero, size: size), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
    w.isOpaque = false; w.backgroundColor = .clear; w.hasShadow = false; w.ignoresMouseEvents = true; w.hidesOnDeactivate = false; w.isReleasedWhenClosed = false
    w.level = NSWindow.Level(level); w.animationBehavior = .none
    w.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
    return w
}

final class Overlay: NSObject {
    let follower = Follower()
    private let cat = CatView(frame: .zero)
    private let win = overlayWindow(CGSize(width: 100, height: 100), level: 2001)
    private let dotWin = overlayWindow(CGSize(width: 96, height: 96), level: 2002)
    private let dot = CALayer(), glyph = CALayer(), tip = CALayer(), glow = CAGradientLayer()
    private var link: CADisplayLink?, before: CFTimeInterval = 0, slow: Double = 0, tick = 0
    private var counts: [UInt32] = [0, 0, 0], keys: UInt32 = 0, typingHidden = false, fade: CGFloat = 1
    private var scroll: CGFloat = 0, monitors: [Any] = [], volume: Float?, volumeEvent: Float?, busyUntil: CFTimeInterval = 0, menuOpen = false, observers: [NSObjectProtocol] = []
    private var arrowSig = "", glyphSig = ""
    let yarn = Yarn(), power = PowerLayer()
    /// Self-test only: replaces the real mouse.
    var script: ((Double) -> MouseSample?)?
    private var scriptT = 0.0
    private(set) var running = false
    var model: Model!

    override init() {
        super.init()
        win.contentView = cat
        let v = NSView(); v.wantsLayer = true; dotWin.contentView = v
        dot.bounds = CGRect(x: 0, y: 0, width: 9, height: 9); dot.cornerRadius = 4.5; dot.position = CGPoint(x: 48, y: 48)
        dot.borderWidth = 1.5; dot.borderColor = NSColor.white.cgColor; dot.backgroundColor = NSColor(white: 0.25, alpha: 0.95).cgColor
        dot.shadowOpacity = 0.3; dot.shadowRadius = 1.5; dot.shadowOffset = .zero
        glow.type = .radial; glow.startPoint = CGPoint(x: 0.5, y: 0.5); glow.endPoint = CGPoint(x: 1, y: 1); glow.frame = CGRect(x: 37, y: 37, width: 22, height: 22); glow.isHidden = true
        glow.colors = [0.9, 0.42, 0.12, 0].map { NSColor(hex: "FF3B30").withAlphaComponent($0).cgColor }; glow.locations = [0, 0.3, 0.55, 1]
        v.layer!.addSublayer(glow); v.layer!.addSublayer(dot); v.layer!.addSublayer(glyph)
        tip.frame = CGRect(x: 0, y: 0, width: 96, height: 96); tip.isHidden = true; v.layer!.addSublayer(tip)
        tip.contents = NSImage(size: NSSize(width: 96, height: 96), flipped: false) { _ in SystemPointer.spear(CGPoint(x: 48, y: 48), 1.6); return true }.layerContents(forContentsScale: 2); tip.contentsScale = 2
    }
    /// The dot is dark with a white edge. The laser is a white-hot spot in red light.
    private var lit = false
    private func shine(_ on: Bool, _ spear: Bool) {
        CATransaction.begin(); CATransaction.setDisableActions(true); glow.isHidden = !on || spear || dot.isHidden; tip.isHidden = !on || !spear || dot.isHidden; dot.opacity = on && spear ? 0 : 1
        if on != lit {
            lit = on; let r: CGFloat = on ? 3.7 : 4.5
            dot.bounds = CGRect(x: 0, y: 0, width: 2 * r, height: 2 * r); dot.cornerRadius = r; dot.borderWidth = on ? 2 : 1.5; dot.shadowOpacity = on ? 0 : 0.3
            dot.borderColor = (on ? NSColor(hex: "FF2A20") : .white).cgColor; dot.backgroundColor = (on ? NSColor(hex: "FFE4DE") : NSColor(white: 0.25, alpha: 0.95)).cgColor
        }
        CATransaction.commit()
    }
    /// Gives the pet its treat.
    func treat() { if running { follower.feed() } }

    func start() {
        guard !running else { return }
        running = true; before = 0
        counts = readCounts(); keys = CGEventSource.counterForEventType(.combinedSessionState, eventType: .keyDown)
        volume = SystemVolume.read(); arrowSig = Self.signature(NSCursor.arrow)
        follower.jump(to: CGPoint(x: NSEvent.mouseLocation.x + 60, y: NSEvent.mouseLocation.y + 30))
        win.orderFrontRegardless(); dotWin.orderFrontRegardless()
        let onScroll: (NSEvent) -> Void = { [weak self] e in self?.scroll += e.scrollingDeltaY == 0 ? e.scrollingDeltaX : e.scrollingDeltaY }
        if let g = NSEvent.addGlobalMonitorForEvents(matching: .scrollWheel, handler: onScroll) { monitors.append(g) }
        if let l = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel, handler: { onScroll($0); return $0 }) { monitors.append(l) }
        let nc = NSWorkspace.shared.notificationCenter
        observers = [nc.addObserver(forName: NSWorkspace.willLaunchApplicationNotification, object: nil, queue: .main) { [weak self] _ in self?.busyUntil = CACurrentMediaTime() + 12 },
                     nc.addObserver(forName: NSWorkspace.didLaunchApplicationNotification, object: nil, queue: .main) { [weak self] _ in self?.busyUntil = min(self?.busyUntil ?? 0, CACurrentMediaTime() + 0.8) }]
        makeLink()
    }
    func stop() {
        guard running else { return }
        running = false; link?.invalidate(); link = nil
        monitors.forEach(NSEvent.removeMonitor); monitors = []
        observers.forEach(NSWorkspace.shared.notificationCenter.removeObserver); observers = []
        win.orderOut(nil); dotWin.orderOut(nil); power.hide(); yarn.remove(); SystemPointer.show()
    }
    private func makeLink() {
        link?.invalidate()
        link = win.displayLink(target: self, selector: #selector(frame(_:)))
        link?.add(to: .main, forMode: .common)       // .common keeps the cat alive while menus are open
    }

    private func readCounts() -> [UInt32] {
        [.leftMouseDown, .rightMouseDown, .otherMouseDown].map { CGEventSource.counterForEventType(.combinedSessionState, eventType: $0) }
    }
    private static func signature(_ c: NSCursor) -> String { "\(c.image.size)\(c.hotSpot)" }

    private func sample() -> MouseSample {
        var m = MouseSample(); m.p = NSEvent.mouseLocation
        let b = NSEvent.pressedMouseButtons; m.left = b & 1 != 0; m.right = b & 2 != 0; m.other = b & 4 != 0
        let c = readCounts()
        m.leftClicks = Int(c[0] &- counts[0]); m.rightClicks = Int(c[1] &- counts[1]); m.otherClicks = Int(c[2] &- counts[2]); counts = c
        m.scroll = scroll; scroll = 0; m.volume = volumeEvent; volumeEvent = nil
        m.busy = CACurrentMediaTime() < busyUntil; m.small = menuOpen
        m.typed = CGEventSource.counterForEventType(.combinedSessionState, eventType: .keyDown) != keys
        return m
    }

    /// Things that only need checking a few times a second.
    private func slowPoll() {
        if let v = SystemVolume.read() { if let o = volume, abs(o - v) > 0.004 { volumeEvent = v }; volume = v }
        let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] ?? []
        menuOpen = list.contains { ($0[kCGWindowLayer as String] as? Int) == 101 }
        // Only the arrow is replaced. Text, hand and resize pointers carry meaning, so show those as they are.
        if model.showDot, let c = NSCursor.currentSystem {
            let sig = Self.signature(c)
            if sig != glyphSig {
                glyphSig = sig
                CATransaction.begin(); CATransaction.setDisableActions(true)
                if sig == arrowSig { glyph.isHidden = true; dot.isHidden = false }
                else {
                    var r = CGRect(origin: .zero, size: c.image.size)
                    glyph.contents = c.image.cgImage(forProposedRect: &r, context: nil, hints: [.ctm: NSAffineTransform(transform: AffineTransform(scale: 2))])
                    glyph.frame = CGRect(x: 48 - c.hotSpot.x, y: 48 - (c.image.size.height - c.hotSpot.y), width: c.image.size.width, height: c.image.size.height)
                    glyph.isHidden = false; dot.isHidden = true
                }
                CATransaction.commit()
            }
        }
    }

    @objc private func frame(_ l: CADisplayLink) {
        let now = l.timestamp, dt = before == 0 ? 1 / 60.0 : min(0.05, now - before); before = now
        tick += 1; slow += dt
        if slow > 0.2 { slow = 0; if script == nil { slowPoll() } }
        var m: MouseSample
        if let s = script { scriptT += dt; guard let x = s(scriptT) else { NSApp.terminate(nil); return }; m = x } else { m = sample() }

        if model.hidePointer, script == nil { if tick % 6 == 0 { SystemPointer.hide() } } else { SystemPointer.show() }
        let k = CGFloat(model.size) / 100
        follower.size = k; follower.allowSleep = model.naps; follower.anim.person = model.current.isHuman; follower.anim.suits = Plaything.of(model.current); follower.toy = model.pastime
        let wasP = follower.pos
        follower.step(dt, m)
        if script == nil, let c = follower.cue { model.sound(c) }

        // Step aside while typing, like the normal pointer does.
        let kc = CGEventSource.counterForEventType(.combinedSessionState, eventType: .keyDown)
        if kc != keys { keys = kc; if model.hideTyping, script == nil, follower.idle > 0.3 { typingHidden = true } }
        if follower.idle < 0.05 || follower.calm > 30 && follower.anim.act == .play { typingHidden = false }      // the typing is long over: come back and play
        fade += ((typingHidden ? 0 : 1) - fade) * CGFloat(1 - exp(-10 * dt))
        win.alphaValue = fade * CGFloat(model.opacity)

        let q = k * follower.shrink
        let sz = CGSize(width: CGFloat(canvasW) * k, height: CGFloat(canvasH) * k)
        let o = CGPoint(x: follower.pos.x - CGFloat(originU.x) * k, y: follower.pos.y - CGFloat(originU.y) * k)
        if q < k * 0.995 {     // smaller over menus: shrink the whole canvas around the feet
            let r = follower.shrink
            win.setFrame(CGRect(x: follower.pos.x - CGFloat(originU.x) * q, y: follower.pos.y - CGFloat(originU.y) * q, width: sz.width * r, height: sz.height * r), display: false)
        } else if win.frame.size != sz { win.setFrame(CGRect(origin: o, size: sz), display: false) }
        else if o != win.frame.origin { win.setFrameOrigin(o) }
        cat.render(follower.anim, model.current)
        power.step(dt, model.current, follower, k: q, alpha: win.alphaValue)

        let showDot = model.showDot && model.hidePointer && !typingHidden
        dotWin.alphaValue = showDot ? 1 : 0; shine(model.lasers, model.spear)
        dotWin.setFrameOrigin(CGPoint(x: m.p.x - 48, y: m.p.y - 48))
        yarn.step(dt, pointer: m.p, held: m.left, catDrag: false)

        // Napping costs next to nothing: drop the frame rate when little is happening.
        let quiet = follower.idle > 1.5 && hypot(follower.pos.x - wasP.x, follower.pos.y - wasP.y) < 0.05 && !yarn.moving && !power.showing && follower.anim.act != .play && follower.anim.act != .treat
        let want: Float = follower.anim.act == .sleep && follower.idle > 45 ? 15 : (quiet ? 30 : 60)
        if l.preferredFrameRateRange.preferred != want { l.preferredFrameRateRange = CAFrameRateRange(minimum: min(15, want), maximum: want == 60 ? 120 : want, preferred: want) }
    }

    var windowNumber: Int { win.windowNumber }
}

/// A ball of yarn that lives on the screen. Drag it, throw it, or let the cat bump into it.
final class Yarn: NSObject {
    private var win: NSWindow?, view: YarnView?
    private var c = CGPoint.zero, v = CGVector.zero, spin: CGFloat = 0, grabbed = false, lastP = CGPoint.zero
    private let r: CGFloat = 17
    var moving: Bool { win != nil && (grabbed || hypot(v.dx, v.dy) > 3) }
    var present: Bool { win != nil }

    func toss(from p: CGPoint) {
        if win == nil {
            let w = overlayWindow(CGSize(width: 64, height: 64), level: 2000); w.ignoresMouseEvents = false
            let y = YarnView(frame: CGRect(x: 0, y: 0, width: 64, height: 64)); y.owner = self
            w.contentView = y; win = w; view = y
        }
        c = CGPoint(x: p.x, y: p.y); v = CGVector(dx: .random(in: 380...620) * (Bool.random() ? 1 : -1), dy: .random(in: -300...300))
        win?.orderFrontRegardless(); place()
    }
    func remove() { win?.orderOut(nil); win = nil; view = nil }
    func recolor() { view?.needsDisplay = true }
    func grab() { grabbed = true; v = .zero }
    private func place() { win?.setFrameOrigin(CGPoint(x: c.x - 32, y: c.y - 32)) }

    func step(_ dt: Double, pointer p: CGPoint, held: Bool, catDrag: Bool) {
        guard win != nil else { return }
        let d = CGFloat(dt), pv = CGVector(dx: (p.x - lastP.x) / d, dy: (p.y - lastP.y) / d); lastP = p
        if grabbed {
            if held {
                v.dx += (pv.dx - v.dx) * 0.35; v.dy += (pv.dy - v.dy) * 0.35
                spin -= (p.x - c.x) / r; c = p
            } else { grabbed = false; let s = hypot(v.dx, v.dy); if s > 1600 { v.dx *= 1600 / s; v.dy *= 1600 / s } }
        } else {
            let ox = c.x - p.x, oy = c.y - p.y, dd = hypot(ox, oy), sp = hypot(pv.dx, pv.dy)
            if !held, dd < r + 4, sp > 420 { let n = max(dd, 1), push = min(700, sp * 0.45); v = CGVector(dx: ox / n * push * 0.4 + pv.dx / sp * push, dy: oy / n * push * 0.4 + pv.dy / sp * push) }
            c.x += v.dx * d; c.y += v.dy * d; spin -= v.dx * d / r
            let f = CGFloat(exp(-1.5 * dt)); v.dx *= f; v.dy *= f
            if hypot(v.dx, v.dy) < 3 { v = .zero }
            let scr = (NSScreen.screens.first { $0.frame.contains(c) } ?? NSScreen.screens.min { a, b in hypot(a.frame.midX - c.x, a.frame.midY - c.y) < hypot(b.frame.midX - c.x, b.frame.midY - c.y) })?.visibleFrame ?? .zero
            let b = scr.insetBy(dx: r, dy: r)
            if c.x < b.minX { c.x = b.minX; v.dx = abs(v.dx) * 0.7 }; if c.x > b.maxX { c.x = b.maxX; v.dx = -abs(v.dx) * 0.7 }
            if c.y < b.minY { c.y = b.minY; v.dy = abs(v.dy) * 0.7 }; if c.y > b.maxY { c.y = b.maxY; v.dy = -abs(v.dy) * 0.7 }
        }
        if moving { place(); view?.spin = spin; view?.needsDisplay = true }
    }
}

final class YarnView: NSView {
    weak var owner: Yarn?
    var spin: CGFloat = 0
    override func acceptsFirstMouse(for e: NSEvent?) -> Bool { true }
    override func hitTest(_ p: NSPoint) -> NSView? { hypot(p.x - 32, p.y - 32) < 20 ? self : nil }
    override func mouseDown(with e: NSEvent) { owner?.grab() }
    override func rightMouseDown(with e: NSEvent) { owner?.remove() }
    override func draw(_ d: NSRect) {
        let c = NSGraphicsContext.current!.cgContext, r: CGFloat = 16, gold = NSColor(hex: Look.now.accentHex).cgColor, dark = NSColor(hex: Look.now == .yarn ? "8E2239" : "B98A1E").cgColor
        c.setFillColor(NSColor(white: 0, alpha: 0.14).cgColor); c.fillEllipse(in: CGRect(x: 20, y: 11, width: 34, height: 11))
        let tail = CGMutablePath(); tail.move(to: CGPoint(x: 38, y: 18)); tail.addCurve(to: CGPoint(x: 61, y: 15), control1: CGPoint(x: 48, y: 8), control2: CGPoint(x: 52, y: 22))
        c.setLineCap(.round)
        c.addPath(tail); c.setStrokeColor(.white); c.setLineWidth(4.6); c.strokePath()
        c.setFillColor(.white); c.fillEllipse(in: CGRect(x: 32 - r - 1.8, y: 32 - r - 1.8, width: 2 * r + 3.6, height: 2 * r + 3.6))
        c.addPath(tail); c.setStrokeColor(gold); c.setLineWidth(2); c.strokePath()
        c.translateBy(x: 32, y: 32); c.rotate(by: spin)
        c.addEllipse(in: CGRect(x: -r, y: -r, width: 2 * r, height: 2 * r)); c.clip(); c.setFillColor(gold); c.fill(CGRect(x: -r, y: -r, width: 2 * r, height: 2 * r))
        c.setStrokeColor(dark); c.setLineWidth(1.1)
        for (g, n) in [(0.5, 5), (-1.0, 4), (2.2, 4)] as [(CGFloat, Int)] {
            c.saveGState(); c.rotate(by: g)
            for i in 0..<n { let y = 3 + CGFloat(i) * 3.2; c.move(to: CGPoint(x: -r, y: y - 5)); c.addQuadCurve(to: CGPoint(x: r * 0.7, y: y - 3), control: CGPoint(x: 0, y: y + 7)); c.strokePath() }
            c.restoreGState()
        }
    }
}
