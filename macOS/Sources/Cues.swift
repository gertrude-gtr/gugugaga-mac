import AVFAudio
import Foundation

// Every take says the same four syllables, 咕咕嘎嘎.
enum VoiceLine: String, CaseIterable {
  case hello, happy, question, grumpy, cheeky, surprised, upset, relieved
}

extension Pet {
  // Use the action clock so pausing or interrupting an action also cancels pending speech.
  func voiceLine(since previous: Double) -> VoiceLine? {
    guard !welcoming else { return nil }
    if case .stunt(let trick) = mode {
      guard scene?.caught == nil, previous < trick.cue, t >= trick.cue else { return nil }
      if kind.manifest != nil { return .hello }
      switch trick {
      case .flop: return .upset
      case .rocket, .freeze: return .surprised
      case .wash: return .question
      default: return .cheeky
      }
    }
    if case .routine = mode { return previous == 0 ? .hello : nil }
    guard case .act(let gag) = mode else { return nil }
    let when: Double
    let line: VoiceLine
    switch gag {
    case .happy: (when, line) = (0.16, .happy)
    case .sulk: (when, line) = (0.21, .grumpy)
    case .phone: (when, line) = (0.94, .question)
    case .pig, .fishPeek: (when, line) = (2.82, .hello)
    case .chill: (when, line) = (0.22, .relieved)
    case .slide: (when, line) = (0.48, .surprised)
    case .flap: (when, line) = (0.36, .hello)
    case .snack: (when, line) = (1.55, .cheeky)
    case .steal: (when, line) = (2.51, .cheeky)
    case .busted: (when, line) = (1.44, .cheeky)
    case .peekaboo: (when, line) = (2.59, .cheeky)
    case .sneeze: (when, line) = (2.00, .surprised)
    case .nose: (when, line) = (1.60, .question)
    case .prank: (when, line) = (2.09, .grumpy)
    case .tumble:
      if let comfortAt {
        (when, line) = (comfortAt + 0.29, .relieved)
      } else {
        (when, line) = (1.28, .upset)
      }
    }
    return previous < when && t >= when ? line : nil
  }
}

final class Cues {
  private var players = [VoiceLine: AVAudioPlayer]()
  private var current: AVAudioPlayer?
  private let personal: AVAudioPlayer?
  var hasPersonalVoice: Bool { personal != nil }

  init(directory: URL?, customURL: URL? = nil, packVoice: Data? = nil) {
    personal = customURL.flatMap { try? AVAudioPlayer(contentsOf: $0) }
    guard personal == nil else { return }
    if let packVoice {
      players[.hello] = try? AVAudioPlayer(data: packVoice)
      return
    }
    guard let directory else { return }
    for line in VoiceLine.allCases {
      let url = directory.appendingPathComponent(line.rawValue + ".wav")
      if let player = try? AVAudioPlayer(contentsOf: url) {
        players[line] = player
      } else {
        NSLog("Cannot load voice %@", url.lastPathComponent)
      }
    }
  }

  func play(_ line: VoiceLine) {
    stop()
    guard let player = personal ?? players[line] else { return }
    player.currentTime = 0
    player.play()
    current = player
  }

  func stop() {
    current?.stop()
    current = nil
  }
}
