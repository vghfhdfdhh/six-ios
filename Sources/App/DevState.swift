import Foundation

/// Live developer-panel state. Speed illusions (tape / chaos / Shepard) are applied
/// by AudioPlayer's time observer using these rates; other toggles are stored here
/// for the panel meters and the player overlays.
final class DevState: ObservableObject {
    static let shared = DevState()
    private init() {}

    @Published var bitBits: Int = 16
    @Published var holdFactor: Int = 1
    @Published var codec: String = "AAC"
    @Published var msMode: Int = 0
    @Published var pan: Float = 0
    @Published var phaseInvert: Bool = false
    @Published var subMix: Bool = false
    @Published var grainFreeze: Bool = false
    @Published var tapeDeterioration: Bool = false
    @Published var chaos: Bool = false
    @Published var shepard: Bool = false
    @Published var roomNoise: Bool = false

    func resetAll() {
        bitBits = 16
        holdFactor = 1
        codec = "AAC"
        msMode = 0
        pan = 0
        phaseInvert = false
        subMix = false
        grainFreeze = false
        tapeDeterioration = false
        chaos = false
        shepard = false
        roomNoise = false
    }
}
