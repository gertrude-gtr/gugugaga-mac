import Foundation

// Persist only meaningful interactions. No window IDs, cursor paths or display coordinates.
struct Habits: Codable {
  enum Event: String, Codable {
    case fell, comforted, stroked, teased, requested, welcomed, interrupted, settled
  }
  struct Moment: Codable {
    let kind: Event
    let at: Double
    let gag: Gag?
  }
  enum Corner: String, Codable { case left, middle, right }
  static let limit = 32
  static let tricks: [Gag] = [
    .phone, .steal, .prank, .nose, .sneeze, .peekaboo, .pig, .slide, .snack, .flap, .fishPeek,
  ]
  private(set) var recent: [Moment] = []
  private(set) var preference: [String: Double] = [:]
  private var places: [String: Double] = [:]
  // Independent starting traits; affection and trust can outweigh any of them.
  var affection = Double.random(in: 0...1)
  var curiosity = Double.random(in: 0...1)
  var caution = Double.random(in: 0...1)
  var drowsiness = Double.random(in: 0...1)
  // Optional keys keep the 0.9 habit record decodable in both directions.
  private var lastGrowth: Double?
  private(set) var alertness: Int?

  mutating func noticed() {
    alertness = min(3, max(0, alertness ?? 0) + 1)
  }

  mutating func slippedAway() {
    alertness = max(0, (alertness ?? 0) - 1)
  }

  // Change gradually, independently of short-lived mood. A burst of taps
  // counts once even when it produces several feedback events.
  private mutating func learn(_ event: Event, at now: Double) {
    if let lastGrowth, (0..<20).contains(now - lastGrowth) {
      // A head tap can turn into teasing. Let that change of intent count once.
      guard event == .teased || event == .interrupted,
        min(age(of: .teased, at: now), age(of: .interrupted, at: now)) >= 20
      else { return }
    }
    switch event {
    case .comforted, .stroked:
      affection += (1 - affection) * 0.055
      caution *= 0.97
    case .teased, .interrupted:
      caution += (1 - caution) * 0.07
      curiosity *= 0.97
    case .requested, .welcomed:
      curiosity += (1 - curiosity) * 0.055
      affection += (1 - affection) * 0.02
    case .fell, .settled: return
    }
    lastGrowth = now
  }

  mutating func trim() {
    if recent.count > Self.limit { recent = Array(recent.suffix(Self.limit)) }
  }

  mutating func prune(at now: Double) {
    recent.removeAll { !(0...86400).contains(now - $0.at) }
  }

  mutating func record(_ event: Event, at now: Double, gag: Gag? = nil) {
    learn(event, at: now)
    if recent.count >= Self.limit { recent.removeFirst(recent.count - Self.limit + 1) }
    recent.append(Moment(kind: event, at: now, gag: gag))
    guard let gag, Self.tricks.contains(gag) else { return }
    let feedback: Double
    switch event {
    case .requested: feedback = 0.13
    case .welcomed: feedback = 0.24
    case .interrupted: feedback = -0.32
    default: return
    }
    let value = bias(for: gag) * 0.90 + feedback
    preference[gag.rawValue] = min(1, max(-1, value))
  }

  func bias(for gag: Gag) -> Double {
    preference[gag.rawValue] ?? 0
  }

  func age(of event: Event, at now: Double) -> Double {
    guard let moment = recent.last(where: { $0.kind == event && $0.at <= now }) else {
      return .infinity
    }
    return now - moment.at
  }

  // A deliberate, gentle placement is a vote. A throw never teaches her to seek falls.
  mutating func settle(in place: Corner, at now: Double) {
    record(.settled, at: now)
    places = places.mapValues { $0 * 0.8 }
    places[place.rawValue, default: 0] += 1
  }

  var home: Corner? {
    guard let top = places.max(by: { $0.value < $1.value }), top.value >= 2.2 else { return nil }
    return Corner(rawValue: top.key)
  }

  var favorite: Gag? {
    guard let top = Self.tricks.max(by: { bias(for: $0) < bias(for: $1) }),
      bias(for: top) >= 0.3
    else { return nil }
    return top
  }

  var character: String {
    let values = [
      ("爱贴贴", affection), ("小淘气", curiosity), ("胆子小", caution), ("小瞌睡虫", drowsiness),
    ]
    return values.max(by: { $0.1 < $1.1 })!.0
  }

  var preferredSpot: String {
    switch home {
    case .left: return "左边"
    case .middle: return "中间"
    case .right: return "右边"
    case nil: return "还在挑地方"
    }
  }
}

enum Intention: Equatable {
  case wait, nap, stroll, climb, approach, retreat, home
  case play(Gag)
  case showPack, stunt, sneak
}

// Score only at a decision point. The motion state machine still owns every animation.
struct Mind {
  private var lastShow = -Double.infinity
  private var lastPrank = -Double.infinity
  private var lastPlayed: [Gag: Double] = [:]
  private(set) var lastSocial = -Double.infinity
  private var lastMoved = -Double.infinity

  mutating func started(_ intention: Intention, at time: Double) {
    switch intention {
    case .stunt, .sneak:
      lastPrank = time
      lastShow = time
    case .showPack: lastShow = time
    case .play(let gag):
      lastShow = time
      lastPlayed[gag] = time
    case .approach, .retreat:
      lastSocial = time
      lastMoved = time
    case .stroll, .climb, .home: lastMoved = time
    default: break
    }
  }

