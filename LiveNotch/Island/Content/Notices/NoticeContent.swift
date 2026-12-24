import LiveNotchCore
import SwiftUI

/// A short notice under the closed island: a picture and a number beside the camera, the words below.
struct NoticeContent: View {
    @Environment(IslandContent.self) private var content
    let kind: AlertKind

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                NoticePicture(kind: kind, room: content.camera.height).frame(maxWidth: .infinity)
                Color.clear.frame(width: content.camera.width)
                NoticeValue(kind: kind).frame(maxWidth: .infinity)
            }
            .frame(height: content.camera.height)
            NoticeWords(kind: kind)
                .padding(.horizontal, 20)
                .padding(.bottom, 5)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .accessibilityElement(children: .combine)
    }
}

/// The same under an open card.
struct NoticeRow: View {
    let kind: AlertKind

    var body: some View {
        HStack(spacing: 10) {
            NoticePicture(kind: kind).frame(minWidth: 28, maxHeight: 28)
            NoticeWords(kind: kind)
            Spacer(minLength: 0)
            NoticeValue(kind: kind)
        }
        .padding(.horizontal, 26)
        .padding(.bottom, 10)
        .frame(maxHeight: .infinity)
        .foregroundStyle(.white)
        .environment(\.colorScheme, .dark)
        .accessibilityElement(children: .combine)
    }
}

private struct NoticePicture: View {
    @Environment(NoticeModel.self) private var notices
    let kind: AlertKind
    /// From the top of the screen to the words.
    var room = CGFloat.infinity

    /// At this height one pixel of a model is one pixel of a Retina display.
    private static let modelHeight = 26.0

    var body: some View {
        switch kind {
        case .battery:
            if let battery = notices.battery { BatteryGlyph(reading: battery.reading, lowLevel: notices.lowBattery) }
        case .device:
            if let news = notices.device {
                Group {
                    if let sheet = notices.deviceSheet {
                        TurningDevice(sheet: sheet, since: notices.turnStart, height: min(room - 2, Self.modelHeight))
                    } else {
                        Image(systemName: news.device.kind.symbol).font(.system(size: 15, weight: .semibold))
                    }
                }
                .opacity(news.isGoodbye ? 0.5 : 1)
                .accessibilityHidden(true)
            }
        case .focus:
            if let news = notices.focusNews { FocusGlyph(symbol: notices.symbol(for: news.mode), isOn: news.isOn) }
        case .calendar:
            if let news = notices.event { EventTile(event: news.event, side: 20) }
        }
    }
}

private struct NoticeValue: View {
    @Environment(NoticeModel.self) private var notices
    let kind: AlertKind

    var body: some View {
        switch kind {
        case .battery:
            if let battery = notices.battery {
                Text(verbatim: "\(battery.reading.level)%")
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .contentTransition(.numericText())
                    .animation(.snappy, value: battery.reading.level)
                    .fixedSize()
            }
        case .device:
            if let news = notices.device {
                if news.isGoodbye {
                    Image(systemName: "xmark").font(.system(size: 11, weight: .bold)).foregroundStyle(.white.opacity(0.5)).accessibilityHidden(true)
                } else if let level = news.device.charge.level {
                    ChargeRing(level: level, isLow: level <= Int(notices.lowDevice), isCharging: news.device.charge.isCharging)
                } else {
                    Image(systemName: "checkmark").font(.system(size: 12, weight: .bold)).foregroundStyle(.green).accessibilityHidden(true)
                }
            }
        case .focus:
            if let news = notices.focusNews {
                LText(news.isOn ? "On" : "Off")
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(news.isOn ? FocusGlyph.tint : .white.opacity(0.5))
                    .fixedSize()
            }
        case .calendar:
            if let news = notices.event { EventCountdown(event: news.event, date: news.moment == .soon ? .now : .distantFuture) }
        }
    }
}

private struct NoticeWords: View {
    @Environment(NoticeModel.self) private var notices
    @Environment(Localizer.self) private var localizer
    let kind: AlertKind

