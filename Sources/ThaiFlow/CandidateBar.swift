import AppKit
import SwiftUI

final class CandidatePanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

final class CandidateBarState: ObservableObject {
    @Published var candidates: [ThaiCandidate] = []
    @Published var selectedIndex: Int = 0
    @Published var hasNavigated: Bool = false
    @Published var hoveredIndex: Int?
    var onSelect: ((Int) -> Void)?
}

struct CandidateBarView: View {
    @ObservedObject var state: CandidateBarState
    @Environment(\.colorScheme) private var colorScheme

    private var isDark: Bool { colorScheme == .dark }

    private var surfaceColor: Color {
        isDark
            ? Color(red: 22 / 255, green: 23 / 255, blue: 28 / 255).opacity(0.92)
            : Color(red: 252 / 255, green: 252 / 255, blue: 254 / 255).opacity(0.94)
    }

    private var textColor: Color {
        isDark
            ? Color(red: 245 / 255, green: 245 / 255, blue: 247 / 255)
            : Color(red: 24 / 255, green: 24 / 255, blue: 27 / 255)
    }

    private var mutedTextColor: Color {
        isDark
            ? Color(red: 146 / 255, green: 150 / 255, blue: 162 / 255)
            : Color(red: 108 / 255, green: 112 / 255, blue: 124 / 255)
    }

    private var accentColor: Color {
        isDark
            ? Color(red: 66 / 255, green: 126 / 255, blue: 248 / 255)
            : Color(red: 27 / 255, green: 78 / 255, blue: 216 / 255)
    }

    private var borderColor: Color {
        isDark ? Color.white.opacity(0.13) : Color.black.opacity(0.09)
    }

    var body: some View {
        HStack(spacing: 4) {
            ForEach(Array(state.candidates.enumerated()), id: \.element.id) { index, candidate in
                let isSelected = index == state.selectedIndex
                let isHovered = state.hoveredIndex == index

                Button {
                    state.onSelect?(index)
                } label: {
                    HStack(spacing: 5) {
                        Text("\(index + 1)")
                            .font(.system(size: 10, weight: .semibold, design: .monospaced))
                            .foregroundStyle(isSelected ? accentColor : mutedTextColor)

                        Text(candidate.word)
                            .font(.system(size: 14.5, weight: isSelected ? .medium : .regular))
                            .foregroundStyle(textColor)
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5.5)
                    .background(
                        RoundedRectangle(cornerRadius: 6.5, style: .continuous)
                            .fill(
                                isSelected
                                    ? accentColor.opacity(isDark ? 0.22 : 0.11)
                                    : (isHovered ? (isDark ? Color.white.opacity(0.07) : Color.black.opacity(0.05)) : Color.clear)
                            )
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 6.5, style: .continuous)
                            .strokeBorder(
                                isSelected ? accentColor.opacity(isDark ? 0.42 : 0.28) : Color.clear,
                                lineWidth: 0.75
                            )
                    )
                    .contentShape(RoundedRectangle(cornerRadius: 6.5, style: .continuous))
                }
                .buttonStyle(.plain)
                .onHover { hovering in
                    state.hoveredIndex = hovering ? index : (state.hoveredIndex == index ? nil : state.hoveredIndex)
                }
            }

            Rectangle()
                .fill(isDark ? Color.white.opacity(0.10) : Color.black.opacity(0.08))
                .frame(width: 1, height: 14)
                .padding(.horizontal, 2)

            Text("Tab")
                .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                .foregroundStyle(mutedTextColor)
                .padding(.horizontal, 5)
                .padding(.vertical, 2)
                .background(
                    RoundedRectangle(cornerRadius: 4.5, style: .continuous)
                        .fill(isDark ? Color.white.opacity(0.06) : Color.black.opacity(0.045))
                )
                .padding(.trailing, 3)
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 5)
        .background {
            ZStack {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(.regularMaterial)
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(surfaceColor)
            }
        }
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(borderColor, lineWidth: 0.8)
        )
        .shadow(color: Color.black.opacity(isDark ? 0.36 : 0.12), radius: 9, x: 0, y: 3)
        .shadow(color: Color.black.opacity(isDark ? 0.18 : 0.05), radius: 2, x: 0, y: 1)
        .fixedSize()
        .padding(12)
    }
}

