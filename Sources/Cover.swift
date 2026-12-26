import AppKit

// A region is display-local, top-left based. AppKit windows use global bottom-left points.
func coverFrame(_ rect: CGRect, in display: CGRect) -> CGRect? {
    guard rect.width >= 48, rect.height >= 20,
          CGRect(origin: .zero, size: display.size).contains(rect) else { return nil }
    return CGRect(x: display.minX + rect.minX, y: display.maxY - rect.maxY,
                  width: rect.width, height: rect.height)
}

// Use a fixed stack above ordinary overlays and screenSaver-level peers.
// Do not race other apps for frontmost order or use reserved window levels.
enum CoverStack {
    static let idle = NSWindow.Level(rawValue: NSWindow.Level.floating.rawValue + 1)
    static let mask = NSWindow.Level(rawValue: NSWindow.Level.screenSaver.rawValue + 1)
    static let controls = NSWindow.Level(rawValue: mask.rawValue + 1)
}

@MainActor
final class ReplyCover: NSWindow {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }

    init(rect: CGRect) {
        super.init(contentRect: rect, styleMask: .borderless, backing: .buffered, defer: true)
        isReleasedWhenClosed = false
        isRestorable = false
        isOpaque = true
        backgroundColor = .black
        hasShadow = false
        ignoresMouseEvents = true
        isMovable = false
        hidesOnDeactivate = false
        animationBehavior = .none
        collectionBehavior = [.fullScreenAuxiliary, .ignoresCycle, .transient]
        level = CoverStack.mask
    }
}