  func canPrank(_ m: Personality, at now: Double, level: MischiefLevel) -> Bool {
    guard now - lastPrank >= level.cooldown, now - lastMoved >= 12,
      now - lastShow >= 24, m.energy > 0.12 + m.habits.drowsiness * 0.09,
      m.mischief >= level.threshold, m.rhythm.preference(at: now) != .quiet else { return false }
    return [Habits.Event.fell, .comforted, .stroked, .teased].allSatisfy {
      m.habits.age(of: $0, at: now) >= 45
    }
  }

  func options(
    _ m: Personality, at now: Double, near: Bool, canClimb: Bool, awayFromHome: Bool,
    busy: Bool, playful: Bool, level: MischiefLevel = .playful, reacting: Bool = false,
    kind: PetKind = .baby, canSneak: Bool = false
  ) -> [(Intention, Double)] {
    let h = m.habits
    let sleepAt = 0.12 + h.drowsiness * 0.09
    if m.energy <= sleepAt { return [(.nap, 1)] }
    if busy { return [(.wait, 1)] }
    let rhythm = m.rhythm.preference(at: now)
    if rhythm == .quiet && !reacting {
      return awayFromHome && now - lastMoved > 60 ? [(.home, 1)] : [(.wait, 1)]
    }
    let pat = min(h.age(of: .comforted, at: now), h.age(of: .stroked, at: now))
    let teased = h.age(of: .teased, at: now)
    let fell = h.age(of: .fell, at: now)
    let moving = now - lastMoved < 12
    var choices: [(Intention, Double)] = [(.wait, moving ? 0.86 : 0.58)]
    if !moving && !reacting {
      choices.append((.stroll, 0.47 + 0.19 * m.energy))
      if awayFromHome { choices.append((.home, 0.77 + 0.17 * (1 - m.energy))) }
      if canClimb && fell > 65 + h.caution * 75 {
        choices.append((.climb, 0.71 + 0.16 * h.curiosity - 0.13 * h.caution))
      }
    }
    if near && now - lastSocial > 18 {
      if teased < 45 && teased <= pat && m.grudge > 0.35 {
        choices.append((.retreat, 1.65))
      } else if m.grudge < 0.45 {
        let trust = 0.22 + m.bond * 0.55 + h.affection * 0.18 + (rhythm == .social ? 0.25 : 0)
        choices.append((.approach, pat < 45 ? 1.6 : trust))
      }
    }
    guard rhythm != .quiet, now - lastShow >= (playful ? 24 : 28), fell > 12 else { return choices }
    if playful && !reacting && !near && canPrank(m, at: now, level: level)
    {
      // Match the other shows' baseline so a learned favorite still wins.
      let bonus: Double = level == .wild ? 0.15 : (level == .gentle ? 0.02 : 0.05)
      choices.append((.stunt, 0.07 + bonus + 0.61 * m.mischief + 0.11 * h.curiosity))
      if canSneak && level != .gentle {
        let goal = kind.sneakGoal
        if goal.map({ h.bias(for: $0) >= 0 && now - (lastPlayed[$0] ?? -.infinity) >= 65 }) ?? true {
          choices.append((.sneak, 0.85 + h.curiosity * 0.2 + bonus + (rhythm == .social ? 0.15 : 0)))
        }
      }
    }
    if kind.manifest != nil {
      if playful && now - lastShow >= 55 && (!reacting || near) {
        choices.append((.showPack, 0.14 + 0.36 * m.mischief))
      }
      return choices
    }
    // A deliberate hover can tempt her. Recent comfort and teasing win first,
    // and a dismissed trick has to regain the user's approval.
    if reacting {
      if playful && level != .gentle && near && m.mischief >= 0.50 && h.bias(for: .steal) >= 0
        && now - lastSocial > 18 && now - (lastPlayed[.steal] ?? -.infinity) >= 65
      {
        choices.append((.play(.steal), 1.30))
      }
      return choices
    }
    for gag in kind.tricks {
      if (!playful || level == .gentle) && [.steal, .prank, .pig, .fishPeek].contains(gag) {
        continue
      }
      guard now - (lastPlayed[gag] ?? -.infinity) >= ((gag == .pig || gag == .fishPeek) ? 120 : 65)
      else { continue }
      var value = 0.07 + 0.61 * m.mischief + 0.11 * h.curiosity + 0.31 * h.bias(for: gag)
      if gag == .steal { value += 0.40 * m.grudge + (near ? 0.03 : -0.16) }
      if gag == .peekaboo { value += 0.1 * m.bond }
      if gag == .pig || gag == .fishPeek { value += near ? 0.03 : -0.1 }
      if gag == .phone && teased < 60 && teased < pat { value += 0.13 }
      if gag == .snack { value += 0.11 * (1 - m.energy) }
      if gag == .slide { value += near ? -0.01 : 0.065 }
      if gag == .flap && near { value += 0.09 }
      if playful {
        switch gag {
        case .steal: value += near ? 0.09 : 0.16
        case .peekaboo, .prank: value += 0.045
        default: break
        }
        // Leave a clear margin for a pat or a retreat even with high grudge.
        value = min(value, 1.30)
      }
      choices.append((.play(gag), value))
    }
    return choices
  }

  // Only plausible alternatives enter the draw. A strong, immediate cue wins outright.
  static func pick(_ candidates: [(Intention, Double)], roll: Double) -> Intention {
    guard let best = candidates.map({ $0.1 }).max() else { return .wait }
    let cutoff = best - 0.20
    let finalists = candidates.filter { $0.1 > cutoff }
    var target = roll * finalists.reduce(0.0) { $0 + ($1.1 - cutoff) }
    for (intent, score) in finalists {
      target -= score - cutoff
      if target <= 0 { return intent }
    }
    return finalists.last?.0 ?? .wait
  }
}
