import AVFAudio
import AudioToolbox
import CoreAudio
import Foundation

// Read the system output, not the alert-sound setting. No audio capture or writes.
private enum OutputHAL {
    typealias Reading = (level: Double, muted: Bool)
    static let system = AudioObjectID(kAudioObjectSystemObject)
    static let output = AudioObjectPropertyAddress(
        mSelector: kAudioHardwarePropertyDefaultOutputDevice,
        mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
    static let controls = AudioObjectPropertyAddress(
        mSelector: kAudioObjectPropertyControlList,
        mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)

    static func property(_ selector: AudioObjectPropertySelector, _ channel: UInt32 = 0)
        -> AudioObjectPropertyAddress
    {
        AudioObjectPropertyAddress(
            mSelector: selector, mScope: kAudioDevicePropertyScopeOutput, mElement: channel)
    }

    // All properties below hold either a UInt32 or the bit pattern of one Float32.
    static func bits(_ device: AudioObjectID, _ address: AudioObjectPropertyAddress) -> UInt32? {
        var a = address
        var size: UInt32 = 4
        var value: UInt32 = 0
        guard AudioObjectHasProperty(device, &a),
            AudioObjectGetPropertyData(device, &a, 0, nil, &size, &value) == noErr, size == 4
        else { return nil }
        return value
    }
    static var current: AudioObjectID { bits(system, output) ?? kAudioObjectUnknown }

    static func read(_ device: AudioObjectID) -> Reading? {
        guard device != kAudioObjectUnknown else { return nil }
        func scalar(_ address: AudioObjectPropertyAddress) -> Double? {
            guard let bits = bits(device, address) else { return nil }
            let value = Double(Float(bitPattern: bits))
            return value.isFinite ? min(1, max(0, value)) : nil
        }
        let level: Double
        if let main = scalar(property(kAudioDevicePropertyVolumeScalar))
            ?? scalar(property(kAudioHardwareServiceDeviceProperty_VirtualMainVolume))
        {
            level = main
        } else {
            let channels = [UInt32(1), 2].compactMap { scalar(property(kAudioDevicePropertyVolumeScalar, $0)) }
            guard !channels.isEmpty else { return nil }  // Fixed-volume HDMI, etc.
            level = channels.reduce(0, +) / Double(channels.count)
        }
        if let mute = bits(device, property(kAudioDevicePropertyMute)) { return (level, mute != 0) }
        let mute = [UInt32(1), 2].compactMap { bits(device, property(kAudioDevicePropertyMute, $0)) }
        return (level, !mute.isEmpty && mute.allSatisfy { $0 != 0 })
    }
}

// The serial HAL queue owns the block registrations. A device replacement gets a
// fresh baseline so a headset connection alone never emits a volume gesture.
private final class OutputSubscription {
    private let queue = DispatchQueue(label: "InkyPaw.volume", qos: .userInitiated)
    private var listeners: [(AudioObjectID, AudioObjectPropertyAddress, AudioObjectPropertyListenerBlock)] = []
    private var device: AudioObjectID = kAudioObjectUnknown
    private var previous: OutputHAL.Reading?
    private var callback: ((OutputHAL.Reading) -> Void)?
    private var pending = false

    func start(_ handler: @escaping (OutputHAL.Reading) -> Void) {
        queue.async { [self] in
            callback = handler
            observe(OutputHAL.system, OutputHAL.output, rebind: true)
            bind()
        }
    }

    func invalidate() {
        queue.async { [self] in
            callback = nil
            remove(includeSystem: true)
            device = kAudioObjectUnknown
            previous = nil
        }
    }

    private func observe(_ id: AudioObjectID, _ address: AudioObjectPropertyAddress, rebind: Bool = false) {
        var a = address
        guard AudioObjectHasProperty(id, &a) else { return }
        let listener: AudioObjectPropertyListenerBlock = { [weak self] _, _ in
            guard let self, self.callback != nil, id == OutputHAL.system || id == self.device else { return }
            if rebind { self.bind() } else { self.changed() }
        }
        if AudioObjectAddPropertyListenerBlock(id, &a, queue, listener) == noErr {
            listeners.append((id, a, listener))
        }
    }

