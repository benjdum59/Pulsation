import Foundation

enum MetronomeMode: String, CaseIterable, Identifiable {
    case free, progressive, silence
    var id: Self { self }
}

enum HapticPattern: String, CaseIterable, Identifiable {
    case medium, click, directionUp
    var id: Self { self }
}

struct BeatEvent: Equatable {
    let beatNumber: Int
    let bpm: Int
    let isActive: Bool
    let isAccent: Bool

    static func make(beatNumber: Int, initialBPM: Int, mode: MetronomeMode, beatsPerMeasure: Int = 4) -> BeatEvent {
        let beat = max(1, beatNumber)
        let bpm: Int
        if mode == .progressive {
            let target = min(DesignSystem.Tempo.maximumBPM, initialBPM * 2)
            let stepped = initialBPM + ((beat - 1) / 8) * 4
            bpm = min(target, stepped)
        } else {
            bpm = initialBPM
        }
        let active = mode != .silence || ((beat - 1) % 8) < 4
        return BeatEvent(beatNumber: beat, bpm: bpm, isActive: active,
                         isAccent: active && (beat - 1) % max(1, beatsPerMeasure) == 0)
    }
}
