import AppKit
import CoreGraphics
import ScreenCaptureKit

/// Captures a picture of each window, including windows sitting on Spaces you
/// are not currently looking at.
///
/// Two things make this work, and neither is obvious:
///
///   * `SCShareableContent.excludingDesktopWindows(_:onScreenWindowsOnly: false)`
///     — the default `true` only ever admits the current Space.
///   * `SCContentFilter(desktopIndependentWindow:)` — a display-based filter
///     composites the live screen, so it also only yields the current Space.
///
/// `CGWindowListCreateImage` used to do this in one call and was obsoleted in
/// macOS 15, so ScreenCaptureKit is now the only route.
@MainActor
final class Thumbnailer {

    struct Shot {
        let windowID: UInt32
        let owner: String
        let title: String
        let image: NSImage
        let frame: CGRect
    }

    /// Captures cost real time, so a switcher that re-shot everything on every
    /// keypress would feel broken. Shots are reused until they go stale.
    private var cache: [UInt32: (shot: Shot, taken: Date)] = [:]
    private static let staleAfter: TimeInterval = 4

    /// Thumbnails are rendered small; capturing at full resolution wastes most
    /// of the work.
    private static let targetWidth = 480

    func invalidate() { cache.removeAll() }

    /// Windows worth showing, grouped by the Space they live on.
    ///
    /// Filters out the furniture: zero-size windows, menu-bar strips, and the
    /// panel-sized slivers apps keep around. Without this the grid fills with
    /// 1512x33 fragments that look like bugs.
    func shots(forSpaces spaceIDs: Set<Int>) async -> [Int: [Shot]] {
        guard let content = try? await SCShareableContent.excludingDesktopWindows(
            false, onScreenWindowsOnly: false
        ) else { return [:] }

        let candidates = content.windows.filter { window in
            guard window.isOnScreen || true else { return false }
            guard window.frame.width >= 200, window.frame.height >= 120 else { return false }
            guard window.windowLayer == 0 else { return false }          // normal windows only
            guard let app = window.owningApplication else { return false }
            guard app.bundleIdentifier != Bundle.main.bundleIdentifier else { return false }
            return true
        }

        let spaceByWindow = SpacesBridge.spacesByWindow(candidates.map { Int($0.windowID) })

        var grouped: [Int: [Shot]] = [:]
        for window in candidates {
            guard let space = spaceByWindow[Int(window.windowID)],
                  spaceIDs.contains(space) else { continue }
            guard let shot = await capture(window) else { continue }
            grouped[space, default: []].append(shot)
        }

        // Biggest window first: it is almost always the one that identifies the
        // Space at a glance.
        for key in grouped.keys {
            grouped[key]?.sort { $0.frame.width * $0.frame.height > $1.frame.width * $1.frame.height }
        }

        prune(keeping: Set(candidates.map(\.windowID)))
        return grouped
    }

    // MARK: private

    private func capture(_ window: SCWindow) async -> Shot? {
        if let cached = cache[window.windowID],
           Date().timeIntervalSince(cached.taken) < Self.staleAfter {
            return cached.shot
        }

        let scale = min(1, CGFloat(Self.targetWidth) / max(window.frame.width, 1))
        let config = SCStreamConfiguration()
        config.width = max(1, Int(window.frame.width * scale))
        config.height = max(1, Int(window.frame.height * scale))
        config.showsCursor = false
        config.ignoreGlobalClipSingleWindow = true

        guard let cg = try? await SCScreenshotManager.captureImage(
            contentFilter: SCContentFilter(desktopIndependentWindow: window),
            configuration: config
        ) else { return nil }

        // A window that composites to nothing produces a transparent image. Better
        // to drop it than to show an empty tile that reads as a broken capture.
        guard Self.hasContent(cg) else { return nil }

        let shot = Shot(
            windowID: window.windowID,
            owner: window.owningApplication?.applicationName ?? "",
            title: window.title ?? "",
            image: NSImage(cgImage: cg, size: NSSize(width: cg.width, height: cg.height)),
            frame: window.frame
        )
        cache[window.windowID] = (shot, Date())
        return shot
    }

    private func prune(keeping ids: Set<UInt32>) {
        cache = cache.filter { ids.contains($0.key) }
    }

    /// Rejects fully transparent and flat single-colour images. Checking merely
    /// for non-zero bytes passes an opaque black window, which is exactly what an
    /// unrenderable window looks like.
    private static func hasContent(_ image: CGImage) -> Bool {
        guard let data = image.dataProvider?.data,
              let bytes = CFDataGetBytePtr(data) else { return false }
        let length = CFDataGetLength(data)
        guard length > 4 else { return false }

        var lowest = 255, highest = 0, transparent = 0, samples = 0
        let step = max(4, (length / 6000) & ~3)
        var index = 0
        while index + 3 < length {
            let value = Int(bytes[index])
            lowest = min(lowest, value)
            highest = max(highest, value)
            if bytes[index + 3] == 0 { transparent += 1 }
            samples += 1
            index += step
        }
        guard samples > 0 else { return false }
        if Double(transparent) / Double(samples) > 0.9 { return false }
        return (highest - lowest) >= 8
    }
}