    private func remove(includeSystem: Bool) {
        listeners.removeAll { item in
            guard includeSystem || item.0 != OutputHAL.system else { return false }
            var a = item.1
            AudioObjectRemovePropertyListenerBlock(item.0, &a, queue, item.2)
            return true
        }
    }

    private func bind() {
        remove(includeSystem: false)
        device = OutputHAL.current
        previous = nil
        guard device != kAudioObjectUnknown else { return }
        observe(device, OutputHAL.controls, rebind: true)
        observe(device, OutputHAL.property(kAudioHardwareServiceDeviceProperty_VirtualMainVolume))
        for channel in UInt32(0)...2 {
            observe(device, OutputHAL.property(kAudioDevicePropertyVolumeScalar, channel))
            observe(device, OutputHAL.property(kAudioDevicePropertyMute, channel))
        }
        previous = OutputHAL.read(device)
    }

    private func changed() {
        // Collapse main, virtual, left, right and mute notifications for a single keypress.
        guard !pending else { return }
        pending = true
        queue.asyncAfter(deadline: .now() + .milliseconds(14)) { [weak self] in
            guard let self else { return }
            self.pending = false
            guard let callback = self.callback else { return }
            guard self.device == OutputHAL.current else {
                self.bind()
                return
            }
            guard let value = OutputHAL.read(self.device) else { return }
            let prior = self.previous
            self.previous = value
            guard let prior, prior.muted != value.muted || abs(value.level - prior.level) > 0.0001 else { return }
            DispatchQueue.main.async { callback(value) }
        }
    }
}

final class VolumeWatcher {
    var onChange: ((Double, Bool) -> Void)?
    private var source: OutputSubscription?

    func read() -> (level: Double, muted: Bool)? { OutputHAL.read(OutputHAL.current) }

    func start() {
        guard source == nil else { return }
        let source = OutputSubscription()
        self.source = source
        source.start { [weak self, weak source] reading in
            guard let self, let source, self.source === source else { return }
            self.onChange?(reading.level, reading.muted)
        }
    }

    func stop() {
        source?.invalidate()
        source = nil
    }

    deinit { stop() }
}

// Opening and stopping AVAudioPlayer can synchronously negotiate with audio
// hardware. All player operations stay on one worker, away from the display link.
private final class SoundWorker {
    private let queue = DispatchQueue(label: "InkyPaw.sounds", qos: .userInitiated)
    private struct Voice {
        let player: AVAudioPlayer
        let level: Float
    }
    private var voices: [String: Voice] = [:]
    private var gain: Float = 0.7

    func setGain(_ value: Float) {
        queue.async { [self] in
            gain = value
            for voice in voices.values {
                voice.player.setVolume(voice.level * gain, fadeDuration: 0.025)
            }
        }
    }

    private func release(_ name: String, over seconds: Double) {
        guard let player = voices.removeValue(forKey: name)?.player else { return }
        player.setVolume(0, fadeDuration: seconds)
        queue.asyncAfter(deadline: .now() + seconds) { player.stop() }
    }

    func stop(_ name: String?) {
        queue.async { [self] in
            if let name {
                let fade = ["roll": 0.082, "sleep": 0.35, "purr": 0.21][name] ?? 0.025
                release(name, over: fade)
            } else {
                for key in Array(voices.keys) { release(key, over: 0.022) }
            }
        }
    }

