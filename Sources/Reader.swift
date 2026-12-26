import Foundation
import Vision

// Both input and output are local to a single display. AppKit's origin is bottom left.
func captureRect(_ drag: CGRect, in bounds: CGRect) -> CGRect? {
    let r = drag.standardized.intersection(bounds)
    guard r.width >= 48, r.height >= 20 else { return nil }
    return CGRect(x: r.minX - bounds.minX, y: bounds.maxY - r.maxY,
                  width: r.width, height: r.height).integral
}

func recognize(_ image: CGImage) throws -> String {
    let request = VNRecognizeTextRequest()
    request.recognitionLevel = .accurate
    request.recognitionLanguages = ["en-US"]
    request.usesLanguageCorrection = true
    try VNImageRequestHandler(cgImage: image).perform([request])
    return (request.results ?? []).compactMap { observation -> String? in
        guard let best = observation.topCandidates(1).first, best.confidence >= 0.4 else { return nil }
        return best.string
    }.joined(separator: "\n")
}

