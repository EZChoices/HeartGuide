# Privacy and control

The live reader uses direct ScreenCaptureKit access without the macOS content picker. Screen & System Audio Recording and any direct-access approval may cover much more than the selected rectangle and may persist after quit. A new build identity may require fresh approval. The rectangle is enforced by the application. Treat capture permission as sensitive.

The app enumerates shareable content to locate the display and exclude its own windows. It requests images using a source rectangle, with audio capture disabled. Other apps, popups or notifications in that area can be recognized and spoken aloud. The cover passes clicks through. It cannot protect against other screen recorders, reflections, bystanders or content changes. Do not select sensitive material.

Vision processes images locally. The reader holds recognized text, queued phrases and audio in memory. It queries macOS Dictionary Services for individual words and sends text and pronunciation hints to the bundled worker over local pipes. The worker returns PCM for playback. The reader has no intended recording, transcript log, telemetry, remote synthesis or upload feature. The app sandbox requests no network entitlement. This is a source description, not an audit of the OS, crash reporting, third-party binaries or system voices. Build and test commands run with normal developer privileges outside the app sandbox.

Stop before moving windows or changing tasks. Quit and revoke recording and direct access in macOS Privacy & Security when no longer needed. Removing the app alone may leave approvals in place. To roll back a local trial, remove only its build and separately supplied inputs if no longer needed.

Use synthetic fixtures only for tests. The internal hints helper emits transient pronunciation hints through stdout to the scorer. Do not archive, publish or paste this output. Keep screenshots, voice recordings, crash reports, identifiers and local paths out of issues and commits.
