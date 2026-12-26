import AVFoundation

struct VoiceChoice {
    let name: String
    let locale: String
    let quality: AVSpeechSynthesisVoiceQuality
    let id: String

    var label: String {
        let grade = quality == .premium ? "Premium" : quality == .enhanced ? "Enhanced" : "Standard"
        return "\(name) · \(locale) · \(grade)"
    }

    private var priority: Int {
        ["Daniel", "Samantha", "Karen", "Moira", "Tessa", "Rishi"].firstIndex(of: name) ?? 6
    }

    static func ranked(_ voices: [VoiceChoice]) -> [VoiceChoice] {
        voices.filter { $0.locale.hasPrefix("en-") || $0.locale == "en" }.sorted {
            if $0.quality != $1.quality { return $0.quality.rawValue > $1.quality.rawValue }
            return ($0.priority, $0.name, $0.locale, $0.id) < ($1.priority, $1.name, $1.locale, $1.id)
        }
    }

    static func installed() -> [VoiceChoice] {
        ranked(AVSpeechSynthesisVoice.speechVoices().filter {
            !$0.voiceTraits.contains(.isPersonalVoice)
        }.map { VoiceChoice(name: $0.name, locale: $0.language, quality: $0.quality, id: $0.identifier) })
    }
}
