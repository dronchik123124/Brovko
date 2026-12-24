import LiveNotchCore
import SwiftUI

/// The cover of the track. When the track changes, it turns over like a card and shows the next one on its back.
struct CoverView: View {
    let side: Double
    let radius: Double

    @Environment(MusicModel.self) private var music
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var faces: [Int: Cover] = [:]
    @State private var turn: Double?

    var body: some View {
        TurningCover(turn: turn ?? Double(music.face.turns), faces: turn == nil ? current : faces, side: side, radius: radius, fades: reduceMotion)
            .frame(width: side, height: side)
            .onAppear { faces = current; turn = Double(music.face.turns) }
            .onChange(of: music.face) { old, new in
                let motion = Motion(reduceMotion: reduceMotion)
                guard new.turns != old.turns else {
                    return withAnimation(.easeInOut(duration: Motion.fade)) { faces[new.turns] = new.cover }
                }
                // Tracks can change faster than the cover turns, and then the one before the last is still in sight
                faces = faces.filter { $0.key >= old.turns - 1 }
                faces[new.turns] = new.cover
                let spring = motion.spring(for: .coverTurn)
                withAnimation(.interpolatingSpring(duration: spring.duration, bounce: spring.bounce)) { turn = Double(new.turns) }
            }
            .accessibilityHidden(true)
    }

    private var current: [Int: Cover] { music.face.cover.map { [music.face.turns: $0] } ?? [:] }
}

/// Every whole number of `turn` is one cover facing the person. In between, one of the two is seen at an angle.
private struct TurningCover: View, Animatable {
    var turn: Double
    let faces: [Int: Cover]
    let side: Double
    let radius: Double
    let fades: Bool

    nonisolated var animatableData: Double {
        get { turn }
        set { turn = newValue }
    }

    var body: some View {
        if fades {
            let below = turn.rounded(.down)
            ZStack {
                face(Int(below))
                if turn > below { face(Int(below) + 1).opacity(turn - below) }
            }
        } else {
            let nearest = turn.rounded()
            face(Int(nearest))
                .rotation3DEffect(.degrees((turn - nearest) * 180), axis: (0, 1, 0), perspective: Motion.coverDepth)
        }
    }

    private func face(_ number: Int) -> some View {
        ZStack {
            Rectangle().fill(.white.opacity(0.14))
            if faces[number] == nil {
                // Behind a cover it would shine through while the next one fades in
                Image(systemName: "music.note")
                    .font(.system(size: side * 0.44, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.7))
                    .transition(.opacity)
            }
            if let cover = faces[number] {
                Image(decorative: cover.image, scale: 2)
                    .resizable()
                    .interpolation(.high)
                    .id(cover.id)
                    .transition(.opacity)
            }
        }
        .frame(width: side, height: side)
        .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
    }
}
