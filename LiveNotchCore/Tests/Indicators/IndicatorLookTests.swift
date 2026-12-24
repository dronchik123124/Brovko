import Testing
@testable import LiveNotchCore

struct IndicatorLookTests {
    @Test(arguments: [
        (0.0, "speaker.slash.fill"), (0.01, "speaker.wave.1.fill"), (0.33, "speaker.wave.1.fill"),
        (0.5, "speaker.wave.2.fill"), (0.7, "speaker.wave.3.fill"), (1, "speaker.wave.3.fill"),
    ])
    func speakerShowsHowLoudItIs(level: Double, symbol: String) {
        #expect(HUD(kind: .volume, level: level).symbol == symbol)
    }

    @Test func silenceLooksTheSameOnEveryDevice() {
        for output in SoundOutput.allCases {
            #expect(HUD(kind: .volume, level: 0.8, isMuted: true, output: output).symbol == "speaker.slash.fill")
            #expect(HUD(kind: .volume, level: 0, output: output).symbol == "speaker.slash.fill")
        }
    }

    @Test func soundInTheEarsShowsWhereItGoes() {
        #expect(HUD(kind: .volume, level: 0.8, output: .headphones).symbol == "headphones")
        #expect(HUD(kind: .volume, level: 0.8, output: .airPodsPro).symbol == "airpodspro")
    }

    @Test func lightHasTwoPictures() {
        #expect(HUD(kind: .brightness, level: 0.2).symbol == "sun.min.fill")
        #expect(HUD(kind: .brightness, level: 0.8).symbol == "sun.max.fill")
        #expect(HUD(kind: .keyboardLight, level: 0).symbol == "light.min")
        #expect(HUD(kind: .keyboardLight, level: 0.4).symbol == "light.max")
    }

    @Test(arguments: [
        ("AirPods Pro", SoundOutput.airPodsPro), ("Olena's AirPods Pro 3", .airPodsPro), ("AirPods Max", .airPodsMax),
        ("AirPods", .airPods), ("airpods 4", .airPods), ("Beats Studio Pro", .headphones), ("WH-1000XM5", .headphones),
        ("JBL Flip 6 Speaker", .speaker), ("HomePod mini", .speaker),
    ])
    func bluetoothNamesTellWhatItIs(name: String, output: SoundOutput) {
        #expect(SoundOutput(bluetoothName: name) == output)
    }

    @Test(arguments: [
        ("200e 4c", SoundOutput.airPodsPro), ("200f 4c", .airPods), ("200a 4c", .airPodsMax), ("2006 4c", .headphones),
        ("1234 57", nil), ("Speaker", nil), ("", nil),
    ])
    func bluetoothModelsAreKnownToTheSystem(model: String, output: SoundOutput?) {
        #expect(SoundOutput(bluetoothModel: model) == output)
    }

    @Test func percentIsRoundedAndSilentWhenMuted() {
        #expect(HUD(kind: .volume, level: 0.4375).percent == 44)
        #expect(HUD(kind: .volume, level: 0.004).percent == 1)
        #expect(HUD(kind: .volume, level: 0.997).percent == 99)
        #expect(HUD(kind: .volume, level: 1).percent == 100)
        #expect(HUD(kind: .volume, level: 0.5, isMuted: true).percent == 0)
    }
}
