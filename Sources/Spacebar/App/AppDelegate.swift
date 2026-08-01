import AppKit
import Carbon.HIToolbox
import ScreenCaptureKit
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let model = SwitcherModel()
    private let thumbnailer = Thumbnailer()
    private var overlay: OverlayWindow?
    private var statusItem: NSStatusItem?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        setUpMenuBar()

        // ⌃⌥Space. Not ⌃←/⌃→, which are macOS's own Space switching, and not
        // plain ⌥Space, which types a non-breaking space in most text fields —
        // claiming it globally would quietly break that everywhere.
        Hotkey.shared.onFire = { [weak self] in self?.toggle() }
        Hotkey.shared.register(keyCode: UInt32(kVK_Space),
                               modifiers: UInt32(controlKey | optionKey))

        if !SpacesBridge.isAvailable {
            NSLog("Spacebar: Spaces APIs unavailable on this macOS build")
        }
        Task { await warmUpPermission() }

        // Lets another launcher (or a test) open the switcher without the hotkey.
        if CommandLine.arguments.contains("--show") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { [weak self] in self?.show() }
        }
    }

    // MARK: menu bar

    private func setUpMenuBar() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.button?.image = NSImage(systemSymbolName: "square.grid.2x2",
                                     accessibilityDescription: "Spacebar")
        let menu = NSMenu()
        menu.addItem(withTitle: "Show Spaces  ⌃⌥Space", action: #selector(toggle), keyEquivalent: "")
            .target = self
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit Spacebar", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        item.menu = menu
        statusItem = item
    }

    /// Triggers the Screen Recording prompt once at launch rather than the first
    /// time the switcher opens, so the panel never appears empty while macOS puts
    /// a permission dialog on screen behind it.
    private func warmUpPermission() async {
        _ = try? await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: false)
    }

    // MARK: switcher

    @objc private func toggle() {
        if let overlay, overlay.isVisible { overlay.dismiss(); return }
        show()
    }

    private func show() {
        let spaces = SpacesBridge.spaces()
        model.spaces = spaces
        model.shots = [:]
        model.loading = true
        // Start on the Space you are already looking at.
        model.selection = spaces.firstIndex(where: \.isCurrent) ?? 0

        let panel = overlay ?? OverlayWindow(model: model) { [weak self] space in
            self?.pick(space)
        }
        overlay = panel
        panel.present()

        // Show the frame immediately and fill thumbnails in as they arrive:
        // capturing every window first would leave a blank panel for a beat.
        Task { [weak self] in
            guard let self else { return }
            let ids = Set(spaces.map(\.id))
            let shots = await self.thumbnailer.shots(forSpaces: ids)
            guard panel.isVisible else { return }
            self.model.shots = shots
            self.model.loading = false
        }
    }

    private func pick(_ space: SpacesBridge.Space) {
        overlay?.dismiss()
        guard !space.isCurrent else { return }
        if !SpacesBridge.activate(space) {
            NSLog("Spacebar: could not switch to space \(space.id)")
        }
        // The next open should reflect where windows actually are now.
        thumbnailer.invalidate()
    }
}
