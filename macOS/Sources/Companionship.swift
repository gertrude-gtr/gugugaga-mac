// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Required Notice: gugugaga-mac (https://github.com/gertrude-gtr/gugugaga-mac)
import Darwin
import Foundation

// Six local four-hour intervals. Only votes from sustained activity or explicit
// interaction count. Silence, a sleeping Mac and elapsed time are not busy votes.
struct DailyRhythm: Codable {
  enum Preference { case quiet, neutral, social }
  private var weights = Array(repeating: 0.0, count: 6)
  private var lastVote: Double?
  private var lastDecay: Double?

  private func slot(_ now: Double) -> Int {
    // Only the local hour is needed. Avoid loading a full calendar/locale.
    guard var seconds = time_t(exactly: floor(now + Date.timeIntervalBetween1970AndReferenceDate))
    else { return 0 }
    var local = tm()
    guard localtime_r(&seconds, &local) != nil else { return 0 }
    return Int(local.tm_hour) / 4
  }

  mutating func age(at now: Double) {
    guard weights.count == 6, weights.allSatisfy({ $0.isFinite && abs($0) <= 6 }) else {
      self = DailyRhythm()
      return
    }
    if let lastVote, now < lastVote { self.lastVote = nil }
    guard let lastDecay, lastDecay <= now else { self.lastDecay = now; return }
    let days = floor((now - lastDecay) / 86400)
    if days >= 1 {
      let decay = pow(0.90, days)
      weights = weights.map { $0 * decay }
      self.lastDecay = lastDecay + days * 86400
    }
  }

  mutating func note(interaction: Bool, at now: Double) {
    if let lastVote, (0..<300).contains(now - lastVote) { return }
    age(at: now)
    let index = slot(now)
    weights[index] = max(-6, min(6, weights[index] * 0.85 + (interaction ? 1 : -1)))
    lastVote = now
  }

  func preference(at now: Double) -> Preference {
    guard weights.count == 6 else { return .neutral }
    let score = weights[slot(now)]
    if score > 2 { return .social }
    if score < -2 { return .quiet }
    return .neutral
  }

  func summary(at now: Double) -> String {
    switch preference(at: now) {
    case .quiet: return "这会儿通常很忙，我轻一点"
    case .social: return "这个点常陪我玩"
    case .neutral: return "还在熟悉你的作息"
    }
  }
}

// This detector exists only during a session. It doesn't store cursor positions.
struct ActivityRhythm {
  private var activeSeconds = 0.0
  private var stillSeconds = 0.0
  private var lastWelcome = -Double.infinity
  private var returnTime: Double?
  var resting: Bool { stillSeconds >= 300 }
  var returning: Bool { returnTime != nil }

  mutating func sample(moved: Bool, busy: Bool, dt: Double, clock: Double) -> Bool {
    guard dt > 0, dt <= 1 else { return false }
    if let time = returnTime, clock - time > 6 { returnTime = nil }
    if moved {
      if resting && clock - lastWelcome >= 600 { returnTime = clock }
      stillSeconds = 0
    } else {
      stillSeconds += dt
    }
    activeSeconds = busy ? activeSeconds + dt : 0
    if activeSeconds >= 20 {
      activeSeconds = 0
      return true
    }
    return false
  }

  mutating func welcome(at clock: Double, busy: Bool) -> Bool {
    guard let time = returnTime else { return false }
    if clock - time > 6 { returnTime = nil; return false }
    guard !busy && clock - time >= 0.8 else { return false }
    lastWelcome = clock
    returnTime = nil
    return true
  }

  mutating func cancel() {
    stillSeconds = 0
    activeSeconds = 0
    returnTime = nil
  }
}

// A bounded, interruptible sequence. Every branch ends in an existing action
// or idle. It never owns an OS pointer, a timer, an image, or a window.
struct SneakPlan {
  enum Phase { case watching, sneaking, innocent, checking }
  enum Result { case ongoing, spotted, caught, finish, abandon }
  let manual: Bool
  let feignSleep: Bool
  let patience: Double
  private(set) var phase: Phase = .watching
  private(set) var elapsed = 0.0
  private(set) var discoveries = 0
  private var clearFor = 0.0
  private var age = 0.0

  init(manual: Bool, habits: Habits, level: MischiefLevel) {
    self.manual = manual
    feignSleep = (habits.alertness ?? 0) >= 2
    patience = 0.55 + 0.55 * habits.caution + (level == .wild ? 0 : 0.25)
  }

  var feeling: String {
    switch phase {
    case .watching: return "偷偷瞄一眼"
    case .sneaking: return "嘘……就差一点点"
    case .innocent: return feignSleep ? "呼……我睡着啦" : "我什么都没干呀"
    case .checking: return "走了吗？"
    }
  }

  private mutating func enter(_ next: Phase) {
    phase = next
    elapsed = 0
    clearFor = 0
  }

  mutating func step(_ dt: Double, watched: Bool, approached: Bool, busy: Bool) -> Result {
    elapsed += dt
    age += dt
    guard age < 10 else { return .abandon }
    if phase != .innocent && approached {
      discoveries += 1
      if discoveries == 2 { return .caught }
      enter(.innocent)
      return .spotted
    }
    if busy && !manual && phase != .innocent { return .abandon }
    switch phase {
    case .watching:
      if elapsed >= patience { enter(.sneaking) }
    case .sneaking:
      if elapsed >= 1.36 { return .finish }
    case .innocent:
      clearFor = watched || busy ? 0 : clearFor + dt
      if elapsed >= 4 { return .abandon }
      if elapsed >= 1 && clearFor >= 0.55 { enter(.checking) }
    case .checking:
      if elapsed >= 0.62 { enter(.sneaking) }
    }
    return .ongoing
  }

  func pose(kind: PetKind, distance: CGFloat, height: CGFloat) -> Pose {
    switch phase {
    case .watching:
      if elapsed < 0.17 { return .blink }
      if elapsed < patience * 0.72 { return .glance }
      return kind == .penguin ? .sly : .smirk
    case .sneaking:
      if elapsed >= 1.09 { return kind == .penguin ? .fish : .spy }
      if distance < 0.01 { return .glance }
      let steps: [Pose] = [.stride1,.stride2,.stride3,.stride4,.stride5,.stride6,.stride7,.stride8]
      return steps[Int(distance / (height * 0.64) * 8) % 8]
    case .innocent:
      if elapsed < 0.15 { return .caught }
      if feignSleep { return elapsed < 0.30 ? .lid : .asleep }
      if kind == .penguin { return .loaf }
      return elapsed < 0.48 ? .blink : .calm
    case .checking:
      return elapsed < 0.20 ? .cover : .spy
    }
  }
}
