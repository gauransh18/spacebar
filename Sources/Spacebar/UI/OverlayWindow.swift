import AppKit
import SwiftUI

/// The switcher panel: borderless, floating above everything, and present on
/// every Space so the hotkey works wherever you are.
@MainActor
final class OverlayWindow: NSPanel {
    private let model: SwitcherModel
    private var onPick: ((SpacesBridge.Space) -> Void)?
    private var monitor: Any?

    init(model: SwitcherModel, onPick: @escaping (SpacesBridge.Space) -> Void) {
        self.model = model
        self.onPick = onPick
        super.init(contentRect: NSRect(x: 0, y: 0, width: 400, height: 240),
                   styleMask: [.borderless, .nonactivatingPanel],
                   backing: .buffered, defer: false)

        isFloatingPanel = true
        level = .modalPanel
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        hidesOnDeactivate = false
        animationBehavior = .none
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]

        let hosting = NSHostingView(rootView: SwitcherView(model: model, onPick: onPick))
        hosting.sizingOptions = [.preferredContentSize]
        contentView = hosting
    }

    // A borderless panel refuses key status unless told otherwise, and without it
    // there is nowhere for arrow keys to land.
    override var canBecomeKey: Bool { true }

    func present() {
        let screen = SwitcherLayout.activeScreen
        let size = SwitcherLayout.panel(
            count: model.spaces.count,
            screenWidth: screen?.visibleFrame.width ?? 1440
        )
        setContentSize(size)
        contentView?.layoutSubtreeIfNeeded()
        centreOnActiveScreen()
        makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        startWatchingKeys()
    }

    func dismiss() {
        stopWatchingKeys()
        orderOut(nil)
    }

    private func centreOnActiveScreen() {
        guard let visible = SwitcherLayout.activeScreen?.visibleFrame else { return }
        setFrameOrigin(CGPoint(
            x: visible.midX - frame.width / 2,
            y: visible.midY - frame.height / 2
        ))
    }

    // MARK: keys

    private func startWatchingKeys() {
        guard monitor == nil else { return }
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown]) { [weak self] event in
            guard let self else { return event }
            switch event.keyCode {
            case 53:                      // esc
                self.dismiss(); return nil
            case 123, 126:                // left, up
                self.model.move(-1); return nil
            case 124, 125:                // right, down
                self.model.move(1); return nil
            case 36, 76, 49:              // return, keypad enter, space
                if let space = self.model.selectedSpace { self.onPick?(space) }
                return nil
            default:
                // Digits 1-9 jump straight to a desktop.
                if let chars = event.charactersIgnoringModifiers,
                   let digit = Int(chars), digit >= 1, digit <= self.model.spaces.count {
                    self.onPick?(self.model.spaces[digit - 1])
                    return nil
                }
                return event
            }
        }
    }

    private func stopWatchingKeys() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
    }

    /// Clicking away closes it, the way every other switcher behaves.
    override func resignKey() {
        super.resignKey()
        dismiss()
    }
}
