# Spacebar

Every desktop at a glance, with live thumbnails of what is actually on them.

Press **⌃⌥Space**. You get a row of tiles — one per Space — each showing the
windows living there, right now, including the Spaces you are not looking at.
Arrow keys or the mouse to move, Return to switch, digits `1`–`9` to jump
straight to one, Escape to dismiss.

Menu-bar app, no Dock icon, native SwiftUI. macOS 14 and later.

## Why it did not already exist

It turns out it can. macOS has no public API for any of this, so the assumption
is that it is impossible — the closest existing tool only shows *which* Space
you are on, as a number. Three private CoreGraphics Services calls and one
ScreenCaptureKit trick later, it is not:

| Need | How |
|---|---|
| List Spaces | `CGSCopyManagedDisplaySpaces` |
| Which Space a window is on | `CGSCopySpacesForWindows` |
| Switch Space | `CGSManagedDisplaySetCurrentSpace` |
| Photograph an off-Space window | ScreenCaptureKit, see below |

The capture is the part that looks impossible and is not. Two details make it
work, and missing either gives you only the current Space:

- `SCShareableContent.excludingDesktopWindows(_:onScreenWindowsOnly: false)` —
  the default `true` hides everything on other Spaces.
- `SCContentFilter(desktopIndependentWindow:)` — a display-based filter
  composites the live screen, so it too yields only what you are looking at.

`CGWindowListCreateImage` used to do this in a single call. It was obsoleted in
macOS 15, so ScreenCaptureKit is now the only route.

## Honest limitations

- **Private APIs.** `CGS*` is undocumented and can move in any macOS release.
  Every symbol is resolved at runtime, so a future macOS turns features off
  rather than refusing to launch — but it does mean this is not App Store
  material.
- **Screen Recording permission** is required, and the prompt is asked for at
  launch rather than mid-switch so the panel never opens empty behind a dialog.
- **Minimised and hidden windows report no Space at all.** They are excluded
  rather than guessed at; treating "no Space" as "some other Space" is what
  makes a switcher show ghosts.

## Build

```bash
./build.sh release
open dist/Spacebar.app
```

The icon is generated, not drawn — `swift Tools/MakeIcon.swift` after editing it.
