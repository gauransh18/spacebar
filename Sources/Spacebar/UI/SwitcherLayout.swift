import CoreGraphics
import AppKit

/// Panel geometry, computed in one place.
///
/// The window and the SwiftUI view have to agree on the size *before* anything
/// is drawn. Asking `NSHostingView` for its `fittingSize` returns a stale value
/// at present-time, which sized the panel to a few hundred points and clipped
/// every tile past the third.
enum SwitcherLayout {
    static let padding: CGFloat = 26
    static let gap: CGFloat = 14
    static let captionHeight: CGFloat = 34
    static let labelHeight: CGFloat = 26

    /// Tiles shrink so the row always fits the screen; seven at a fixed width is
    /// wider than a laptop display.
    static func tile(count: Int, screenWidth: CGFloat) -> CGSize {
        let usable = screenWidth * 0.86 - padding * 2
        let n = CGFloat(max(1, count))
        let width = min(260, max(112, (usable - (n - 1) * gap) / n))
        return CGSize(width: width, height: (width * 0.63).rounded())
    }

    static func panel(count: Int, screenWidth: CGFloat) -> CGSize {
        let t = tile(count: count, screenWidth: screenWidth)
        let n = CGFloat(max(1, count))
        return CGSize(
            width: n * t.width + (n - 1) * gap + padding * 2,
            height: t.height + labelHeight + captionHeight + padding * 2
        )
    }

    /// The screen the pointer is on, which is where the panel should appear.
    static var activeScreen: NSScreen? {
        NSScreen.screens.first { $0.frame.contains(NSEvent.mouseLocation) } ?? NSScreen.main
    }
}
