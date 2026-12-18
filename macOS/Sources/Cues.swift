import AppKit

// Small, locally synthesised chirps. No recordings, speech recognition or network access.
final class Cues {
  private static func synth(_ pairs: [(Double, Double)]) -> NSSound? {
    let rate = 22050
    var pcm = Data()
    for (lo, hi) in pairs {
      var phase = 0.0
      let count = Int(Double(rate) * 0.144)
      for i in 0..<count {
        let t = Double(i) / Double(count)
        phase += 2 * Double.pi * (lo + t * (hi - lo) + 14 * sin(t * Double.pi)) / Double(rate)
        let sample = sin(phase) + sin(phase * 2) * 0.23 + sin(phase * 3) * 0.08
        var amp = Int16(5200 * sample * pow(sin(t * Double.pi), 1.6)).littleEndian
        withUnsafeBytes(of: &amp) { pcm.append(contentsOf: $0) }
      }
      pcm.append(Data(repeating: 0, count: 1040))
    }
    var wav = Data()
    func name(_ s: String) { wav.append(contentsOf: s.utf8) }
    func num(_ n: Int, _ bytes: Int = 4) {
      for i in 0..<bytes { wav.append(UInt8(truncatingIfNeeded: n >> (i * 8))) }
    }
    name("RIFF")
    num(pcm.count + 36)
    name("WAVEfmt ")
    num(16)
    num(1, 2)
    num(1, 2)
    num(rate)
    num(rate * 2)
    num(2, 2)
    num(16, 2)
    name("data")
    num(pcm.count)
    wav.append(pcm)
    return NSSound(data: wav)
  }
  private let a = synth([(335, 450), (324, 426), (514, 570), (476, 290)])
  private let b = synth([(470, 610), (620, 760)])
  private let c = synth([(288, 92)])
  private let d = synth([(412, 660), (642, 408), (508, 299)])
  func whimper() { d?.play() }
  func soothe() {
    d?.stop()
    chirp()
  }
  func call() { a?.play() }
  func chirp() { b?.play() }
  func bounce() { c?.play() }
}
