import SwiftUI

@MainActor
@Observable
final class SwitcherModel {
    var spaces: [SpacesBridge.Space] = []
    var shots: [Int: [Thumbnailer.Shot]] = [:]
    var selection = 0
    var loading = true

    var selectedSpace: SpacesBridge.Space? {
        spaces.indices.contains(selection) ? spaces[selection] : nil
    }

    func move(_ delta: Int) {
        guard !spaces.isEmpty else { return }
        selection = (selection + delta + spaces.count) % spaces.count
    }
}

struct SwitcherView: View {
    @Bindable var model: SwitcherModel
    var onPick: (SpacesBridge.Space) -> Void

    private var tile: CGSize {
        SwitcherLayout.tile(
            count: model.spaces.count,
            screenWidth: SwitcherLayout.activeScreen?.visibleFrame.width ?? 1440
        )
    }

    var body: some View {
        VStack(spacing: 10) {
            if model.spaces.isEmpty && !model.loading {
                empty
            } else {
                grid
                caption
            }
        }
        .padding(SwitcherLayout.padding)
        .background(
            ZStack {
                // Opaque enough to read against a busy desktop; the material
                // alone let everything behind it bleed through.
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .fill(.ultraThinMaterial)
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .fill(.black.opacity(0.82))
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .strokeBorder(.white.opacity(0.14))
            }
            .shadow(color: .black.opacity(0.5), radius: 40, y: 18)
        )
    }

    private var grid: some View {
        HStack(spacing: SwitcherLayout.gap) {
            ForEach(Array(model.spaces.enumerated()), id: \.element.id) { index, space in
                SpaceTile(
                    space: space,
                    shots: model.shots[space.id] ?? [],
                    size: tile,
                    selected: index == model.selection,
                    loading: model.loading
                )
                .onTapGesture { onPick(space) }
                .onHover { if $0 { model.selection = index } }
            }
        }
    }

    private var caption: some View {
        HStack(spacing: SwitcherLayout.gap) {
            key("←"); key("→")
            Text("move")
            key("↩")
            Text("switch")
            key("esc")
            Text("close")
        }
        .font(.system(size: 11, weight: .medium))
        .foregroundStyle(.white.opacity(0.55))
    }

    private func key(_ label: String) -> some View {
        Text(label)
            .font(.system(size: 10, weight: .semibold, design: .rounded))
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(RoundedRectangle(cornerRadius: 5).fill(.white.opacity(0.14)))
            .foregroundStyle(.white.opacity(0.8))
    }

    private var empty: some View {
        VStack(spacing: 8) {
            Text("No Spaces found")
                .font(.system(size: 15, weight: .semibold))
            Text(SpacesBridge.isAvailable
                 ? "Add a desktop in Mission Control and try again."
                 : "This macOS build moved the Spaces APIs Spacebar relies on.")
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
        }
        .foregroundStyle(.white)
        .frame(width: 320, height: 120)
    }
}

private struct SpaceTile: View {
    let space: SpacesBridge.Space
    let shots: [Thumbnailer.Shot]
    let size: CGSize
    let selected: Bool
    let loading: Bool

    var body: some View {
        VStack(spacing: 8) {
            ZStack {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(.white.opacity(0.06))

                if !shots.isEmpty {
                    stack
                } else if loading {
                    ProgressView().controlSize(.small).tint(.white.opacity(0.5))
                } else {
                    // An empty desktop is a normal thing to have, so say so
                    // rather than leaving a blank rectangle that reads as failure.
                    Text("Empty")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.white.opacity(0.35))
                }
            }
            .frame(width: size.width, height: size.height)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(selected ? .white.opacity(0.9) : .white.opacity(0.12),
                                  lineWidth: selected ? 2.5 : 1)
            )
            .shadow(color: .black.opacity(selected ? 0.5 : 0), radius: 14, y: 6)
            .scaleEffect(selected ? 1.0 : 0.97)
            .animation(.spring(response: 0.24, dampingFraction: 0.8), value: selected)

            label
        }
    }

    /// The windows on this Space, fanned out. Three is enough to recognise a
    /// desktop; more turns the tile into noise.
    private var stack: some View {
        ZStack {
            ForEach(Array(shots.prefix(3).enumerated().reversed()), id: \.element.windowID) { index, shot in
                Image(nsImage: shot.image)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(maxWidth: size.width - 26, maxHeight: size.height - 26)
                    .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                    .shadow(color: .black.opacity(0.35), radius: 5, y: 2)
                    .rotationEffect(.degrees(Double(index) * 2.2 - 2.2))
                    .offset(x: CGFloat(index) * 11 - 11, y: CGFloat(index) * 7 - 7)
                    .zIndex(Double(-index))
            }
        }
    }

    private var label: some View {
        HStack(spacing: 6) {
            if space.isCurrent {
                Circle().fill(.green).frame(width: 6, height: 6)
            }
            Text(space.isFullscreen ? "Full screen" : "Desktop \(space.index)")
                .font(.system(size: 11.5, weight: selected ? .semibold : .medium))
                .lineLimit(1)
            if !shots.isEmpty {
                Text("\(shots.count)")
                    .font(.system(size: 10, weight: .medium))
                    .padding(.horizontal, 5)
                    .padding(.vertical, 1)
                    .background(Capsule().fill(.white.opacity(0.12)))
            }
        }
        .foregroundStyle(.white.opacity(selected ? 1 : 0.6))
    }
}
