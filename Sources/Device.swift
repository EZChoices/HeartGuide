import AVFoundation


@MainActor final class Device: NSObject, Output, AVSpeechSynthesizerDelegate, AVAudioPlayerDelegate {
    private let voice: AVSpeechSynthesisVoice
    private var synth: AVSpeechSynthesizer?
    private var player: AVAudioPlayer?
    private var callback: (@MainActor (End) -> Void)?
    init(_ voice: AVSpeechSynthesisVoice) { self.voice = voice }

    func system(_ text: String, done: @escaping @MainActor (End) -> Void) {
        let s = AVSpeechSynthesizer()
        synth = s
        s.delegate = self
        let line = AVSpeechUtterance(string: text)
        line.voice = voice
        callback = done
        s.speak(line)
    }

    func play(_ samples: [Float], done: @escaping @MainActor (End) -> Void) {
        guard let p = try? AVAudioPlayer(data: wave(samples)), p.prepareToPlay() else {
            done(.prepareError)
            return
        }
        callback = done
        player = p
        p.delegate = self
        if !p.play() { complete(p, .rejected) }
    }

    func stop() {
        callback = nil
        synth?.delegate = nil
        player?.delegate = nil
        synth?.stopSpeaking(at: .immediate)
        player?.stop()
        synth = nil
        player = nil
    }

    private func complete(_ sender: AnyObject, _ result: End) {
        guard sender === synth || sender === player else { return }
        let done = callback
        stop()
        done?(result)
    }
    nonisolated func speechSynthesizer(_ s: AVSpeechSynthesizer, didFinish line: AVSpeechUtterance) {
        Task { @MainActor [weak self] in self?.complete(s, .drained) }
    }
    nonisolated func speechSynthesizer(_ s: AVSpeechSynthesizer, didCancel line: AVSpeechUtterance) {
        Task { @MainActor [weak self] in self?.complete(s, .interrupted) }
    }
    nonisolated func audioPlayerDidFinishPlaying(_ p: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor [weak self] in self?.complete(p, flag ? .drained : .interrupted) }
    }
    nonisolated func audioPlayerDecodeErrorDidOccur(_ p: AVAudioPlayer, error: Error?) {
        Task { @MainActor [weak self] in self?.complete(p, .decodeError) }
    }
}
