import SwiftUI

enum FoldColor {
    static let ink = Color(red: 0.14, green: 0.10, blue: 0.18)
    static let plum = Color(red: 0.22, green: 0.16, blue: 0.27)
    static let paper = Color(red: 0.98, green: 0.97, blue: 0.95)
    static let muted = Color(red: 0.38, green: 0.35, blue: 0.40)
    static let line = ink.opacity(0.13)
    static let violet = Color(red: 0.41, green: 0.25, blue: 0.55)
    static let lilac = Color(red: 0.77, green: 0.68, blue: 0.91)
    static let peach = Color(red: 1.00, green: 0.71, blue: 0.53)
}

struct FoldMark: View {
    var body: some View {
        Canvas { context, size in
            let panels: [([CGPoint], Color)] = [
                ([.init(x: 12, y: 8), .init(x: 54, y: 8), .init(x: 43, y: 22), .init(x: 19, y: 22)], FoldColor.peach),
                ([.init(x: 12, y: 8), .init(x: 24, y: 21), .init(x: 24, y: 49), .init(x: 12, y: 58)], FoldColor.lilac),
                ([.init(x: 24, y: 28), .init(x: 44, y: 28), .init(x: 34, y: 40), .init(x: 24, y: 40)], .white)
            ]
            context.scaleBy(x: size.width / 64, y: size.height / 64)
            for (points, color) in panels {
                var panel = Path()
                panel.addLines(points)
                panel.closeSubpath()
                context.fill(panel, with: .color(color))
            }
        }
        .accessibilityHidden(true)
    }
}

struct FoldButtonStyle: ButtonStyle {
    var primary = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: .semibold))
            .padding(.horizontal, 14).padding(.vertical, 9)
            .foregroundStyle(primary ? .white : FoldColor.ink)
            .background(primary ? FoldColor.plum : .white, in: RoundedRectangle(cornerRadius: 8))
            .overlay { RoundedRectangle(cornerRadius: 8).strokeBorder(FoldColor.line) }
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

/// Native mouse events let a double-click reset the split without competing with a drag gesture.
final class PaneDragState: ObservableObject {
    @Published var width: CGFloat?
}

struct DividerMouseArea: NSViewRepresentable {
    let width: CGFloat
    let change: (CGFloat) -> Void
    let commit: (CGFloat) -> Void
    let reset: () -> Void

    final class Handle: NSView {
        var control: DividerMouseArea?
        private var origin: (mouse: CGFloat, width: CGFloat)?
        private var moved = false
        private var lastClick: (at: TimeInterval, x: CGFloat)?

        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
        override func resetCursorRects() { addCursorRect(bounds, cursor: .resizeLeftRight) }
        override func mouseDown(with event: NSEvent) {
            guard let control else { return }
            let x = event.locationInWindow.x
            if event.clickCount == 2 || lastClick.map({ event.timestamp - $0.at <= NSEvent.doubleClickInterval && abs(x - $0.x) < 3 }) == true {
                lastClick = nil; origin = nil; control.reset(); return
            }
            origin = (x, control.width); moved = false
        }
        override func mouseDragged(with event: NSEvent) {
            guard let origin else { return }
            let delta = event.locationInWindow.x - origin.mouse
            guard moved || abs(delta) >= 1 else { return }
            moved = true; lastClick = nil
            control?.change(origin.width + delta)
        }
        override func mouseUp(with event: NSEvent) {
            guard let origin else { return }
            if moved { control?.commit(origin.width + event.locationInWindow.x - origin.mouse) }
            else { lastClick = (event.timestamp, event.locationInWindow.x) }
            self.origin = nil
        }
    }
    func makeNSView(context: Context) -> Handle { let view = Handle(); view.control = self; return view }
    func updateNSView(_ nsView: Handle, context: Context) { nsView.control = self }
}
