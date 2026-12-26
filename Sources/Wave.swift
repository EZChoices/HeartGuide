import Foundation

// Input validated by Playback. WAV stays in memory.
@MainActor func wave(_ samples: [Float]) -> Data {
    let bytes = UInt32(samples.count * 2)
    let rate = UInt32(Playback.rate)
    var data = Data("RIFF".utf8)
    func put<T: FixedWidthInteger>(_ n: T) {
        withUnsafeBytes(of: n.littleEndian) { data.append(contentsOf: $0) }
    }
    put(bytes + 36)
    data.append(contentsOf: "WAVEfmt ".utf8)
    put(UInt32(16)); put(UInt16(1)); put(UInt16(1))
    put(rate); put(rate * 2); put(UInt16(2)); put(UInt16(16))
    data.append(contentsOf: "data".utf8)
    put(bytes)
    let pcm = samples.map { Int16($0 * 32767).littleEndian }
    pcm.withUnsafeBytes { data.append(contentsOf: $0) }
    return data
}
