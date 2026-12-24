import Foundation

/// Stable identifiers are also the namespace for saved state. Keep the original
/// keys for the first character so 0.3 and 0.4 saves can be read in place.
enum PetKind: Equatable {
  case baby, penguin
  case imported(PetManifest)
  static let builtIns: [PetKind] = [.baby, .penguin]

  var manifest: PetManifest? {
    if case .imported(let m) = self { return m }
    return nil
  }

  var rawValue: String {
    switch self {
    case .baby: return "baby"
    case .penguin: return "penguin"
    case .imported(let m): return "pack." + m.id
    }
  }

  static func == (lhs: Self, rhs: Self) -> Bool { lhs.rawValue == rhs.rawValue }

  var name: String {
    switch self {
    case .baby: return "咕咕宝宝"
    case .penguin: return "嘎嘎企鹅"
    case .imported(let m): return m.name
    }
  }
  func freshMemory() -> Personality {
    var memory = Personality()
    if let t = manifest?.traits {
      memory.habits.affection = t.affection
      memory.habits.curiosity = t.curiosity
      memory.habits.caution = t.caution
      memory.habits.drowsiness = t.drowsiness
    }
    return memory
  }

  var acts: [Gag] {
    switch self {
    case .imported: return []
    case .baby:
      return [
        .tumble, .peekaboo, .sneeze, .steal, .busted, .phone, .pig, .prank, .sulk, .happy, .nose,
      ]
    case .penguin:
      return [
        .chill, .slide, .snack, .flap, .fishPeek, .tumble, .peekaboo, .sneeze, .steal, .busted,
        .sulk,
        .happy,
      ]
    }
  }
  var tricks: [Gag] {
    // Preserve the baby's established order and probabilities.
    Habits.tricks.filter { acts.contains($0) }
  }
  var tap: Gag { self == .baby ? .nose : .flap }
  var doubleTap: Gag { self == .baby ? .prank : .slide }
  var greeting: Gag { self == .baby ? .happy : .flap }
  var sneakGoal: Gag? {
    switch self {
    case .baby: return .steal
    case .penguin: return .snack
    case .imported: return nil
    }
  }
  var poses: [Pose] {
    guard manifest == nil else { return [] }
    return Pose.allCases.filter { pose in
      switch pose {
      case .loaf, .sly, .skid, .glide, .brake, .wings, .wave, .fish, .nibble, .chew, .crumbs:
        return self == .penguin
      case .climb1, .climb2, .climb3, .climb4, .climb5, .climb6, .climb7, .climb8:
        return self == .baby
      case .reach, .bend, .pull: return self == .penguin
      case .phone, .slipper, .inspect, .speak, .answer, .hand, .lip, .nose: return self == .baby
      default: return true
      }
    }
  }
  var artFolder: String { self == .baby ? "Art" : "Penguin" }
  var voiceFolder: String { self == .baby ? "Voice" : "Voice/" + rawValue }
  func key(_ field: String) -> String { self == .baby ? field : rawValue + "." + field }
  func recording(beside legacy: URL) -> URL {
    self == .baby
      ? legacy
      : legacy.deletingLastPathComponent()
        .appendingPathComponent(rawValue).appendingPathComponent(legacy.lastPathComponent)
  }
}

/// The menu and the startup path use the same load/save logic. Preferences for
/// the desktop (size, sound master switch, fullscreen) belong to the host.
struct PetStore {
  let prefs: UserDefaults
  var selected: PetKind {
    PetKind.builtIns.first { $0.rawValue == prefs.string(forKey: "activePet") } ?? .baby
  }
  func load(_ kind: PetKind, bounds: CGRect, size: CGFloat, now: Date = Date()) -> Pet {
    var memory =
      prefs.data(forKey: kind.key("memory")).flatMap {
        try? JSONDecoder().decode(Personality.self, from: $0)
      } ?? kind.freshMemory()
    memory.rest(since: now)
    memory.saved = now
    let pet = Pet(bounds: bounds, size: size, memory: memory, kind: kind)
    pet.autoClimb = !prefs.bool(forKey: kind.key("noClimb"))
    pet.playful = !prefs.bool(forKey: kind.key("lessMischief"))
    pet.level = MischiefLevel(rawValue: prefs.integer(forKey: kind.key("mischiefLevel")))
      ?? (pet.playful ? .playful : .gentle)
    return pet
  }
  func save(_ pet: Pet, now: Date = Date()) {
    pet.syncTime(to: now)
    let kind = pet.kind
    if let bytes = try? JSONEncoder().encode(pet.memory) {
      prefs.set(bytes, forKey: kind.key("memory"))
    }
    prefs.set(!pet.autoClimb, forKey: kind.key("noClimb"))
    prefs.set(!pet.playful, forKey: kind.key("lessMischief"))
    prefs.set(pet.level.rawValue, forKey: kind.key("mischiefLevel"))
    prefs.set(kind.rawValue, forKey: "activePet")
  }
}
