import Foundation

// Four crossover filters separate five ranges. Use one time window for all bars.
final class BandMeter {
    private let gains: [Float] = [1, 1.25, 1.55, 2.2, 3.2]
    private let alpha: [Float]
    private var low = [Float](repeating: 0, count: 4)
    private var energy = [Float](repeating: 0, count: 5)
    private var levels = [Float](repeating: 0, count: 5)
    private var frames = 0
    private let interval: Int
    init(rate: Double) {
        alpha = [140.0, 500, 1600, 5000].map { Float(1 - exp(-2 * Double.pi * $0 / rate)) }
        interval = Int(rate / 30)
    }
    func measure(_ samples: UnsafeBufferPointer<Float>) -> [Float]? {
        for sample in samples {
            var previous: Float = 0
            for i in 0..<4 {
                low[i] += alpha[i] * (sample - low[i])
                let band = low[i] - previous
                energy[i] += band * band
                previous = low[i]
            }
            energy[4] += (sample - previous) * (sample - previous)
        }
        frames += samples.count
        guard frames >= interval else { return nil }
        for i in 0..<5 {
            let rms = sqrt(energy[i] / Float(frames)) * gains[i]
            let target = min(1, log1p(40 * rms) / 2.3)
            levels[i] += (target - levels[i]) * (target > levels[i] ? 0.85 : 0.32)
            energy[i] = 0
        }
        frames = 0
        return levels
    }
}
