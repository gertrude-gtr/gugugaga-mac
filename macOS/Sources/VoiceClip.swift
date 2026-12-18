import AVFAudio
import Foundation

// Keep imported speech outside both the signed bundle and the source tree.
struct VoiceClip {
  static var personalURL: URL {
    FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
      .appendingPathComponent("local.gugugaga.macpet/voice.wav")
  }

  // The shortest action (happy) leaves 1.64 s after the speech cue.
  static let maxLength = 1.60
  let source: URL
  let duration: Double

  init(_ source: URL) throws {
    self.source = source
    let input = try AVAudioFile(forReading: source)
    duration = Double(input.length) / input.processingFormat.sampleRate
    guard duration.isFinite, duration >= 0.1, (1...2).contains(input.processingFormat.channelCount)
    else { throw ClipError.unreadable }
  }

  enum ClipError: LocalizedError {
    case unreadable, range
    var errorDescription: String? {
      switch self {
      case .unreadable: return "无法读取这段录音，请使用单声道或立体声的 WAV、MP3 或 M4A。"
      case .range: return "请在录音范围内选择 0.1 到 1.6 秒。"
      }
    }
  }

  func extract(from start: Double, to end: Double) throws -> Data {
    guard start.isFinite, end.isFinite, start >= 0, start < duration, end <= duration + 0.001,
      end - start >= 0.0999, end - start <= Self.maxLength + 0.0001
    else { throw ClipError.range }
    let input = try AVAudioFile(forReading: source)
    let format = input.processingFormat
    let rate = format.sampleRate
    let first = AVAudioFramePosition((start * rate).rounded())
    let last = min(input.length, AVAudioFramePosition((end * rate).rounded()))
    guard last > first, rate > 0, rate <= 192000,
      let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(last - first))
    else { throw ClipError.unreadable }
    input.framePosition = first
    try input.read(into: buffer)
    guard buffer.frameLength > 0, let channels = buffer.floatChannelData else {
      throw ClipError.unreadable
    }
    // A few milliseconds at each boundary prevent clicks without retuning the voice.
    let count = Int(buffer.frameLength)
    let fade = max(1, Int(rate * 0.005))
    for c in 0..<Int(format.channelCount) {
      for i in 0..<min(fade, count / 2) {
        let gain = Float(i) / Float(fade)
        channels[c][i] *= gain
        channels[c][count - 1 - i] *= gain
      }
    }
    let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".wav")
    defer { try? FileManager.default.removeItem(at: url) }
    do {
      let output = try AVAudioFile(forWriting: url, settings: [
        AVFormatIDKey: kAudioFormatLinearPCM, AVSampleRateKey: rate,
        AVNumberOfChannelsKey: Int(format.channelCount), AVLinearPCMBitDepthKey: 16,
        AVLinearPCMIsFloatKey: false, AVLinearPCMIsBigEndianKey: false,
      ])
      try output.write(from: buffer)
    }
    return try Data(contentsOf: url)
  }

  static func save(_ data: Data, to destination: URL = personalURL) throws {
    let check = try AVAudioPlayer(data: data)
    guard check.duration > 0, check.duration <= maxLength + 0.001 else { throw ClipError.range }
    try FileManager.default.createDirectory(at: destination.deletingLastPathComponent(),
                                           withIntermediateDirectories: true)
    try data.write(to: destination, options: .atomic)
  }
}
