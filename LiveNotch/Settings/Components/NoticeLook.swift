import LiveNotchCore
import SwiftUI

/// How long a notice stays, and a button to see one right away. Whatever else there is to choose comes above.
struct NoticeLook<Choices: View>: View {
    @Environment(NotchDemo.self) private var notch
    private let kind: AlertKind
    @Binding private var duration: Double
    private let range: ClosedRange<Double>
    private let choices: Choices

    init(
        kind: AlertKind, duration: Binding<Double>, range: ClosedRange<Double>, @ViewBuilder choices: () -> Choices = { EmptyView() }
    ) {
        self.kind = kind
        _duration = duration
        self.range = range
        self.choices = choices()
    }

    var body: some View {
        SettingsCard("Look") {
            choices
            SliderRow("Duration", value: $duration, in: range, step: 0.5, dots: 10, text: "\(duration, specifier: "%.1f") s")
            RowDivider()
            SettingsRow("Example") {
                Button { notch.tell(kind) } label: { LText("Show") }
            }
        }
    }
}
