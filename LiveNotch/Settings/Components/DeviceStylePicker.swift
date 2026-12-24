import LiveNotchCore
import SwiftUI

/// The two looks of a device, drawn the way they appear on the notch.
struct DeviceStylePicker: View {
    @Environment(NotchDemo.self) private var notch
    @Environment(NoticeModel.self) private var notices
    @Binding var style: DeviceStyle

    var body: some View {
        HStack(spacing: 8) {
            ForEach(DeviceStyle.allCases, id: \.self) { style in
                ChoiceTile(title(of: style), isChosen: self.style == style) {
                    self.style = style
                    notch.tell(.device)
                } picture: {
                    picture(of: style)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(.black)
                }
            }
        }
        .padding(10)
    }

    @ViewBuilder
    private func picture(of style: DeviceStyle) -> some View {
        if style == .model, let sheet = notices.sheets[.airPodsPro] {
            TurningDevice(sheet: sheet, height: 30)
        } else {
            Image(systemName: Device.Kind.airPodsPro.symbol).font(.system(size: 15, weight: .semibold))
        }
    }

    private func title(of style: DeviceStyle) -> LocalizedStringResource {
        switch style {
        case .model: "3D models"
        case .symbol: "Symbols"
        }
    }
}