final class CandidateWindowController {
    let state = CandidateBarState()
    private var panel: CandidatePanel?
    private var hostingView: NSHostingView<CandidateBarView>?

    /// Rejects `(0, 0, 0, h)` and `(0, maxY, 0, 0)` garbage coordinates returned by some IMK clients.
    static func isValidCaretRect(_ rect: NSRect, screens: [NSRect] = NSScreen.screens.map(\.frame)) -> Bool {
        guard rect.origin.x.isFinite, rect.origin.y.isFinite,
              rect.size.width.isFinite, rect.size.height.isFinite else {
            return false
        }
        if abs(rect.origin.x) < 1 && abs(rect.origin.y) < 1 {
            return false
        }
        if abs(rect.origin.x) < 1 && rect.size.width == 0 && rect.size.height == 0 {
            return false
        }
        if !screens.isEmpty {
            return screens.contains { $0.insetBy(dx: -40, dy: -40).contains(rect.origin) }
        }
        return true
    }

    func show(candidates: [ThaiCandidate], caretRect: NSRect, onSelect: @escaping (Int) -> Void) {
        guard !candidates.isEmpty else {
            hide()
            return
        }
        state.candidates = candidates
        state.selectedIndex = 0
        state.hasNavigated = false
        state.hoveredIndex = nil
        state.onSelect = onSelect

        let activePanel = ensurePanel()
        hostingView?.rootView = CandidateBarView(state: state)
        hostingView?.layoutSubtreeIfNeeded()

        let size = hostingView?.fittingSize ?? NSSize(width: 240, height: 58)
        let shadowMargin: CGFloat = 12
        let hasValidCaret = Self.isValidCaretRect(caretRect)
        let screen = targetScreen(for: hasValidCaret ? caretRect : .zero)
        let visible = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)

        var originX: CGFloat
        var originY: CGFloat
        if hasValidCaret {
            let lineHeight = max(16, caretRect.height)
            originX = caretRect.minX - shadowMargin
            originY = caretRect.minY - size.height + shadowMargin - 4
            if originY < visible.minY + 8 {
                // Flip above the text line when near bottom of screen
                originY = caretRect.minY + lineHeight - shadowMargin + 4
            }
        } else {
            let mouse = NSEvent.mouseLocation
            originX = mouse.x - size.width * 0.25
            originY = mouse.y - size.height - 16
        }

        originX = min(max(visible.minX + 6, originX), visible.maxX - size.width - 6)
        originY = min(max(visible.minY + 6, originY), visible.maxY - size.height - 6)

        activePanel.setFrame(NSRect(x: round(originX), y: round(originY), width: ceil(size.width), height: ceil(size.height)), display: true)
        activePanel.orderFrontRegardless()
    }

    func hide() {
        if !state.candidates.isEmpty {
            state.candidates = []
        }
        state.selectedIndex = 0
        state.hasNavigated = false
        state.hoveredIndex = nil
        state.onSelect = nil
        panel?.orderOut(nil)
    }

    func moveSelection(delta: Int) {
        let count = state.candidates.count
        guard count > 0 else { return }
        state.selectedIndex = ((state.selectedIndex + delta) % count + count) % count
        state.hasNavigated = true
    }

    private func ensurePanel() -> CandidatePanel {
        if let panel {
            return panel
        }
        let p = CandidatePanel(
            contentRect: NSRect(x: 0, y: 0, width: 260, height: 60),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        p.isFloatingPanel = true
        p.level = .popUpMenu
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        p.backgroundColor = .clear
        p.isOpaque = false
        p.hasShadow = false
        p.hidesOnDeactivate = false
        p.ignoresMouseEvents = false
        p.isMovableByWindowBackground = false

        let host = NSHostingView(rootView: CandidateBarView(state: state))
        p.contentView = host
        p.isReleasedWhenClosed = false
        self.hostingView = host
        self.panel = p
        return p
    }

    private func targetScreen(for caretRect: NSRect) -> NSScreen? {
        if caretRect != .zero,
           let match = NSScreen.screens.first(where: { $0.frame.insetBy(dx: -40, dy: -40).contains(caretRect.origin) }) {
            return match
        }
        let mouse = NSEvent.mouseLocation
        return NSScreen.screens.first(where: { $0.frame.contains(mouse) }) ?? NSScreen.main ?? NSScreen.screens.first
    }
}
