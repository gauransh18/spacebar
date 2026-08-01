import AppKit

// The delegate is main-actor isolated, so the entry point has to be too.
@MainActor
private func launch() {
    let app = NSApplication.shared
    let delegate = AppDelegate()
    app.delegate = delegate
    // Held for the process lifetime; NSApplication only keeps a weak delegate.
    objc_setAssociatedObject(app, "spacebar.delegate", delegate, .OBJC_ASSOCIATION_RETAIN)
    app.run()
}

MainActor.assumeIsolated { launch() }
