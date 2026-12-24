import LiveNotchCore
import Observation
import SwiftUI

/// The four movements a person can tune.
enum MotionKind: String, CaseIterable, Identifiable {
    case hover
    case open
    case hud
    case edge

    var id: String { rawValue }

    var title: LocalizedStringResource {
        switch self {
        case .hover: "Hover"
        case .open: "Opening"
        case .hud: "Indicators"
        case .edge: "Hitting the limit"
        }
    }

    var tuning: WritableKeyPath<MotionTunings, MotionTuning> {
        switch self {
        case .hover: \.hover
        case .open: \.open
        case .hud: \.hud
        case .edge: \.edge
        }
    }
}

/// A small island for the Motion page. It runs on the same springs and layouts as the real one.
@MainActor
@Observable
final class MotionPreview {
    private(set) var island: IslandPresentation

    private struct Step {
        var delay: Double
        var run: (inout IslandPresentation) -> Void
    }

    @ObservationIgnored private var steps: [Step] = []
    @ObservationIgnored private var last: Date?
    private(set) var isPlaying = false

    private static let geometry = NotchGeometry(screen: ScreenMetrics(
        frame: CGRect(x: 0, y: 0, width: 1512, height: 982),
        topInset: 32,
        leftOfNotch: CGRect(x: 0, y: 950, width: 663.5, height: 32),
        rightOfNotch: CGRect(x: 848.5, y: 950, width: 663.5, height: 32)
    ))

    init() {
        island = IslandPresentation(layout: Self.layout([]))
    }

    func play(_ kind: MotionKind, motion: Motion) {
        let rest = Self.layout([])
        let volume = Self.layout([.overlay(.hud(HUD(kind: .volume, level: 1)), seconds: 1)])
        func move(_ layout: IslandLayout, _ move: Motion.Move) -> (inout IslandPresentation) -> Void {
            { $0.move(to: layout, as: move, motion: motion) }
        }
        steps = switch kind {
        case .hover:
            [Step(delay: 0, run: move(Self.layout([.pointerEntered]), .hoverIn)), Step(delay: 0.8, run: move(rest, .hoverOut))]
        case .open:
            [Step(delay: 0, run: move(Self.layout([.clicked]), .open)), Step(delay: 1.1, run: move(rest, .close))]
        case .hud:
            [Step(delay: 0, run: move(volume, .hudIn)), Step(delay: 1.1, run: move(rest, .hudOut))]
        case .edge:
            [Step(delay: 0, run: move(volume, .hudIn))]
                + (0..<3).map { Step(delay: $0 == 0 ? 0.55 : 0.16, run: { $0.push(.upper) }) }
                + [Step(delay: 1, run: move(rest, .hudOut))]
        }
        if !isPlaying { last = nil }
        isPlaying = true
    }

    func tick(_ now: Date) {
        guard isPlaying else { return }
        let elapsed = min(now.timeIntervalSince(last ?? now), 0.05)
        last = now
        island.advance(by: elapsed)
        if !steps.isEmpty { steps[0].delay -= elapsed }
        while let next = steps.first, next.delay <= 0 {
            steps.removeFirst()
            next.run(&island)
        }
        if steps.isEmpty, !island.isMoving { isPlaying = false }
    }

    private static func layout(_ events: [IslandEvent]) -> IslandLayout {
        var state = IslandState()
        for event in events { _ = state.handle(event, rules: IslandRules()) }
        return IslandLayout(state: state, geometry: geometry)
    }
}

struct MotionPreviewView: View {
    let preview: MotionPreview

    var body: some View {
        LinearGradient(
            colors: [Color(red: 0.99, green: 0.80, blue: 0.58), Color(red: 0.62, green: 0.60, blue: 0.93)],
            startPoint: .topLeading, endPoint: .bottomTrailing
        )
        .frame(height: 124)
        // The island is drawn over the background, so its size cannot stretch the page
        .overlay(alignment: .top) {
            TimelineView(.animation(paused: !preview.isPlaying)) { timeline in
                IslandShape(contour: preview.island.frame.contour)
                    .fill(.black)
                    .shadow(color: .black.opacity(0.35 * preview.island.frame.lift), radius: 10, y: 4)
                    .onChange(of: timeline.date) { _, now in preview.tick(now) }
            }
            .frame(width: IslandLayout.canvas.width, height: IslandLayout.canvas.height)
            .scaleEffect(0.82, anchor: .top)
        }
        .clipped()
        .accessibilityHidden(true)
    }
}

/// The path of a spring over time, used as the picture of a preset.
struct SpringPicture: View {
    let spring: SpringCurve

    var body: some View {
        Canvas { context, size in
            let steps = 60
            let points = (0...steps).map { step -> CGPoint in
                let time = Double(step) / Double(steps) * 0.9
                let value = spring.advance(value: 0, velocity: 0, target: 1, by: time).value
                return CGPoint(x: size.width * CGFloat(step) / CGFloat(steps), y: size.height * (1 - value * 0.72))
            }
            var path = Path()
            path.addLines(points)
            context.stroke(path, with: .style(.primary.opacity(0.75)), style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
    }
}
