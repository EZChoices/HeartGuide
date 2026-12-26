import AppKit

extension NSScreen {
    var displayID: CGDirectDisplayID? {
        (deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value
    }
}

struct Region {
    let id: CGDirectDisplayID
    let rect: CGRect
}

final class SelectionWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 { (contentView as? SelectionView)?.finish(nil) }
    }

    init(screen: NSScreen, completion: @escaping (Region?) -> Void) {
        super.init(contentRect: screen.frame, styleMask: .borderless, backing: .buffered, defer: false)
        isReleasedWhenClosed = false
        isOpaque = false
        backgroundColor = .clear
        level = .screenSaver
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        let view = SelectionView(frame: CGRect(origin: .zero, size: screen.frame.size))
        view.finish = completion
        view.id = screen.displayID
        contentView = view
    }
}

final class SelectionView: NSView {
    var id: CGDirectDisplayID?
    var finish: (Region?) -> Void = { _ in }
    private var anchor = CGPoint.zero
    private var box = CGRect.zero

    override func resetCursorRects() { addCursorRect(bounds, cursor: .crosshair) }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func mouseDown(with event: NSEvent) {
        anchor = convert(event.locationInWindow, from: nil)
        box = .zero
        needsDisplay = true
    }
    override func mouseDragged(with event: NSEvent) {
        let p = convert(event.locationInWindow, from: nil)
        box = CGRect(x: anchor.x, y: anchor.y, width: p.x-anchor.x, height: p.y-anchor.y)
            .standardized.intersection(bounds)
        needsDisplay = true
    }
    override func mouseUp(with event: NSEvent) {
        mouseDragged(with: event)
        guard let id, let rect = captureRect(box, in: bounds) else { finish(nil); return }
        finish(Region(id: id, rect: rect))
    }
    override func rightMouseDown(with event: NSEvent) { finish(nil) }
    override func draw(_ dirtyRect: NSRect) {
        NSColor.black.withAlphaComponent(0.36).setFill()
        bounds.fill()
        if !box.isEmpty {
            NSColor.clear.setFill()
            box.fill(using: .copy)
            NSColor.systemMint.setStroke()
            let outline = NSBezierPath(rect: box)
            outline.lineWidth = 2
            outline.stroke()
        } else {
            let hint = NSAttributedString(string: "Drag around the reply   ·   Esc to cancel",
                attributes: [.font: NSFont.systemFont(ofSize: 17, weight: .medium),
                             .foregroundColor: NSColor.white])
            let r = CGRect(x: bounds.midX-hint.size().width/2, y: bounds.maxY-100,
                           width: hint.size().width, height: hint.size().height)
            NSColor.black.withAlphaComponent(0.8).setFill()
            NSBezierPath(roundedRect: r.insetBy(dx: -20, dy: -12), xRadius: 14, yRadius: 14).fill()
            hint.draw(in: r)
        }
    }
}
