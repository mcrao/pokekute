import Foundation

/// A short, original synthesized "pi-ka-chu!" chime for break reminders. No recorded audio assets
/// are bundled; the WAV is generated deterministically as 16-bit mono PCM.
enum PikachuChime {
    static let sampleRate = 44_100
    private static let duration = 0.62

    private struct Syllable {
        let start: Double
        let length: Double
        let gain: Double
        let frequency: (Double) -> Double
    }

    // Progress runs 0...1 through each syllable: rising "pi", falling "ka", then a longer "chu".
    private static let syllables: [Syllable] = [
        Syllable(start: 0.00, length: 0.11, gain: 0.55, frequency: { 1150 + 550 * $0 }),
        Syllable(start: 0.12, length: 0.11, gain: 0.50, frequency: { 1750 - 500 * $0 }),
        Syllable(start: 0.24, length: 0.34, gain: 0.60, frequency: { 1050 + 850 * sin($0 * .pi) }),
    ]

    static func wavData() -> Data {
        let frameCount = Int(duration * Double(sampleRate))
        var samples = [Int16](repeating: 0, count: frameCount)
        for syllable in syllables {
            let startIndex = Int(syllable.start * Double(sampleRate))
            let count = Int(syllable.length * Double(sampleRate))
            var phase = 0.0
            for offset in 0..<count where startIndex + offset < frameCount {
                let time = Double(offset) / Double(sampleRate)
                let progress = Double(offset) / Double(max(1, count - 1))
                let vibrato = 45 * sin(2 * .pi * 28 * time)
                let frequency = syllable.frequency(progress) + vibrato
                phase += 2 * .pi * frequency / Double(sampleRate)
                // Quick attack and release keep the syllable clicks out; the tail decays naturally.
                let attack = min(1, time / 0.012)
                let release = min(1, (syllable.length - time) / 0.035)
                let envelope = max(0, min(attack, release)) * pow(1 - progress, 0.35)
                let wave = sin(phase) + 0.28 * sin(2 * phase) + 0.10 * sin(3 * phase)
                let value = max(-1, min(1, wave * envelope * syllable.gain))
                samples[startIndex + offset] = Int16(value * 32767)
            }
        }

        var data = Data()
        func appendASCII(_ string: String) {
            data.append(contentsOf: string.utf8)
        }
        func appendUInt32(_ value: UInt32) {
            var little = value.littleEndian
            withUnsafeBytes(of: &little) { data.append(contentsOf: $0) }
        }
        func appendUInt16(_ value: UInt16) {
            var little = value.littleEndian
            withUnsafeBytes(of: &little) { data.append(contentsOf: $0) }
        }
        let dataSize = UInt32(samples.count * MemoryLayout<Int16>.size)
        appendASCII("RIFF")
        appendUInt32(36 + dataSize)
        appendASCII("WAVE")
        appendASCII("fmt ")
        appendUInt32(16)
        appendUInt16(1) // PCM
        appendUInt16(1) // mono
        appendUInt32(UInt32(sampleRate))
        appendUInt32(UInt32(sampleRate * 2))
        appendUInt16(2) // block align
        appendUInt16(16) // bits per sample
        appendASCII("data")
        appendUInt32(dataSize)
        for sample in samples {
            appendUInt16(UInt16(bitPattern: sample))
        }
        return data
    }
}
