// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Required Notice: gugugaga-mac (https://github.com/gertrude-gtr/gugugaga-mac)
import Foundation

enum CompanionTests {
  static let bounds = CGRect(x: -1280, y: 34, width: 1280, height: 720)

  static func check() throws {
    for kind in PetKind.builtIns {
      for rate in [12, 30, 60] {
        interaction(kind, rate: rate, success: .act(kind.sneakGoal!), caught: .act(.busted))
      }
      returning(kind, greeting: .act(kind.greeting))
    }
    try learning()
    decisions()
    activitySignals()
    print("PASS · sneak, twice caught, fake sleep, abandon, touch, drag, return and opt-out")
  }

  static func interaction(_ kind: PetKind, rate: Int, success: Mode, caught: Mode) {
    let p = Pet(bounds: bounds, size: 144, memory: kind.freshMemory(), kind: kind)
    let dt = 1 / Double(rate)
    let far = CGPoint(x: p.point.x - p.h * 3, y: p.point.y + p.h * 0.6)
    var near: CGPoint { CGPoint(x: p.point.x, y: p.point.y + p.h * 0.6) }
    func advance(_ point: CGPoint, _ seconds: Double = 0) {
      for _ in 0..<max(1, Int(Double(rate) * seconds)) {
        p.observePointer(point, elapsed: dt)
        p.tick(dt)
        assert(!p.realPointerAct && p.point.x >= bounds.minX && p.point.x <= bounds.maxX)
        if p.plan != nil {
          if kind.manifest == nil { assert(kind.poses.contains(p.look.pose)) }
          else { assert(p.look.tile != nil) }
        }
      }
    }
    advance(far)
    let start = p.point.x
    p.startSneak()
    advance(far, 1.6)
    assert(p.plan?.phase == .sneaking && p.point.x < start)
    advance(near)
    assert(p.plan?.phase == .innocent && p.plan?.discoveries == 1)
    let stopped = p.point.x
    advance(far, 1.1)
    assert(p.plan?.phase == .checking && p.point.x == stopped)
    advance(near)
    assert(p.mode == caught && p.plan == nil && p.memory.habits.alertness == 2)
    p.startSneak()
    advance(far)
    advance(near, 0.55)
    assert(p.plan?.feignSleep == true && p.look.pose == .asleep)
    advance(far, 3.2)
    assert(p.mode == success && p.plan == nil)
    p.startSneak()
    advance(far)
    advance(near, 4.3)
    assert(p.mode == .idle)
    p.startSneak()
    p.touch(head: false)
    assert(p.mode == caught)
    p.startSneak()
    p.carry(to: p.point, on: bounds)
    assert(p.mode == .carried && p.plan == nil)
    p.startSneak(manual: false)
    p.playful = false
    p.tick(dt)
    assert(p.mode == .idle)
    p.startSneak()
    p.tick(dt)
    assert(p.plan != nil)
    p.suspendAttention()
    assert(p.mode == .idle && p.plan == nil)
    p.startSneak()
    p.forgetInteractions()
    assert(p.mode == .idle && p.memory.habits.alertness == nil)

    // Her walking up to the pointer is not a discovery.
    p.playful = true
    let target = CGPoint(x: p.point.x + p.h * 1.5, y: near.y)
    advance(target)
    p.startSneak(manual: false)
    advance(target, 2.9)
    assert(p.mode == success && !p.realPointerAct)
  }

  static func returning(_ kind: PetKind, greeting: Mode) {
    let p = Pet(bounds: bounds, size: 144, kind: kind)
    p.level = .wild
    let outside = CGPoint(x: p.point.x - p.h, y: p.point.y + p.h * 0.5)
    let face = CGPoint(x: p.point.x, y: outside.y)
    for _ in 0..<601 {
      p.observePointer(outside, elapsed: 0.5)
      p.tick(0.5, waitingForClick: true)
    }
    assert(p.rhythmSummary == DailyRhythm().summary(at: 0))
    for _ in 0..<10 {
      p.observePointer(face, elapsed: 0.1)
      p.tick(0.1)
    }
    assert(p.welcoming && p.mode == greeting && !p.realPointerAct)
    for _ in 0..<6 {
      let before = p.t
      p.tick(0.1)
      assert(p.voiceLine(since: before) == nil)
    }
    p.touch(head: true)
    assert(!p.welcoming)
    var detector = ActivityRhythm()
    for i in 1...300 { _ = detector.sample(moved: false, busy: false, dt: 1, clock: Double(i)) }
    _ = detector.sample(moved: true, busy: true, dt: 1, clock: 301)
    assert(!detector.welcome(at: 302, busy: true) && !detector.welcome(at: 308, busy: false))
    for i in 309...608 { _ = detector.sample(moved: false, busy: false, dt: 1, clock: Double(i)) }
    _ = detector.sample(moved: true, busy: false, dt: 1, clock: 609)
    assert(detector.welcome(at: 610, busy: false))
    for i in 611...910 { _ = detector.sample(moved: false, busy: false, dt: 1, clock: Double(i)) }
    _ = detector.sample(moved: true, busy: false, dt: 1, clock: 911)
    assert(!detector.welcome(at: 912, busy: false))
  }

