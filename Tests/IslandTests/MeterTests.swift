import Foundation
@main struct MeterTests {
    static func main() {
        let meter = BandMeter(rate: 48000)
        func feed(_ frequency: Double, _ volume: Float) -> [Float] {
            var levels: [Float] = []
            for block in 0..<20 {
                let samples = (0..<1600).map { i in
                    volume * Float(sin(2 * Double.pi * frequency * Double(i + block * 1600) / 48000))
                }
                levels = samples.withUnsafeBufferPointer { meter.measure($0)! }
            }
            return levels
        }
        let bass = feed(70, 0.1)
        let treble = feed(10000, 0.1)
        let quiet = feed(10000, 0.002)
        let silence = feed(0, 0)
        precondition(bass[0] > bass[4] && treble[4] > treble[0])
        precondition(treble[4] > quiet[4] && silence.allSatisfy { $0 < 0.005 })
        print("PASS: bass, treble, volume change and silence")
    }
}
