import LiveNotchCore
import SwiftUI

/// The notch wakes up: it grows, opens its eyes and looks after the pointer.
struct NotchFace: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let isAwake: Bool
    /// Counted from the middle of the top edge.
    let pointer: CGPoint
    var isHappy = false

    @State private var growth = 0.0
    @State private var areEyesOpen = false
    @State private var isBlinking = false

    nonisolated static let height: CGFloat = 148
    private static let middle: CGFloat = 86

    var body: some View {
        ZStack(alignment: .top) {
            FaceShape(growth: growth)
                .fill(.black)
                .shadow(color: .black.opacity(0.35 * growth), radius: 22, y: 10)
            HStack(spacing: 44) {
                eye
                eye
            }
            .offset(x: gaze.width, y: Self.middle - Self.eye.height / 2 + gaze.height)
            .opacity(growth > 0.5 ? 1 : 0)
        }
        .task(id: isAwake) { await isAwake ? wakeUp() : fallAsleep() }
        .accessibilityHidden(true)
    }

    private static let eye = CGSize(width: 23, height: 58)

    private var eye: some View {
        ZStack {
            Capsule()
                .frame(width: Self.eye.width, height: Self.eye.height)
                .scaleEffect(y: areEyesOpen && !isBlinking && !isHappy ? 1 : 0.09)
                .opacity(isHappy ? 0 : 1)
            Smile()
                .stroke(style: StrokeStyle(lineWidth: 10, lineCap: .round))
                .frame(width: 38, height: 18)
                .scaleEffect(isHappy ? 1 : 0.5)
                .opacity(isHappy && areEyesOpen ? 1 : 0)
        }
        .foregroundStyle(.white)
        .frame(width: Self.eye.width, height: Self.eye.height)
    }

    /// The eyes move less the farther the pointer is, the way real ones do.
    private var gaze: CGSize {
        let far = CGSize(width: pointer.x, height: pointer.y - Self.middle)
        let distance = max(hypot(far.width, far.height), 1)
        let reach = min(distance / 26, 1)
        return CGSize(width: far.width / distance * 24 * reach, height: far.height / distance * 12 * reach)
    }

    private func wakeUp() async {
        let grow: Animation = reduceMotion ? .easeOut(duration: 0.2) : .spring(duration: 0.75, bounce: 0.38)
        try? await Task.sleep(for: .milliseconds(450))
        withAnimation(grow) { growth = 1 }
        try? await Task.sleep(for: .milliseconds(480))
        withAnimation(.spring(duration: 0.3, bounce: 0.3)) { areEyesOpen = true }
        while !Task.isCancelled {
            try? await Task.sleep(for: .seconds(.random(in: 2.2...4.8)))
            guard !Task.isCancelled else { return }
            withAnimation(.easeIn(duration: 0.07)) { isBlinking = true }
            try? await Task.sleep(for: .milliseconds(110))
            withAnimation(.easeOut(duration: 0.12)) { isBlinking = false }
        }
    }

    private func fallAsleep() async {
        withAnimation(.easeIn(duration: 0.12)) { areEyesOpen = false }
        withAnimation(reduceMotion ? .easeOut(duration: 0.2) : .spring(duration: 0.45, bounce: 0.12)) { growth = 0 }
    }
}

private struct FaceShape: Shape {
    var growth: Double

    var animatableData: Double {
        get { growth }
        set { growth = newValue }
    }

    func path(in rect: CGRect) -> Path {
        // Inside of the closed island at the beginning, so that nothing sticks out behind it
        let half = 92 + 54 * growth
        let contour = IslandContour(
            left: -half, right: half, bottom: 31 + (NotchFace.height - 31) * growth, topRadius: 6 + 4 * growth, bottomRadius: 10 + 32 * growth
        )
        return IslandShape(contour: contour).path(in: rect)
    }
}

private struct Smile: Shape {
    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
            path.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.maxY), control: CGPoint(x: rect.midX, y: rect.minY - rect.height * 0.9))
        }
    }
}
