import AVFoundation

/// The kinds of sound that can be switched off one by one, for pets and people alike. `purr` is the giggle of a person.
enum Noise: String, CaseIterable {
    case talk, click, scroll, purr, fall, eat
    /// A move that makes this kind of sound.
    var sample: Act { switch self { case .talk: return .meow; case .click: return .leftPaw; case .scroll: return .roll; case .purr: return .purr; case .fall: return .fall; case .eat: return .treat } }
}

/// Short sounds for what the pet does. The files are made by promo/sound.py.
final class Sounds {
    static let shared = Sounds()
    static let names = ["tap", "tap2", "roll", "purr", "fall", "munch"] + Animal.allCases.map { "voice-\($0.rawValue)" }

    static func name(_ a: Act, _ animal: Animal) -> String? {
        switch a {
        case .leftPaw, .bothPaws: return "tap"
        case .rightPaw: return "tap2"
        case .purr where animal == .person: return "voice-person"      // people giggle instead
        case .roll, .purr, .fall: return a.rawValue
        case .meow: return "voice-\(animal.rawValue)"
        case .treat: return "munch"
        default: return nil
        }
    }

    /// What kind of sound goes with a move. It goes by the move and not by the file, because a person talks and giggles with the same voice.
    static func kind(_ a: Act) -> Noise? {
        switch a {
        case .meow: return .talk
        case .leftPaw, .rightPaw, .bothPaws: return .click
        case .roll: return .scroll
        case .purr: return .purr
        case .fall: return .fall
        case .treat: return .eat
        default: return nil
        }
    }

    private let queue = DispatchQueue(label: "sounds", qos: .userInteractive)   // waking the speakers must never stall the cat
    private var players: [String: [AVAudioPlayer]] = [:]

    func play(_ a: Act, _ animal: Animal, volume: Double) {
        guard let n = Self.name(a, animal) else { return }
        queue.async { _ = self.start(n, Float(volume)) }
    }
    /// For the tests: loads and plays every sound silently, and returns the ones that failed.
    func broken() -> [String] { queue.sync { Self.names.filter { !start($0, 0) } } }

    private func start(_ n: String, _ volume: Float) -> Bool {
        if players[n] == nil {
            guard let u = Bundle.main.url(forResource: n, withExtension: "wav", subdirectory: "Sounds") else { return false }
            players[n] = (0..<(n.hasPrefix("tap") ? 4 : 1)).compactMap { _ in try? AVAudioPlayer(contentsOf: u) }
        }
        guard let l = players[n], let p = l.first(where: { !$0.isPlaying }) ?? l.first else { return false }
        if p.isPlaying { if l.count == 1, p.currentTime < 0.45 { return true }; p.currentTime = 0 }   // holding a volume key must not stutter
        p.volume = volume
        return p.play()
    }
}
