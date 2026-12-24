import LiveNotchCore
import SwiftUI

/// A slider with its value in a capsule and dots for the main steps.
struct SliderRow: View {
    private let title: LocalizedStringResource
    private let note: LocalizedStringResource?
    private let demo: Demo?
    @Binding private var value: Double
    private let range: ClosedRange<Double>
    private let step: Double
    private let dots: Int
    private let text: LocalizedStringResource
    private let changed: () -> Void

    init(
        _ title: LocalizedStringResource,
        note: LocalizedStringResource? = nil,
        demo: Demo? = nil,
        value: Binding<Double>,
        in range: ClosedRange<Double>,
        step: Double,
        dots: Int = 5,
        text: LocalizedStringResource,
        changed: @escaping () -> Void = {}
    ) {
        self.title = title
        self.note = note
        self.demo = demo
        _value = value
        self.range = range
        self.step = step
        self.dots = dots
        self.text = text
        self.changed = changed
    }

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 6) {
                LText(title)
                if let note { InfoButton(title, note: note, demo: demo) }
                Spacer()
                LText(text)
                    .monospacedDigit()
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .overlay { Capsule().strokeBorder(.primary.opacity(0.12)) }
            }
            DottedSlider(title: title, value: $value, range: range, step: step, dots: dots, changed: changed)
        }
        .font(.system(size: 13))
        .padding(.horizontal, 12)
        .padding(.top, 10)
        .padding(.bottom, 9)
    }
}

struct DottedSlider: View {
    @Environment(Localizer.self) private var localizer
    let title: LocalizedStringResource
    @Binding var value: Double
    let range: ClosedRange<Double>
    let step: Double
    let dots: Int
    let changed: () -> Void

    private let knob = CGSize(width: 20, height: 15)

    var body: some View {
        GeometryReader { space in
            let travel = space.size.width - knob.width
            let position = travel * share
            VStack(spacing: 2) {
                ZStack(alignment: .leading) {
                    Capsule().fill(.primary.opacity(0.12)).frame(height: 5)
                    Capsule().fill(.tint).frame(width: position + knob.width / 2, height: 5)
                    Capsule()
                        .fill(.white)
                        .shadow(color: .black.opacity(0.25), radius: 1.5, y: 0.5)
                        .frame(width: knob.width, height: knob.height)
                        .offset(x: position)
                }
                .frame(height: knob.height)
                HStack(spacing: 0) {
                    ForEach(0..<dots, id: \.self) { dot in
                        Circle().fill(.primary.opacity(0.25)).frame(width: 2.5, height: 2.5)
                        if dot < dots - 1 { Spacer(minLength: 0) }
                    }
                }
                .padding(.horizontal, knob.width / 2 - 1)
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { drag in
                        guard travel > 0 else { return }
                        let share = min(max((drag.location.x - knob.width / 2) / travel, 0), 1)
                        set(range.lowerBound + share * (range.upperBound - range.lowerBound))
                    }
            )
        }
        .frame(height: 20)
        .contentShape(.focusEffect, RoundedRectangle(cornerRadius: 6, style: .continuous).inset(by: -3))
        .focusable(interactions: .activate)
        .onMoveCommand { direction in
            switch direction {
            case .left: set(value - step)
            case .right: set(value + step)
            default: break
            }
        }
        .accessibilityRepresentation {
            Slider(value: Binding(get: { value }, set: { set($0) }), in: range, step: step) {
                Text(verbatim: localizer(title))
            }
        }
    }

    private var share: Double {
        (min(max(value, range.lowerBound), range.upperBound) - range.lowerBound) / (range.upperBound - range.lowerBound)
    }

    private func set(_ raw: Double) {
        let stepped = min(max((raw / step).rounded() * step, range.lowerBound), range.upperBound)
        guard abs(stepped - value) > step / 100 else { return }
        value = stepped
        changed()
    }
}
