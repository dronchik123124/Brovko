import Foundation

/// What the sound comes out of, as far as the picture of the indicator is concerned.
public enum SoundOutput: String, CaseIterable, Sendable {
    case speaker
    case headphones
    case airPods
    case airPodsPro
    case airPodsMax

    /// macOS says only "Bluetooth" about a wireless device, so the rest has to come from its name.
    /// Most of them are worn on the head, that is why everything unknown counts as headphones.
    public init(bluetoothName name: String) {
        let name = name.lowercased()
        if name.contains("airpods") {
            self = name.contains("pro") ? .airPodsPro : name.contains("max") ? .airPodsMax : .airPods
        } else if ["speaker", "homepod", "soundbar", "boom", "flip", "charge", "soundlink"].contains(where: name.contains) {
            self = .speaker
        } else {
            self = .headphones
        }
    }
}

extension HUD {
    /// The name of an SF Symbol that exists on every supported macOS.
    public var symbol: String {
        switch kind {
        case .brightness: level < 0.5 ? "sun.min.fill" : "sun.max.fill"
        case .keyboardLight: level == 0 ? "light.min" : "light.max"
        case .volume where isMuted || level == 0: "speaker.slash.fill"
        case .volume:
            switch output {
            case .speaker: level < 0.34 ? "speaker.wave.1.fill" : level < 0.67 ? "speaker.wave.2.fill" : "speaker.wave.3.fill"
            case .headphones: "headphones"
            case .airPods: "airpods"
            case .airPodsPro: "airpodspro"
            case .airPodsMax: "airpodsmax"
            }
        }
    }

    /// Zero and a hundred are kept for the real ends.
    public var percent: Int {
        if isMuted || level == 0 { return 0 }
        return level == 1 ? 100 : Int((level * 100).rounded()).clamped(to: 1...99)
    }
}