    var body: some View {
        switch kind {
        case .battery:
            if let battery = notices.battery {
                line(Text(verbatim: localizer(battery.title)), details: battery.time(in: localizer).map { Text(verbatim: $0) })
            }
        case .device:
            if let news = notices.device { line(Text(verbatim: news.device.name), details: Text(verbatim: news.details(in: localizer))) }
        case .focus:
            if let news = notices.focusNews {
                line(Text(verbatim: notices.showsFocusName ? news.mode.title(in: localizer) : localizer("Focus")), details: nil)
            }
        case .calendar:
            if let news = notices.event {
                line(
                    Text(verbatim: notices.showsEventTitles && !news.event.title.isEmpty ? news.event.title : localizer("Event")),
                    details: Text(verbatim: news.event.clock(news.event.start, in: localizer))
                )
            }
        }
    }

    /// The name of a device may be long, and the numbers after it matter more.
    private func line(_ title: Text, details: Text?) -> some View {
        HStack(spacing: 6) {
            title.fontWeight(.semibold).truncationMode(.tail)
            if let details { details.fontWeight(.medium).foregroundStyle(.white.opacity(0.6)).monospacedDigit().layoutPriority(1) }
        }
        .font(.system(size: 12))
        .lineLimit(1)
    }
}

/// The picture of a Focus. It fades when the Focus is over.
struct FocusGlyph: View {
    static let tint = Color(red: 0.62, green: 0.53, blue: 1)

    let symbol: String
    let isOn: Bool

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(isOn ? Self.tint : .white.opacity(0.5))
            .contentTransition(.symbolEffect(.replace))
            .accessibilityHidden(true)
    }
}

/// The battery from the menu bar, a little larger. It fills up when it appears.
struct BatteryGlyph: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var filled = 0.0
    let reading: BatteryReading
    let lowLevel: Double

    private static let size = CGSize(width: 24, height: 12)

    var body: some View {
        HStack(spacing: 1) {
            RoundedRectangle(cornerRadius: 3.5, style: .continuous)
                .strokeBorder(.white.opacity(0.45), lineWidth: 1)
                .frame(width: Self.size.width, height: Self.size.height)
                .overlay(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 2, style: .continuous)
                        .fill(tint)
                        .frame(width: max((Self.size.width - 4) * filled, 2))
                        .padding(2)
                }
                .overlay {
                    if reading.isPluggedIn {
                        Image(systemName: reading.isCharging || reading.isFull ? "bolt.fill" : "powerplug.fill")
                            .font(.system(size: 9, weight: .black))
                            .shadow(color: .black, radius: 0.5)
                            .shadow(color: .black, radius: 0.5)
                            .transition(.scale.combined(with: .opacity))
                    }
                }
            UnevenRoundedRectangle(bottomTrailingRadius: 1.5, topTrailingRadius: 1.5)
                .fill(.white.opacity(0.45))
                .frame(width: 1.5, height: 4)
        }
        .animation(.snappy, value: reading.isPluggedIn)
        .animation(.easeInOut(duration: 0.3), value: tint)
        .onAppear { fill(reading.level) }
        .onChange(of: reading.level) { fill(reading.level) }
        .accessibilityHidden(true)
    }

    private func fill(_ level: Int) {
        withAnimation(reduceMotion ? nil : .smooth(duration: 0.7)) { filled = Double(level) / 100 }
    }

    private var tint: Color {
        if !reading.isPluggedIn, reading.level <= Int(lowLevel) { return .red }
        if reading.isLowPower { return .yellow }
        return reading.isPluggedIn ? .green : .white
    }
}

/// How full a device is, with the number inside.
struct ChargeRing: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var filled = 0.0
    let level: Int
    let isLow: Bool
    let isCharging: Bool

    var body: some View {
        Text(verbatim: "\(level)")
            .font(.system(size: level == 100 ? 7.5 : 9, weight: .bold, design: .rounded))
            .monospacedDigit()
            .frame(width: 22, height: 22)
            .overlay {
                Circle().inset(by: 1.25).stroke(.white.opacity(0.2), lineWidth: 2.5)
                Circle().inset(by: 1.25)
                    .trim(from: 0, to: filled)
                    .stroke(isLow && !isCharging ? .red : .green, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
            .onAppear { fill(level) }
            .onChange(of: level) { fill(level) }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(Double(level) / 100, format: .percent.precision(.fractionLength(0))))
    }

    private func fill(_ level: Int) {
        withAnimation(reduceMotion ? nil : .smooth(duration: 0.7)) { filled = Double(level) / 100 }
    }
}