    func play(
        _ name: String, url: URL, level: Float, rate: Float, loop: Bool,
        done: @escaping (Bool) -> Void
    ) {
        queue.async { [self] in
            guard let player = try? AVAudioPlayer(contentsOf: url) else {
                DispatchQueue.main.async { done(false) }
                return
            }
            release(name, over: 0.024)
            player.enableRate = rate != 1
            if player.enableRate { player.rate = rate }
            player.numberOfLoops = loop ? -1 : 0
            player.volume = loop ? 0 : level * gain
            guard player.play() else {
                DispatchQueue.main.async { done(false) }
                return
            }
            voices[name] = Voice(player: player, level: level)
            DispatchQueue.main.async { done(true) }
            if loop {
                let fade = name == "sleep" ? 0.95 : (name == "purr" ? 0.25 : 0.065)
                player.setVolume(level * gain, fadeDuration: fade)
            }
            if !loop || name == "sleep" {
                let wait = loop ? 12.6 : player.duration / Double(rate) + 0.15
                queue.asyncAfter(deadline: .now() + wait) { [weak self, weak player] in
                    guard let self, let player, self.voices[name]?.player === player else { return }
                    if loop { self.release(name, over: 1.4) } else { self.voices[name] = nil }
                }
            }
        }
    }
}

// Main-thread trigger policy: one voice per effect, no stacking on key repeats.
// play returns whether a trigger was queued. onPlayback reports hardware start.
final class CatSounds {
    private let worker = SoundWorker()
    private let files: [String: URL]
    private let levels = [
        "pat": 0.61, "pats": 0.59, "rub": 0.49, "drop": 0.53,
        "fall": 0.75, "roll": 0.42, "meow": 0.74, "purr": 0.48, "sleep": 0.30,
    ]
    private var playingLoops: [String: UInt64] = [:]
    private var last: [String: Double] = [:]
    private var sequence: UInt64 = 0
    private var softIndex = 0, fullIndex = 0

    var onPlayback: ((String, Bool) -> Void)?
    var gain: Double = 0.7 {
        didSet {
            gain = gain.isFinite ? min(1, max(0, gain)) : 0
            worker.setGain(Float(gain))
            if gain == 0 { stop() }
        }
    }

    init() {
        let root = (Bundle.main.resourceURL ?? Bundle.main.bundleURL).appendingPathComponent(
            "audio", isDirectory: true)
        let urls = (try? FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: nil)) ?? []
        var index: [String: URL] = [:]
        for url in urls where url.pathExtension == "mp3" {
            index[url.deletingPathExtension().lastPathComponent] = url
        }
        files = index
    }

    private func sample(_ name: String, soft: Bool) -> String {
        guard name == "meow" else { return name }
        if soft {
            defer { softIndex = 1 - softIndex }
            return "mew-\(softIndex + 1)"
        }
        defer { fullIndex = (fullIndex + Int.random(in: 1...3)) % 4 }
        return "call-\(fullIndex + 1)"
    }

    @discardableResult
    func play(_ name: String, strength: Double = 1, pitch: Double = 1) -> Bool {
        guard gain > 0, strength.isFinite, strength > 0, let level = levels[name] else { return false }
        let loop = name == "purr" || name == "roll" || name == "sleep"
        let soft = strength <= 0.5
        let now = ProcessInfo.processInfo.systemUptime
        let gap = name == "meow" ? (soft ? 0.285 : 0.465) : 0.036
        guard playingLoops[name] == nil, now - (last[name] ?? -.infinity) >= gap,
            let url = files[sample(name, soft: soft)]
        else { return false }
        last[name] = now
        sequence &+= 1
        let token = sequence
        if loop { playingLoops[name] = token }
        let variation = loop || name == "fall" ? 1 : Double.random(in: 0.966...1.034)
        let weight = name == "meow" ? 0.58 + 0.42 * min(1, strength) : min(1, strength)
        worker.play(
            name, url: url, level: Float(level * weight),
            rate: Float(variation * min(1.3, max(0.7, pitch))), loop: loop
        ) {
            [weak self] success in
            guard let self else { return }
            if !success && self.playingLoops[name] == token { self.playingLoops[name] = nil }
            self.onPlayback?(name, success)
        }
        return true
    }

    func stop(_ name: String? = nil) {
        if let name {
            playingLoops[name] = nil
            if name != "meow" { last[name] = nil }
        } else {
            playingLoops.removeAll()
            last.removeAll()
        }
        worker.stop(name)
    }

    deinit { worker.stop(nil) }
}
