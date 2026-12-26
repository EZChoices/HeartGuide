import AppKit
import AVFoundation
import ScreenCaptureKit

#if !FIXTURE
private enum FrameError: Error { case recognition }
private func readFrame(_ filter: SCContentFilter, _ config: SCStreamConfiguration) async throws -> String {
    try Task.checkCancellation()
    let frame = try await SCScreenshotManager.captureImage(contentFilter: filter, configuration: config)
    try Task.checkCancellation()
    do { return try autoreleasepool { try recognize(frame) } }
    catch { throw FrameError.recognition }
}

#endif

@MainActor
final class Overlay: NSObject, NSApplicationDelegate, NSWindowDelegate, AVSpeechSynthesizerDelegate {
    private enum Mode { case stopped, running, paused }
    private var mode = Mode.stopped
    private let panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 342, height: 288),
                                styleMask: [.titled, .closable, .utilityWindow], backing: .buffered, defer: false)
    private let status = NSTextField(labelWithString: "")
    private lazy var select = button("Select region", "viewfinder", #selector(pick))
    private lazy var start = button("Start", "play.fill", #selector(begin))
    private lazy var pause = button("Pause", "pause.fill", #selector(suspend))
    private lazy var stop = button("Stop", "stop.fill", #selector(reset))
    private lazy var hideReplies = NSButton(checkboxWithTitle: "Hide replies", target: self, action: #selector(changeCover))
    private lazy var reveal = button("Reveal (Esc)", "eye", #selector(revealNow))
    private var cover: ReplyCover?
    private var selectors = [SelectionWindow]()
    private var region: Region?
    private var job: Task<Void, Never>?
    private var reader = PhraseReader()
    private var playback: Playback?
    private let heart = NSButton(checkboxWithTitle: "Use local Heart · English", target: nil, action: nil)
    private let fallback = NSButton(checkboxWithTitle: "Automatic voice fallback is off", target: nil, action: nil)
    private lazy var installedHeart = HeartInstallation.make()

    #if FIXTURE
    private var fixtureBounds: CGRect? = CGRect(x: -1600, y: 80, width: 1600, height: 900)
    private let voices = [VoiceChoice(name: "Fixture", locale: "en", quality: .default, id: "fixture")]
    #else
    private let voices = VoiceChoice.installed()
    #endif
    private let chooser = NSPopUpButton(frame: .zero, pullsDown: false)
    private lazy var preview = button("Preview", "speaker.wave.2", #selector(playPreview))
    private var demo: AVSpeechSynthesizer?
    private var selectedVoice: AVSpeechSynthesisVoice? {
        let index = chooser.indexOfSelectedItem
        guard voices.indices.contains(index) else { return nil }
        return AVSpeechSynthesisVoice(identifier: voices[index].id)
    }

    @objc private func playPreview() {
        guard mode == .stopped, let voice = selectedVoice else { return }
        if demo != nil { stopPreview(); return }
        let line = AVSpeechUtterance(string: "Here’s a quick example. How does this voice sound to you?")
        line.voice = voice
        demo = AVSpeechSynthesizer()
        demo?.delegate = self
        preview.title = "End"
        demo?.speak(line)
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor [weak self] in
            guard self?.demo === synthesizer else { return }
            self?.demo = nil
            self?.preview.title = "Preview"
        }
    }

    @objc private func stopPreview() {
        demo?.delegate = nil
        preview.title = "Preview"
        demo?.stopSpeaking(at: .immediate)
        demo = nil
        stop.isEnabled = region != nil
    }

    private func button(_ title: String, _ icon: String, _ action: Selector) -> NSButton {
        let b = NSButton(title: title, target: self, action: action)
        b.image = NSImage(systemSymbolName: icon, accessibilityDescription: nil)
        b.imagePosition = .imageLeading
        b.bezelStyle = .rounded
        return b
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        panel.title = "HeartGuide"
        panel.delegate = self
        panel.isRestorable = false
        panel.isReleasedWhenClosed = false
        panel.hidesOnDeactivate = false
        panel.level = CoverStack.idle
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.isMovableByWindowBackground = true
        let view = panel.contentView!
        select.frame = NSRect(x: 12, y: 243, width: 318, height: 34)
        status.frame = NSRect(x: 16, y: 48, width: 310, height: 40)
        status.alignment = .center
        status.maximumNumberOfLines = 2
        status.lineBreakMode = .byWordWrapping
        status.font = .systemFont(ofSize: 13, weight: .medium)
        chooser.frame = NSRect(x: 12, y: 204, width: 213, height: 32)
        chooser.font = .systemFont(ofSize: 12)
        chooser.target = self
        chooser.action = #selector(stopPreview)
        for voice in voices {
            let label = voice.label
            var title = label
            var number = 1
            while chooser.item(withTitle: title) != nil {
                number += 1
                title = "\(label) (\(number))"
            }
            chooser.addItem(withTitle: title)
        }
        if voices.isEmpty { chooser.addItem(withTitle: "No English voices") }
        chooser.selectItem(at: 0)
        chooser.setAccessibilityLabel("English voice")
        preview.frame = NSRect(x: 225, y: 204, width: 105, height: 32)
        hideReplies.frame = NSRect(x: 16, y: 96, width: 155, height: 34)
        hideReplies.state = .off
        hideReplies.toolTip = "Experimental. Covered text may stop updating. Clicks pass through."
        reveal.frame = NSRect(x: 174, y: 96, width: 156, height: 34)
        reveal.keyEquivalent = "\u{1b}"
        reveal.keyEquivalentModifierMask = []
        reveal.setAccessibilityLabel("Reveal replies")
        reveal.toolTip = "Remove the cover immediately. Escape works when this panel has focus."
        heart.frame = NSRect(x: 16, y: 166, width: 315, height: 30)
        heart.state = installedHeart == nil ? .off : .on
        if installedHeart == nil { heart.title = "Heart unavailable · Start disabled" }
        heart.toolTip = "Preview uses the selected system voice only."
        fallback.frame = NSRect(x: 16, y: 136, width: 315, height: 30)
        fallback.state = .off
        fallback.toolTip = "Reading pauses on a voice failure."
        view.addSubview(fallback)
        view.addSubview(heart)
        view.addSubview(hideReplies)
        view.addSubview(reveal)
        view.addSubview(chooser)
        view.addSubview(preview)
        view.addSubview(select)
        view.addSubview(status)
        for (i,b) in [start,pause,stop].enumerated() {
            b.frame = NSRect(x: 12+106*i, y: 10, width: 106, height: 34)
            view.addSubview(b)
        }
        start.bezelColor = .controlAccentColor
        update(.stopped, "Choose the area containing the reply.")
        #if !FIXTURE
        panel.center()
        panel.makeKeyAndOrderFront(nil)
        NSApp.activate()
        NotificationCenter.default.addObserver(self, selector: #selector(displayChanged),
            name: NSApplication.didChangeScreenParametersNotification, object: nil)
        for event in [NSWorkspace.screensDidSleepNotification, NSWorkspace.willSleepNotification,
                      NSWorkspace.sessionDidResignActiveNotification] {
            NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(displayChanged),
                name: event, object: nil)
        }
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(spaceChanged),
            name: NSWorkspace.activeSpaceDidChangeNotification, object: nil)
        #endif
    }

    private func update(_ state: Mode, _ message: String) {
        mode = state
        status.stringValue = message
        heart.isEnabled = state == .stopped && installedHeart != nil
        fallback.isEnabled = false
        chooser.isEnabled = state == .stopped && !voices.isEmpty
        preview.isEnabled = state == .stopped && !voices.isEmpty
        select.isEnabled = state == .stopped
        if let rect = region?.rect {
            select.title = "Change region  ·  \(Int(rect.width)) × \(Int(rect.height)) pt"
        } else { select.title = "Select region" }
        start.title = state == .paused ? "Resume" : "Start"
        start.isEnabled = region != nil && state != .running && !voices.isEmpty
        #if !FIXTURE
        if installedHeart == nil {start.isEnabled=false}
        #endif
        pause.isEnabled = state == .running
        stop.isEnabled = region != nil
        hideReplies.isEnabled = region != nil
        reveal.isEnabled = cover != nil
    }

    @objc private func revealNow() {
        hideReplies.state = .off
        cover?.orderOut(nil)
        cover = nil
        panel.level = CoverStack.idle
        reveal.isEnabled = false
    }

    @objc private func changeCover() {
        if hideReplies.state != .on { revealNow(); return }
        if mode != .stopped { _ = applyCover() }
    }

    // Before Start the checkbox only arms the cover. Resume keeps an existing cover.
    private func applyCover() -> Bool {
        guard hideReplies.state == .on else { revealNow(); return true }
        guard let area = region else { revealNow(); return false }
        #if FIXTURE
        let bounds = fixtureBounds
        #else
        let bounds = NSScreen.screens.first { $0.displayID == area.id }?.frame
        #endif
        guard let bounds, let frame = coverFrame(area.rect, in: bounds) else {
            fail("Display or region changed. Select again.")
            return false
        }
        if cover?.frame != frame {
            cover?.orderOut(nil)
            cover = ReplyCover(rect: frame)
        }
        // Raise escape controls before presenting the mask, even when paused.
        panel.level = CoverStack.controls
        reveal.isEnabled = true
        #if !FIXTURE
        cover?.orderFrontRegardless()
        panel.orderFrontRegardless()
        #endif
        return true
    }

    private func fail(_ message: String) {
        reset()
        status.stringValue = message
    }

    // A voice failure must not expose a hidden reply. The failed session has
    // already discarded its audio and queue. Resume starts a fresh reading.
    private func bindPlayback(_ session: Playback) {
        playback = session
        session.onFailure = { [weak self, weak session] in
            guard let self, let session, self.playback === session else { return }
            self.job?.cancel()
            self.job = nil
            self.playback = nil
            self.reader = PhraseReader()
            self.update(.paused, (session.issue ?? "Voice failed") + ". Paused.\nResume reads the area again.")
        }
    }

    private func selected(_ choice: Region?) {
        revealNow()
        if let choice { region = choice }
        update(.stopped, choice == nil ? "Selection cancelled." : "Ready. Press Start to read.")
    }

    @objc private func pick() {
        guard mode == .stopped else { return }
        revealNow()
        stopPreview()
        panel.orderOut(nil)
        selectors = NSScreen.screens.map { screen in
            SelectionWindow(screen: screen) { [weak self] choice in
                guard let self else { return }
                self.finishSelection()
                self.selected(choice)
            }
        }
        selectors.forEach { $0.makeKeyAndOrderFront(nil) }
    }

    private func finishSelection() {
        selectors.forEach { $0.orderOut(nil) }
        selectors.removeAll()
        panel.makeKeyAndOrderFront(nil)
    }

    @objc private func begin() {
        guard let region, mode != .running else { return }
        guard applyCover() else { return }
        #if FIXTURE
        playback?.resume()
        update(.running, "Synthetic fixture")
        #else
        stopPreview()
        guard installedHeart != nil else {fail("Heart unavailable.");return}
        guard let voice = selectedVoice else { fail("Choose an available English voice."); return }
        if let playback {
            playback.resume()
            guard !playback.stopped else { return }
        } else {
            let session = Playback(output: Device(voice), heart: heart.state == .on ? installedHeart : nil)
            bindPlayback(session)
        }
        update(.running, "Starting screen capture…")
        job = Task { [weak self] in await self?.run(region) }
        #endif
    }

    #if !FIXTURE
    private func run(_ area: Region) async {
        do {
            try Task.checkCancellation()
            let content = try await SCShareableContent.excludingDesktopWindows(true, onScreenWindowsOnly: true)
            try Task.checkCancellation()
            guard let display = content.displays.first(where: { $0.displayID == area.id }),
                  let own = content.applications.first(where: { $0.processID == ProcessInfo.processInfo.processIdentifier })
            else { fail("Display or app unavailable. Select again."); return }
            // The cover and controls share our process. Whether the source app keeps
            // rendering beneath an excluded opaque window requires a live test.
            let filter = SCContentFilter(display: display, excludingApplications: [own], exceptingWindows: [])
            let config = SCStreamConfiguration()
            config.sourceRect = area.rect
            let scale = CGFloat(filter.pointPixelScale)
            config.width = Int(area.rect.width * scale)
            config.height = Int(area.rect.height * scale)
            config.showsCursor = false
            config.capturesAudio = false
            guard let playback else { return }
            let clock = ContinuousClock()
            while !Task.isCancelled {
                let deadline = clock.now.advanced(by: .milliseconds(PhraseReader.intervalMS))
                let text = try await readFrame(filter, config)
                try Task.checkCancellation()
                playback.observe(text,reader:&reader)
                guard !playback.stopped else { return }
                status.stringValue = playback.status
                try await clock.sleep(until: deadline)
            }
        } catch {
            guard !Task.isCancelled else { return }
            if error is FrameError {
                fail("Text recognition failed. Select a smaller area.")
            } else {
                fail("Capture failed (code \((error as NSError).code)). Check access and reselect.")
            }
        }
    }

    #else
    // Only compiled into the offline harness. Never order any window on screen.
    func verifyControls() {
        let note = Notification(name: NSApplication.didFinishLaunchingNotification)
        applicationDidFinishLaunching(note)
        let area = Region(id: 77, rect: CGRect(x: 20, y: 40, width: 400, height: 80))
        func cleared() {
            precondition(cover == nil && !reveal.isEnabled && hideReplies.state == .off)
            precondition(panel.level == CoverStack.idle)
            precondition(mode == .stopped && region == nil && !start.isEnabled && !panel.isVisible)
        }
        func arm() {
            selected(area)
            hideReplies.state = .on
            changeCover()
            precondition(cover == nil && !reveal.isEnabled)
        }
        cleared()
        precondition(!heart.isEnabled && heart.state == .off && fallback.state == .off)
        selected(area)
        begin()
        precondition(mode == .running && cover == nil && !select.isEnabled)
        reset()
        print("PASS default off and ordinary Start/Stop")
        arm()
        begin()
        let fake = Fake()
        let session = Playback(output: fake, heart: fake)
        playback = session
        session.enqueue("Synthetic test.")
        fake.renders[0]([0.5])
        let mask = cover!
        precondition(mask.frame == CGRect(x: -1580, y: 860, width: 400, height: 80))
        precondition(!mask.isVisible && !mask.canBecomeKey && !mask.canBecomeMain)
        precondition(mask.isOpaque && mask.ignoresMouseEvents && !mask.hasShadow)
        precondition(mask.level.rawValue == NSWindow.Level.screenSaver.rawValue + 1)
        precondition(panel.level.rawValue == mask.level.rawValue + 1 && reveal.isEnabled && stop.isEnabled)
        precondition(panel.level.rawValue < Int(CGWindowLevelForKey(.assistiveTechHighWindow)))
        print("PASS configured levels: floating \(NSWindow.Level.floating.rawValue), screenSaver \(NSWindow.Level.screenSaver.rawValue), mask \(mask.level.rawValue), panel \(panel.level.rawValue)")
        precondition(reveal.keyEquivalent == "\u{1b}" && reveal.keyEquivalentModifierMask.isEmpty)
        print("PASS display conversion, passive cover and Reveal configuration")
        suspend()
        precondition(fake.stops == 1 && fake.cancels == 1)
        precondition(mode == .paused && cover === mask && panel.level == CoverStack.controls)
        begin()
        precondition(cover === mask && mode == .running)
        fake.renders[1]([0.5])
        precondition(reveal.sendAction(reveal.action, to: reveal.target))
        precondition(cover == nil && hideReplies.state == .off && mode == .running)
        precondition(fake.stops == 1 && !session.stopped)
        fake.audio[0](.interrupted)
        precondition(!session.stopped)
        fake.audio[1](.drained)
        print("PASS Reveal retains playback and stale pre-pause callback is ignored")
        precondition(panel.level == CoverStack.idle && !reveal.isEnabled)
        hideReplies.state = .on
        changeCover()
        precondition(cover != nil)
        suspend()
        hideReplies.state = .off
        changeCover()
        precondition(cover == nil && mode == .paused)
        begin()
        precondition(cover == nil)
        reset()
        cleared()
        print("PASS pause, resume, Reveal button action and live toggle")
        arm()
        selected(nil)
        precondition(hideReplies.state == .off && region?.rect == area.rect)
        arm()
        selected(Region(id: 77, rect: CGRect(x: 50, y: 60, width: 200, height: 70)))
        precondition(hideReplies.state == .off && region?.rect.minX == 50)
        reset()
        print("PASS cancelled selection and replacement disarm hiding")
        arm()
        begin()
        suspend()
        precondition(stop.sendAction(stop.action, to: stop.target))
        cleared()
        selected(area)
        begin()
        hideReplies.state = .on
        changeCover()
        precondition(cover?.level == CoverStack.mask && panel.level == CoverStack.controls)
        suspend()
        precondition(reveal.sendAction(reveal.action, to: reveal.target))
        precondition(mode == .paused && panel.level == CoverStack.idle && cover == nil)
        reset()
        cleared()
        print("PASS covered Stop button, mid-read elevation and paused Reveal restore panel level")
        for end in [reset, { self.fail("Synthetic error") }, { self.displayChanged(note) },
                    { self.spaceChanged(note) }, { self.applicationWillTerminate(note) }] {
            arm()
            begin()
            precondition(cover != nil)
            let backend = Fake()
            let active = Playback(output: backend, heart: backend)
            playback = active
            active.enqueue("Example.")
            active.enqueue("Later.")
            end()
            backend.renders[0]([0.5])
            precondition(active.stopped && backend.audio.isEmpty && active.waiting == 0)
            cleared()
        }
        print("PASS covered Stop, error, display/sleep handler, Space change and termination")
        for useReveal in [false,true] {
            arm()
            begin()
            let masked = cover!
            let backend = Fake()
            backend.renderIssue = .symbols
            let active = Playback(output: backend, heart: backend)
            bindPlayback(active)
            active.enqueue("PrivateCanarySynthetic")
            active.enqueue("Next.")
            backend.renders[0](nil)
            precondition(mode == .paused && cover === masked && start.isEnabled && reveal.isEnabled)
            precondition(active.stopped && active.waiting == 0 && playback == nil && backend.spoken.isEmpty)
            precondition(!status.stringValue.contains("PrivateCanarySynthetic") && status.stringValue.contains("Unsupported"))
            backend.renders[0]([0.5])
            precondition(backend.audio.isEmpty)
            if useReveal {
                precondition(reveal.sendAction(reveal.action, to: reveal.target))
                precondition(cover == nil && mode == .paused)
            }
            precondition(stop.sendAction(stop.action, to: stop.target))
            cleared()
        }
        print("PASS failed Heart session retains cover, clears queue, blocks stale audio, permits Reveal and Stop")
        fixtureBounds = CGRect(x: 0, y: 0, width: 100, height: 100)
        arm()
        begin()
        cleared()
        fixtureBounds = nil
        arm()
        begin()
        cleared()
        print("PASS out-of-bounds region and missing display")
    }
    #endif

    @objc private func suspend() {
        job?.cancel()
        job = nil
        reader.interrupt()
        playback?.pause()
        update(.paused, "Paused. Resume restarts the current phrase.")
    }

    @objc private func reset() {
        revealNow()
        job?.cancel()
        job = nil
        stopPreview()
        playback?.stop()
        playback = nil
        reader = PhraseReader()
        region = nil
        update(.stopped, "Stopped. Select a region to begin.")
    }

    @objc private func spaceChanged(_ note: Notification) {
        displayChanged(note)
    }
    @objc private func displayChanged(_ note: Notification) {
        if !selectors.isEmpty { finishSelection() }
        reset()
    }
    func windowWillClose(_ notification: Notification) {
        reset()
        NSApp.terminate(nil)
    }
    func applicationWillTerminate(_ notification: Notification) { reset() }
}

MainActor.assumeIsolated {
    let application = NSApplication.shared
    let overlay = Overlay()
    #if FIXTURE
    overlay.verifyControls()
    #else
    application.delegate = overlay
    withExtendedLifetime(overlay) { application.run() }
    #endif
}
