import Foundation

// A deliberate ear-to-shoulder movement must begin and end upright.
// Headphone coordinates are x right, y forward and z up.
struct TiltDetector {
  private enum Phase {
    case rest
    case upright(Double)
    case leaning(String, Double)
    case returning(String, Double)
  }
  private var phase = Phase.rest
  private var lastSample = -Double.infinity
  private var cooldown = -Double.infinity

  mutating func sample(x: Double, y: Double, z: Double, time: Double) -> String? {
    if time <= lastSample || time - lastSample > 0.2 { phase = .rest }
    lastSample = time
    let degrees = atan2(x, -z) * 180 / .pi
    guard time >= cooldown, abs(y) < 0.45, abs(degrees) <= 48 else {
      phase = .rest
      return nil
    }
    let upright = abs(degrees) < 8
    let side = degrees < 0 ? "tiltLeft" : "tiltRight"
    switch phase {
    case .rest:
      if upright { phase = .upright(time) }
    case .upright(let start):
      if !upright && time - start < 0.3 {
        phase = .rest
      } else if abs(degrees) >= 22 {
        phase = .leaning(side, time)
      }
    case .leaning(let direction, let start):
      if side != direction || abs(degrees) < 18 {
        phase = .rest
      } else if time - start >= 0.18 {
        phase = .returning(direction, start)
      }
    case .returning(let direction, let start):
      if time - start > 1.4 || (!upright && side != direction) {
        phase = .rest
      } else if upright {
        phase = .rest
        cooldown = time + 1
        return direction
      }
    }
    return nil
  }
}