  private static func decisions() {
    var mind = Mind()
    var m = Personality()
    m.mischief = 1
    func available(_ level: MischiefLevel = .playful, enabled: Bool = true, busy: Bool = false,
      near: Bool = false, inReach: Bool = true) -> Bool {
      mind.options(m, at: 1000, near: near, canClimb: true, awayFromHome: false, busy: busy,
        playful: enabled, level: level, canSneak: inReach).contains { $0.0 == .sneak }
    }
    assert(available() && available(.wild) && !available(.gentle))
    assert(!available(enabled: false) && !available(busy: true))
    assert(!available(near: true) && !available(inReach: false))
    mind.started(.sneak, at: 990)
    assert(!available())
    mind = Mind()
    m.habits.record(.interrupted, at: 600, gag: .steal)
    assert(!available())
    var plan = SneakPlan(manual: false, habits: m.habits, level: .wild)
    assert(plan.step(0.1, watched: false, approached: false, busy: true) == .abandon)
    assert(plan.step(10, watched: false, approached: false, busy: false) == .abandon)
  }

  private static func activitySignals() {
    let date = Calendar.current.date(from: DateComponents(year: 2026, month: 6, day: 3, hour: 13))!
    let now = date.timeIntervalSinceReferenceDate
    for enabled in [false, true] {
      let pet = Pet(bounds: bounds, size: 144)
      pet.syncTime(to: date)
      for i in 0..<6500 {
        let location = CGPoint(x: i % 2 == 0 ? -800 : -780, y: 200)
        pet.observePointer(location, elapsed: 0.1, trackActivity: enabled)
        pet.tick(0.1, waitingForClick: true)
      }
      pet.memory.mischief = 1
      pet.memory.energy = 1
      assert(pet.memory.rhythm.preference(at: now + 650) == (enabled ? .quiet : .neutral))
      let choices = Mind().options(pet.memory, at: now + 650, near: false, canClimb: true,
        awayFromHome: false, busy: false, playful: true, canSneak: true)
      if enabled { assert(choices.map { $0.0 } == [.wait]) }
      else { assert(choices.contains { $0.0 == .sneak }) }
    }
    let pet = Pet(bounds: bounds, size: 144)
    pet.syncTime(to: date)
    pet.memory.habits.caution = 0.5
    for _ in 0..<3 { pet.touch(head: true) }
    assert(pet.memory.habits.caution > 0.5)
    pet.startSneak()
    pet.syncTime(to: date.addingTimeInterval(300))
    assert(pet.plan == nil)
  }

  private static func learning() throws {
    let date = Calendar.current.date(from: DateComponents(year: 2026, month: 5, day: 12, hour: 9))!
    let now = date.timeIntervalSinceReferenceDate
    var h = Habits()
    h.affection = 0.5
    h.caution = 0.5
    h.curiosity = 0.5
    h.record(.stroked, at: now)
    let once = h.affection
    for _ in 0..<100 { h.record(.stroked, at: now + 1) }
    assert(once > 0.5 && h.affection == once && h.caution < 0.5)
    h.record(.teased, at: now + 21)
    assert(h.caution > 0.5 && h.curiosity < 0.5)
    h.record(.comforted, at: now + 42)
    assert(h.affection > once)
    h.noticed()
    h.noticed()
    var social = DailyRhythm()
    var focus = DailyRhythm()
    for i in 0..<299 { social.note(interaction: true, at: now + Double(i)) }
    assert(social.preference(at: now) == .neutral)
    for i in 0..<3 {
      let at = now + Double(i * 301)
      focus.note(interaction: false, at: at)
      social.note(interaction: true, at: at)
    }
    assert(social.preference(at: now + 610) == .social && focus.preference(at: now + 610) == .quiet)
    assert(social.preference(at: now + 14400) == .neutral)
    let suite = "companion.test." + UUID().uuidString
    let defaults = UserDefaults(suiteName: suite)!
    defer { defaults.removePersistentDomain(forName: suite) }
    let store = PetStore(prefs: defaults)
    let time = date.addingTimeInterval(620)
    let pet = store.load(.baby, bounds: bounds, size: 144, now: time)
    pet.memory.habits = h
    pet.memory.rhythm = social
    store.save(pet, now: time)
    let copy = store.load(.baby, bounds: bounds, size: 144, now: time)
    assert(copy.memory.habits.alertness == 2 && copy.memory.habits.affection == h.affection)
    assert(copy.memory.rhythm.preference(at: now) == .social)
    let other = store.load(.penguin, bounds: bounds, size: 144, now: time)
    assert(other.memory.habits.alertness == nil && other.memory.rhythm.preference(at: now) == .neutral)
    copy.forgetInteractions()
    assert(copy.memory.rhythm.preference(at: now) == .neutral)
    focus.age(at: now + 10 * 86400)
    assert(focus.preference(at: now + 10 * 86400) == .neutral)
    let data = try JSONEncoder().encode(pet.memory)
    var legacy = try JSONSerialization.jsonObject(with: data) as! [String: Any]
    legacy["rhythm"] = nil
    var habits = legacy["habits"] as! [String: Any]
    habits["alertness"] = nil
    habits["lastGrowth"] = nil
    legacy["habits"] = habits
    let old = try JSONDecoder().decode(Personality.self, from: JSONSerialization.data(withJSONObject: legacy))
    assert(old.habits.affection == h.affection && old.habits.recent.count == 32)
    assert(old.rhythm.preference(at: now) == .neutral && old.habits.alertness == nil)
    let rhythmSize = try JSONEncoder().encode(social).count
    assert(rhythmSize < 256 && data.count < 4096)
    print("PASS · 0.9 migration, isolated traits, bounded learning, reset and decay, rhythm \(rhythmSize) bytes")
  }
}
