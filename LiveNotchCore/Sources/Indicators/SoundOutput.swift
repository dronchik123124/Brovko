import Foundation
import UniformTypeIdentifiers

/// What the sound comes out of, as far as the picture of the indicator is concerned.
public enum SoundOutput: String, CaseIterable, Sendable {
    case speaker
    case headphones
    case airPods
    case airPodsPro
    case airPodsMax

    /// macOS knows a type for every product of Apple and Beats.
    /// - Parameter model: the product and the vendor the way CoreAudio writes them, for example "200e 4c".
    public init?(bluetoothModel model: String) {
        let numbers = model.split(separator: " ").compactMap { UInt16($0, radix: 16) }
        guard numbers.count == 2, let type = UTType(
            tag: "\(numbers[1]):\(numbers[0])",
            tagClass: UTTagClass(rawValue: "public.bluetooth-vendor-product-id"), conformingTo: nil
        ) else { return nil }
        func isKind(_ name: String) -> Bool { UTType(name).map(type.conforms) ?? false }
        if isKind("com.apple.beats-pill") {
            self = .speaker
        } else if isKind("com.apple.airpods-max") {
            self = .airPodsMax
        } else if isKind("com.apple.airpods-pro") {
            self = .airPodsPro
        } else if isKind("com.apple.airpods") {
            self = .airPods
        } else if isKind("public.headphones") {
            self = .headphones
        } else {
            return nil
        }
    }

    /// For the products of everybody else there is only the name.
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

extension SoundOutput {
    public var symbol: String {
        switch self {
        case .speaker: "speaker.wave.2.fill"
        case .headphones: "headphones"
        case .airPods: "airpods"
        case .airPodsPro: "airpodspro"
        case .airPodsMax: "airpodsmax"
        }
    }
}

extension HUD {
    /// The name of an SF Symbol that exists on every supported macOS.
    public var symbol: String {
        switch kind {
        case .brightness: return level < 0.5 ? "sun.min.fill" : "sun.max.fill"
        case .keyboardLight: return level == 0 ? "light.min" : "light.max"
        case .volume where isMuted || level == 0: return "speaker.slash.fill"
        case .volume:
            guard output == .speaker else { return output.symbol }
            return level < 0.34 ? "speaker.wave.1.fill" : level < 0.67 ? "speaker.wave.2.fill" : "speaker.wave.3.fill"
        }
    }

    /// Zero and a hundred are kept for the real ends.
    public var percent: Int {
        if isMuted || level == 0 { return 0 }
        return level == 1 ? 100 : Int((level * 100).rounded()).clamped(to: 1...99)
    }
}
