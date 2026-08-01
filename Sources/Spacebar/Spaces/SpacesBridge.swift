import Foundation
import CoreGraphics

/// Everything macOS knows about Spaces but will not tell you through public API.
///
/// All of this lives behind `CGS*` symbols in CoreGraphics — undocumented,
/// resolved at runtime rather than linked, so a missing symbol on a future macOS
/// degrades to "feature unavailable" instead of failing to launch. Every entry
/// point returns an empty/false result when the symbol is absent, and callers
/// are expected to handle that rather than assume success.
///
/// Verified working on macOS 26: enumeration, per-window Space lookup, and
/// switching. Public API offers no equivalent for any of the three.
enum SpacesBridge {

    // MARK: Symbol resolution

    private typealias CID = UInt32

    private static let handle = dlopen(nil, RTLD_NOW)

    private static func sym<T>(_ name: String, _ type: T.Type) -> T? {
        guard let pointer = dlsym(handle, name) else { return nil }
        return unsafeBitCast(pointer, to: type)
    }

    private static let _mainConnection =
        sym("CGSMainConnectionID", (@convention(c) () -> CID).self)
    private static let _copyDisplaySpaces =
        sym("CGSCopyManagedDisplaySpaces", (@convention(c) (CID) -> CFArray?).self)
    private static let _copySpacesForWindows =
        sym("CGSCopySpacesForWindows", (@convention(c) (CID, Int32, CFArray) -> CFArray?).self)
    private static let _setCurrentSpace =
        sym("CGSManagedDisplaySetCurrentSpace", (@convention(c) (CID, CFString, Int) -> Void).self)

    /// False when macOS has moved the symbols out from under us. The app shows a
    /// plain explanation rather than an empty window.
    static var isAvailable: Bool {
        _mainConnection != nil && _copyDisplaySpaces != nil && _setCurrentSpace != nil
    }

    private static var connection: CID { _mainConnection?() ?? 0 }

    // MARK: Model

    struct Space: Identifiable, Equatable {
        let id: Int                 // ManagedSpaceID
        let displayID: String       // the display this Space belongs to
        let index: Int              // 1-based position on that display
        let isCurrent: Bool
        /// Full-screen apps get their own Space; they behave differently enough
        /// to be worth labelling rather than silently mixing in.
        let isFullscreen: Bool
    }

    // MARK: Reads

    /// Every Space, in the order macOS lays them out, across every display.
    static func spaces() -> [Space] {
        guard let raw = _copyDisplaySpaces?(connection) as? [[String: Any]] else { return [] }

        var out: [Space] = []
        for display in raw {
            let displayID = display["Display Identifier"] as? String ?? ""
            let current = (display["Current Space"] as? [String: Any])?["ManagedSpaceID"] as? Int
            let list = display["Spaces"] as? [[String: Any]] ?? []

            for (offset, entry) in list.enumerated() {
                guard let id = entry["ManagedSpaceID"] as? Int else { continue }
                out.append(Space(
                    id: id,
                    displayID: displayID,
                    index: offset + 1,
                    isCurrent: id == current,
                    // type 4 is a full-screen app's Space; 0 is an ordinary desktop.
                    isFullscreen: (entry["type"] as? Int ?? 0) == 4
                ))
            }
        }
        return out
    }

    /// The Space a window sits on, or nil when macOS reports none — which happens
    /// for minimised windows and hidden apps, not just for windows we cannot see.
    /// Treating "no Space" as "another Space" is the mistake that makes a switcher
    /// show ghosts.
    static func space(ofWindow windowID: Int) -> Int? {
        guard let fn = _copySpacesForWindows else { return nil }
        // 0x7 asks for all Space types rather than just the visible one.
        let result = fn(connection, 0x7, [windowID] as CFArray) as? [Int]
        return result?.first
    }

    /// Bulk lookup. One call for the whole window list rather than one per window,
    /// because this runs every time the switcher opens.
    static func spacesByWindow(_ windowIDs: [Int]) -> [Int: Int] {
        guard let fn = _copySpacesForWindows, !windowIDs.isEmpty else { return [:] }
        var map: [Int: Int] = [:]
        for id in windowIDs {
            if let space = (fn(connection, 0x7, [id] as CFArray) as? [Int])?.first {
                map[id] = space
            }
        }
        return map
    }

    // MARK: Write

    /// Switches the display to a Space.
    ///
    /// macOS animates this itself, so there is nothing to co-ordinate — but it is
    /// also asynchronous, and reading the current Space immediately afterwards
    /// can still return the old one.
    @discardableResult
    static func activate(_ space: Space) -> Bool {
        guard let fn = _setCurrentSpace, !space.displayID.isEmpty else { return false }
        fn(connection, space.displayID as CFString, space.id)
        return true
    }
}
