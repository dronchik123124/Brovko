import LiveNotchCore
import SwiftUI

/// Music for the stage. The songs do not exist and their covers are drawn here, so nobody's real ones are needed.
@MainActor
struct StageSong {
    let title: String
    let artist: String
    let length: Double
    let cover: Cover?

    static let all = [
        StageSong(title: "Morning Light", artist: "The Sample Band", length: 214, cover: draw(1, BarColor(red: 1, green: 0.62, blue: 0.36)) { MorningCover() }),
        StageSong(title: "Paper Boats", artist: "Quiet Harbour", length: 187, cover: draw(2, BarColor(red: 0.36, green: 0.82, blue: 0.86)) { BoatCover() }),
        StageSong(title: "Night Train", artist: "Long Way Home", length: 251, cover: draw(3, BarColor(red: 0.66, green: 0.56, blue: 1)) { TrainCover() }),
    ]

    /// The way a video site names it.
    static let video = StageSong(title: "Morning Light (Official Video)", artist: all[0].artist, length: all[0].length, cover: all[0].cover)

    private static func draw(_ id: Int, _ tint: BarColor, @ViewBuilder _ picture: () -> some View) -> Cover? {
        let renderer = ImageRenderer(content: picture().frame(width: 72, height: 72).clipped())
        renderer.scale = 4
        return renderer.cgImage.map { Cover(id: id, image: $0, tint: tint) }
    }
}

private struct Hill: Shape {
    let height: Double
    let lean: Double

    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: CGPoint(x: 0, y: rect.height * (1 - height * (1 - lean))))
            path.addCurve(
                to: CGPoint(x: rect.width, y: rect.height * (1 - height * lean)),
                control1: CGPoint(x: rect.width * 0.35, y: rect.height * (1 - height * 1.5)),
                control2: CGPoint(x: rect.width * 0.6, y: rect.height * (1 - height * 0.2))
            )
            path.addLine(to: CGPoint(x: rect.width, y: rect.height))
            path.addLine(to: CGPoint(x: 0, y: rect.height))
        }
    }
}

private struct MorningCover: View {
    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(red: 1, green: 0.80, blue: 0.45), Color(red: 0.98, green: 0.42, blue: 0.40)], startPoint: .top, endPoint: .bottom)
            Circle().fill(.white.opacity(0.92)).frame(width: 27, height: 27).offset(y: -5)
            Hill(height: 0.42, lean: 0.4).fill(Color(red: 0.80, green: 0.26, blue: 0.40))
            Hill(height: 0.28, lean: 0.75).fill(Color(red: 0.42, green: 0.13, blue: 0.34))
        }
    }
}

private struct BoatCover: View {
    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(red: 0.62, green: 0.93, blue: 0.90), Color(red: 0.12, green: 0.55, blue: 0.74)], startPoint: .top, endPoint: .bottom)
            Path { path in
                path.move(to: CGPoint(x: 36, y: 17))
                path.addLine(to: CGPoint(x: 49, y: 41))
                path.addLine(to: CGPoint(x: 23, y: 41))
            }
            .fill(.white)
            Path { path in
                path.move(to: CGPoint(x: 12, y: 40))
                path.addLine(to: CGPoint(x: 60, y: 40))
                path.addLine(to: CGPoint(x: 49, y: 53))
                path.addLine(to: CGPoint(x: 23, y: 53))
            }
            .fill(Color(red: 0.93, green: 0.97, blue: 0.99))
            Hill(height: 0.28, lean: 0.45).fill(Color(red: 0.05, green: 0.36, blue: 0.58))
        }
    }
}

private struct TrainCover: View {
    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(red: 0.13, green: 0.10, blue: 0.34), Color(red: 0.45, green: 0.27, blue: 0.68)], startPoint: .top, endPoint: .bottom)
            Circle().fill(Color(red: 1, green: 0.95, blue: 0.82)).frame(width: 15, height: 15).offset(x: 17, y: -19)
            HStack(spacing: 4) {
                ForEach(0..<6, id: \.self) { _ in
                    RoundedRectangle(cornerRadius: 1.5).fill(Color(red: 1, green: 0.82, blue: 0.46)).frame(width: 9, height: 7)
                }
            }
            .padding(5)
            .background(Color(red: 0.08, green: 0.06, blue: 0.20), in: RoundedRectangle(cornerRadius: 4))
            .offset(x: -8, y: 10)
            Rectangle().fill(Color(red: 0.06, green: 0.04, blue: 0.16)).frame(height: 17).offset(y: 28)
        }
    }
}
