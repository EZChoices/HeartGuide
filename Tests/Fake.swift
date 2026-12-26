import Foundation

@MainActor final class Fake: HeartRenderer, Output {
    var renderIssue: RenderIssue = .unavailable
    var requests = [String]()
    var spoken = [String]()
    var renders = [@MainActor ([Float]?) -> Void]()
    var audio = [@MainActor (End) -> Void]()
    var stops = 0, cancels = 0
    func render(_ text: String, voice: String, completion: @escaping @MainActor ([Float]?) -> Void) {
        precondition(voice == "af_heart")
        requests.append(text)
        renders.append(completion)
    }
    func cancel() { cancels += 1 }
    func stop() { stops += 1 }
    func system(_ text: String, done: @escaping @MainActor (End) -> Void) {
        spoken.append(text)
        audio.append(done)
    }
    func play(_ samples: [Float], done: @escaping @MainActor (End) -> Void) {
        precondition(samples == [0.5])
        audio.append(done)
    }
}

