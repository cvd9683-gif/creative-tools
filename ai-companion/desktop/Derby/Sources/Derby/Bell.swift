import AVFoundation
import Foundation

/// The finish bell from design/sound/sound.md, rendered once at launch with the same partials and decays as
/// extension/shared/bell.js. Rings at most once per 1.5 s, so several chats finishing together ring once.
@MainActor
final class Bell {
    private var player: AVAudioPlayer?
    private var lastRung = Date.distantPast

    init() {
        player = try? AVAudioPlayer(data: Self.render())
        player?.prepareToPlay()
    }

    func ring() {
        guard Date().timeIntervalSince(lastRung) > 1.5 else { return }
        lastRung = Date()
        player?.currentTime = 0
        player?.play()
    }

    /// 1.5 s mono 16-bit WAV: C6 with inharmonic partials, 4 ms strike, exponential decays, felt low-pass at 4.2 kHz.
    static func render() -> Data {
        let rate = 44_100.0, count = Int(rate * 1.5)
        let partials: [(ratio: Double, gain: Double, decay: Double)] = [(1, 1, 1.4), (2, 0.42, 0.9), (2.76, 0.28, 0.6), (5.4, 0.12, 0.35), (8.93, 0.05, 0.2)]
        var samples = [Double](repeating: 0, count: count)
        for p in partials {
            let f = 1046.5 * p.ratio
            // exponentialRampToValueAtTime(0.0001, d): gain falls by 1e-4 over d seconds
            let k = log(0.0001 / p.gain) / p.decay
            for i in 0..<count {
                let t = Double(i) / rate
                if t > p.decay + 0.05 { break }
                let env = t < 0.004 ? p.gain * t / 0.004 : p.gain * exp(k * (t - 0.004))
                samples[i] += env * sin(2 * .pi * f * t)
            }
        }
        // One-pole low-pass at 4.2 kHz, then the overall gain of 0.14 (about −17 dBFS peak).
        let a = exp(-2 * .pi * 4200 / rate)
        var y = 0.0
        var pcm = Data(capacity: count * 2)
        for s in samples {
            y = (1 - a) * s + a * y
            let v = Int16(max(-1, min(1, y * 0.14)) * 32767)
            withUnsafeBytes(of: v.littleEndian) { pcm.append(contentsOf: $0) }
        }
        var wav = Data()
        func u32(_ v: UInt32) { withUnsafeBytes(of: v.littleEndian) { wav.append(contentsOf: $0) } }
        func u16(_ v: UInt16) { withUnsafeBytes(of: v.littleEndian) { wav.append(contentsOf: $0) } }
        wav.append(contentsOf: Array("RIFF".utf8)); u32(UInt32(36 + pcm.count)); wav.append(contentsOf: Array("WAVE".utf8))
        wav.append(contentsOf: Array("fmt ".utf8)); u32(16); u16(1); u16(1); u32(44_100); u32(88_200); u16(2); u16(16)
        wav.append(contentsOf: Array("data".utf8)); u32(UInt32(pcm.count)); wav.append(pcm)
        return wav
    }
}
