import AVFoundation
import MinesweeperEngine
import os

/// Short sound effects. Reveal and mark use Kenney's CC0 UI sounds; explosion and win are synthesised.
///
/// Sounds are built once into PCM buffers and played through one engine. On iOS they mix with
/// other audio and respect the silent switch.
@MainActor
final class SoundEffects {

    enum Sound: CaseIterable {
        /// A soft tick when cells open.
        case reveal
        /// A short blip when a mark changes.
        case mark
        /// A noisy thump when a mine goes off.
        case explosion
        /// A rising arpeggio on a win.
        case win
    }

    var isEnabled = true

    private let engine = AVAudioEngine()

    private let player = AVAudioPlayerNode()

    private let format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1)!

    private var buffers: [Sound: AVAudioPCMBuffer] = [:]

    private var isReady = false

    private let logger = Logger(subsystem: "com.colemancda.Minesweeper", category: "Sound")

    /// Plays the sound that best matches what just happened.
    func play(for events: [GameEvent]) {
        let sound: Sound? = events.reduce(nil) { current, event in
            switch event {
            case .exploded: .explosion
            case .gameOver(won: true, _, _): .win
            case .revealed: current == nil || current == .mark ? .reveal : current
            case .marked: current ?? .mark
            case .gameOver: current
            }
        }
        if let sound {
            play(sound)
        }
    }

    func play(_ sound: Sound) {
        guard isEnabled, prepare(), let buffer = buffers[sound] else { return }
        if sound != .reveal, sound != .mark {
            player.stop()
        }
        player.scheduleBuffer(buffer, at: nil, options: [])
        if !player.isPlaying {
            player.play()
        }
    }

    /// Starts the audio engine the first time a sound is needed.
    private func prepare() -> Bool {
        if isReady, engine.isRunning { return true }
        do {
            #if os(iOS)
            try AVAudioSession.sharedInstance().setCategory(.ambient, options: [.mixWithOthers])
            #endif
            if !isReady {
                engine.attach(player)
                engine.connect(player, to: engine.mainMixerNode, format: format)
                engine.mainMixerNode.outputVolume = 0.6
                for sound in Sound.allCases {
                    buffers[sound] = makeBuffer(for: sound)
                }
                isReady = true
            }
            try engine.start()
            return true
        } catch {
            logger.error("Could not start sound: \(error.localizedDescription, privacy: .public)")
            return false
        }
    }

    // MARK: - Synthesis

    private func makeBuffer(for sound: Sound) -> AVAudioPCMBuffer? {
        if let file = recordedName(for: sound), let buffer = loadBuffer(named: file) {
            return buffer
        }
        let samples: [Float] = switch sound {
        case .reveal: tone(frequencies: [1_400], duration: 0.035, decay: 90, volume: 0.35)
        case .mark: tone(frequencies: [880, 1_320], duration: 0.09, decay: 35, volume: 0.35)
        case .explosion: noise(duration: 0.7, decay: 6, volume: 0.9)
        case .win: arpeggio([523.25, 659.25, 783.99, 1_046.5], noteLength: 0.11, volume: 0.4)
        }
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(samples.count)),
              let channel = buffer.floatChannelData?[0] else { return nil }
        buffer.frameLength = AVAudioFrameCount(samples.count)
        for (index, sample) in samples.enumerated() {
            channel[index] = sample
        }
        return buffer
    }

    /// The bundled recording for a sound, if it has one. The others are synthesised.
    private func recordedName(for sound: Sound) -> String? {
        switch sound {
        case .reveal: "reveal"
        case .mark: "mark"
        case .explosion, .win: nil
        }
    }

    /// Reads a bundled 44.1 kHz mono WAV into a buffer.
    private func loadBuffer(named name: String) -> AVAudioPCMBuffer? {
        guard let url = Bundle.main.url(forResource: name, withExtension: "wav"),
              let file = try? AVAudioFile(forReading: url),
              file.processingFormat.sampleRate == format.sampleRate,
              file.processingFormat.channelCount == 1,
              let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(file.length)),
              (try? file.read(into: buffer)) != nil else { return nil }
        return buffer
    }

    private var sampleRate: Double { format.sampleRate }

    /// Sine tones played one after another, each fading out exponentially.
    private func tone(frequencies: [Double], duration: Double, decay: Double, volume: Float) -> [Float] {
        let count = Int(duration * sampleRate)
        return frequencies.flatMap { frequency in
            (0 ..< count).map { index in
                let time = Double(index) / sampleRate
                let attack = min(1, time * 400)
                return volume * Float(attack * exp(-decay * time) * sin(2 * .pi * frequency * time))
            }
        }
    }

    /// Low-passed noise with a falling pitch, for the explosion.
    private func noise(duration: Double, decay: Double, volume: Float) -> [Float] {
        var generator = SeededRandom(seed: 7)
        var low: Double = 0
        return (0 ..< Int(duration * sampleRate)).map { index in
            let time = Double(index) / sampleRate
            let white = Double(generator.next() % 2_000) / 1_000 - 1
            low += (white - low) * max(0.02, 0.25 * exp(-4 * time))
            let rumble = sin(2 * .pi * (70 - 30 * time) * time)
            return volume * Float(exp(-decay * time) * (low * 1.6 + rumble * 0.5))
        }
    }

    private func arpeggio(_ notes: [Double], noteLength: Double, volume: Float) -> [Float] {
        notes.enumerated().flatMap { index, frequency in
            tone(frequencies: [frequency], duration: noteLength * (index == notes.count - 1 ? 3 : 1), decay: 8, volume: volume)
        }
    }
}
