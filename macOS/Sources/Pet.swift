import CoreGraphics
import Foundation

enum Pose: Int, CaseIterable {
  case grin, glance, nose, glare, thief, phone, pig, peek, hiding
  case stride1, stride2, stride3, stride4, stride5, stride6, stride7, stride8
  case climb1, climb2, climb3, climb4, climb5, climb6, climb7, climb8
  case reach, bend, pull, stretch, mantle, turn, swing, kick, sitting, surprised
  case pigLook, pigChin, pigCheek
  case dash1, dash2, dash3, stash, slipper, inspect, speak, answer
  case lid, smirk, pout, hand, lip, brace, knees
  case calm, blink, crouch, asleep
  case plop, sock, unsure, misty, sob, wail, rub, peekEye
  case rubHigh, wipe, relief, reachFoot, shoeOn, pushUp, bow, looseShoe
  case caught, cheeks, cover, spy, tongue
  case dangle, airborne, impact, twitch, inhale, achoo, sniff
  case loaf, sly, skid, glide, brake, wings, wave, fish, nibble, chew, crumbs
}
enum Gag: String, CaseIterable, Codable {
  case tumble = "摔个屁股墩"
  case peekaboo = "躲猫猫"
  case sneeze = "忍不住的喷嚏"
  case steal = "偷走光标"
  case busted = "被抓包了"
  case phone = "拖鞋来电"
  case pig = "小猪贴脸"
  case prank = "碰瓷"
  case sulk = "气鼓鼓"
  case happy = "摸摸头"
  case nose = "抠鼻子"
  case chill = "戴耳机摸鱼"
  case slide = "肚皮滑行"
  case snack = "偷吃小鱼干"
  case flap = "扑棱小翅膀"
  case fishPeek = "顶鱼探头"
  var duration: Double {
    switch self {
    case .tumble: return 6.18
    case .peekaboo: return 4.1
    case .sneeze: return 3.75
    case .steal: return 5.3
    case .busted: return 3.05
    case .phone: return 4.8
    case .chill: return 8.4
    case .slide: return 2.9
    case .snack: return 3.65
    case .flap: return 2.32
    case .pig, .fishPeek: return 5.65
    case .prank: return 3.1
    case .sulk: return 3.4
    case .happy: return 1.8
    case .nose: return 3.6
    }
  }
}
enum Mode: Equatable {
  case idle, walk, climb, hop, sit, fall, land, carried, sleep, sneak
  case act(Gag)
  case routine(String)
  case stunt(Prank)
}
struct Personality: Codable {
  var bond = 0.0, grudge = 0.0, energy = 0.8, mischief = 0.3
  var saved = Date()
  var habits = Habits()
  var rhythm = DailyRhythm()
  init() {}
  init(from decoder: Decoder) throws {
    let data = try decoder.container(keyedBy: CodingKeys.self)
    bond = try data.decode(Double.self, forKey: .bond)
    grudge = try data.decode(Double.self, forKey: .grudge)
    energy = try data.decode(Double.self, forKey: .energy)
    mischief = try data.decode(Double.self, forKey: .mischief)
    saved = try data.decode(Date.self, forKey: .saved)
    // 0.3.x has only the original four moods. Keep them when upgrading.
    if let prior = try? data.decode(Habits.self, forKey: .habits) { habits = prior }
    if let prior = try? data.decode(DailyRhythm.self, forKey: .rhythm) { rhythm = prior }
    habits.trim()
  }
  mutating func rest(since now: Date) {
    let elapsed = max(0, now.timeIntervalSince(saved))
    grudge = max(0, grudge - elapsed / 180)
    energy = min(1, energy + elapsed / 900)
    saved = now
    habits.prune(at: now.timeIntervalSinceReferenceDate)
    rhythm.age(at: now.timeIntervalSinceReferenceDate)
  }
  var feeling: String {
    if grudge > 0.55 { return "还在记仇" }
    if energy < 0.22 { return "眼皮打架" }
    if mischief > 0.7 { return "憋着坏" }
    return bond > 0.45 ? "有点黏人" : "心情不错"
  }
}
struct Ledge {
  let id: Int
  var box: CGRect
}
struct Climb {
  var ledge: Ledge
  let side: CGFloat
  var seatFraction: CGFloat? = nil
  func start(_ h: CGFloat) -> CGFloat {
    (side < 0 ? ledge.box.minX : ledge.box.maxX) + side * h * 0.29
  }
  func seat(_ h: CGFloat) -> CGPoint {
    let x =
      seatFraction.map { ledge.box.minX + $0 * ledge.box.width } ?? (start(h) - side * h * 0.74)
    // Leave the left end of the title bar free for the window controls.
    let left = ledge.box.minX + 82 + h * 0.21
    let right = ledge.box.maxX - h * 0.32
    return CGPoint(x: max(left, min(right, x)), y: ledge.box.maxY - h * 0.226)
  }
  func fits(_ bounds: CGRect, _ h: CGFloat) -> Bool {
    let p = seat(h)
    let clearance = min(start(h) - bounds.minX, bounds.maxX - start(h))
    return clearance >= h * 0.32 && ledge.box.width > max(150, 82 + h * 0.53)
      && p.y > bounds.minY + h * 0.45 && p.y + h * 1.08 <= bounds.maxY
      && p.x > bounds.minX + h * 0.35 && p.x < bounds.maxX - h * 0.35
  }
}
struct Shoe: Equatable {
  var center: CGPoint
  var height, angle: CGFloat
}
struct Look: Equatable {
  var pose: Pose
  var x, y, size: CGFloat
  var flip = false
  var shoe: Shoe?
  var tile: Int?
  var props: [StageProp] = []
  var stage: CGRect?
}

final class Pet {
  let kind: PetKind
  private(set) var mode: Mode = .idle
  private(set) var clock = 0.0
  private(set) var t = 0.0
  private(set) var route: Climb?
  var bounds: CGRect
  var h: CGFloat
  var point: CGPoint
  var memory: Personality
  var ledges: [Ledge] = []
  var nearMouse = false
  var mouseX: CGFloat = 0
  var autoClimb = true
  var playful = true
  var level: MischiefLevel = .playful
  private(set) var realPointerAct = false
  private(set) var scene: PrankScene?
  private(set) var plan: SneakPlan?
  private var activity = ActivityRhythm()
  private(set) var welcoming = false
  private var lastMotion = 0.0
  private var watched = false
  private var approached = false
  private var mayInvite = false
  private var lastPrank: Prank?
  private var destination: CGFloat = 0, velocity: CGFloat = 0, drift: CGFloat = 0
  private var sign: CGFloat = 1, distance: CGFloat = 0, liftStart: CGFloat = 0
  private var walkSpeed: CGFloat = 0
  private var timer = 5.0, nextBlink = 2.6, blinkEnd = 0.0, lastTap = -10.0
  private var lastTrip = -60.0
  private var mind = Mind()
  private var epoch: Double
  private var moment: Double { epoch + clock }
  private var afterWalk: Gag?
  private var suggested: Gag?
  private var lastPointer: CGPoint?
  private var nearSince: Double?
  private var busyUntil = -1.0
  private var motionTime = 0.0
  private(set) var busy = false
  private var touches = 0
  private var shake: CGFloat = 0
  private var dragStart = CGPoint.zero
  private var fallHeight: CGFloat = 0
  private(set) var comfortAt: Double?
  private var leftShoe = false
  var needsComfort: Bool { mode == .act(.tumble) && comfortAt == nil && t < 4.12 }
  var feeling: String {
    if let plan { return plan.feeling }
    if let scene { return scene.status }
    if needsComfort { return "等你哄哄" }
    if mode == .act(.busted) { return "我可什么都没干" }
    if mode == .sleep { return "睡着了" }
    if busy { return "等你忙完" }
    let h = memory.habits
    let fell = h.age(of: .fell, at: moment)
    if h.age(of: .comforted, at: moment) < min(45, fell, h.age(of: .teased, at: moment)) {
      return "刚被哄好"
    }
    if fell < 65 + h.caution * 75 { return "刚摔过，先不爬高" }
    return memory.feeling
  }
  var rhythmSummary: String { memory.rhythm.summary(at: moment) }
  func noteInteraction() {
    activity.cancel()
    memory.rhythm.note(interaction: true, at: moment)
  }
  func requestPrank(goal: Gag? = nil) {
    noteInteraction()
    memory.habits.record(.requested, at: moment, gag: goal)
  }
  func suspendAttention() {
    activity.cancel()
    lastPointer = nil
    lastMotion = clock
    nearSince = nil
    nearMouse = false
    mayInvite = false
    watched = false
    approached = false
    busyUntil = -1
    motionTime = 0
    busy = false
    if plan != nil { enter(.idle) }
  }
  // Age interactions while hidden or suspended without advancing the animation.
  func syncTime(to date: Date) {
    let time = date.timeIntervalSinceReferenceDate
    if abs(time - moment) > 60 { suspendAttention() }
    epoch = time - clock
    memory.saved = date
    memory.habits.prune(at: time)
    memory.rhythm.age(at: time)
  }
  func forgetInteractions() {
    suspendAttention()
    memory = kind.freshMemory()
    memory.saved = Date(timeIntervalSinceReferenceDate: moment)
    mind = Mind()
    touches = 0
    lastTap = -10
    nearSince = nil
    suggested = nil
    afterWalk = nil
  }
  init(bounds: CGRect, size: CGFloat, memory: Personality = Personality(), kind: PetKind = .baby) {
    self.kind = kind
    self.bounds = bounds
    self.h = size
    self.memory = memory
    self.epoch = memory.saved.timeIntervalSinceReferenceDate
    self.point = CGPoint(x: bounds.midX + bounds.width * 0.23, y: bounds.minY)
    reset(bounds)
  }
  private func enter(_ value: Mode) {
    scene = nil
    welcoming = false
    plan = nil
    approached = false
    realPointerAct = false
    nearSince = nil
    afterWalk = nil
    suggested = nil
    mode = value
    t = 0
    comfortAt = nil
    if value == .act(.tumble) {
      memory.habits.record(.fell, at: moment)
      leftShoe = point.x > bounds.midX
      touches = 0
      lastTap = -10
    }
    if value == .walk { walkSpeed = 0 }
    if value == .idle { timer = .random(in: 3...8) }
    if value == .sit { timer = .random(in: 8...18) }
    if value == .sleep { timer = .random(in: 18...35) }
  }
  private func safeX(_ x: CGFloat) -> CGFloat {
    let margin = min(bounds.width / 2, h * (kind.manifest.map { $0.aspect / 2 } ?? 0.38))
    return min(bounds.maxX - margin, max(bounds.minX + margin, x))
  }
  func reset(_ frame: CGRect) {
    bounds = frame
    point = CGPoint(x: safeX(point.x), y: frame.minY)
    route = nil
    enter(.idle)
  }
  func bestRoute(_ windows: [Ledge]) -> Climb? {
    for window in windows {
      let sides: [CGFloat] = point.x < window.box.midX ? [-1, 1] : [1, -1]
      for side in sides {
        let plan = Climb(ledge: window, side: side)
        if plan.fits(bounds, h) { return plan }
      }
    }
    return nil
  }
  func updateWindows(_ windows: [Ledge]) {
    ledges = windows
    guard var plan = route else { return }
    guard let current = windows.first(where: { $0.id == plan.ledge.id }) else {
      detach()
      return
    }
    plan.ledge = current
    guard plan.fits(bounds, h) else {
      detach()
      return
    }
    route = plan
    switch mode {
    case .walk: destination = plan.start(h)
    case .sit: point = plan.seat(h)
    case .climb: point.x = plan.start(h)
    case .hop: positionHop(plan)
    default: break
    }
  }
  private func detach() {
    route = nil
    if mode == .walk { enter(.idle) } else { drop() }
  }
  func climb(_ plan: Climb) {
    guard plan.fits(bounds, h) else { return }
    reset(bounds)
    route = plan
    destination = plan.start(h)
    lastTrip = clock
    distance = 0
    enter(.walk)
  }
  func perch(_ plan: Climb, at x: CGFloat) {
    var spot = plan
    spot.seatFraction = (x - plan.ledge.box.minX) / plan.ledge.box.width
    route = spot
    point = spot.seat(h)
    lastTrip = clock
    enter(.sit)
  }
  func walk(to x: CGFloat) {
    reset(bounds)
    destination = safeX(x)
    distance = 0
    enter(.walk)
  }
  func greet() {
    if kind.manifest != nil { playRoutine("greet") } else { perform(kind.greeting) }
  }

  func playRoutine(_ key: String) {
    guard let m = kind.manifest, PetManifest.actions.contains(key) else { return }
    route = nil
    point = CGPoint(x: safeX(point.x), y: bounds.minY)
    mind.started(.showPack, at: moment)
    enter(.routine(m.clips[key] == nil ? "tap" : key))
  }

  func perform(_ gag: Gag) {
    if kind.manifest != nil {
      // Shared social decisions may finish a walk by greeting or retreating.
      if gag == .happy { playRoutine("pat") }
      else if gag == .peekaboo || gag == .sulk { playRoutine("tease") }
      return
    }
    guard kind.acts.contains(gag) else { return }
    if gag == .tumble {
      if point.y <= bounds.minY + h * 0.45 {
        point.y = min(bounds.maxY - h, bounds.minY + 1.45 * h)
      }
      drop()
      return
    }
    route = nil
    point.y = bounds.minY
    point.x = safeX(point.x)
    sign = point.x < bounds.midX ? 1 : -1
    enter(.act(gag))
  }
  func request(_ gag: Gag) {
    guard kind.acts.contains(gag) else { return }
    noteInteraction()
    if kind.tricks.contains(gag) {
      memory.habits.record(.requested, at: moment, gag: gag)
      mind.started(.play(gag), at: moment)
    }
    perform(gag)
  }
  func useRealPointer() {
    guard mode == .act(.steal) && t == 0 else { return }
    realPointerAct = true
  }
  func losePointer() {
    guard realPointerAct else { return }
    // Before the grab she can still play with the prop. Mid-run she gets caught.
    if t < 1.02 { realPointerAct = false } else { perform(.busted) }
  }
  var handPosition: CGPoint {
    let lift = 0.022 * (1 - cos(dashProgress(t) * 5 * 4 * Double.pi))
    return CGPoint(x: point.x + sign * h * 0.14, y: point.y + h * (0.33 + lift))
  }
  private var caughtInTheAct: Bool {
    guard playful else { return false }
    switch mode {
    case .act(.steal): return (1.09..<5.04).contains(t)
    case .act(.prank): return (0.57..<2.20).contains(t)
    case .act(.snack): return (0.40..<3.05).contains(t)
    case .act(.nose): return (0.50..<3.27).contains(t)
    default: return false
    }
  }
  func playPrank(_ trick: Prank, hidingPlace: Int = Int.random(in: -1...1)) {
    if scene != nil { point.x = look.x }
    reset(bounds)
    touches = 0
    lastTap = -10
    lastPrank = trick
    mind.started(.stunt, at: moment)
    enter(.stunt(trick))
    scene = PrankScene(trick, x: point.x, bounds: bounds, hidingPlace: hidingPlace)
  }

  func touch(head: Bool, target: Int? = nil) {
    noteInteraction()
    if plan != nil {
      memory.habits.noticed()
      finishSneak(caught: true)
      return
    }
    if scene != nil {
      scene?.tap(target, at: t)
      return
    }
    if mode == .act(.tumble) {
      if needsComfort {
        comfortAt = max(0.32, t)
        memory.bond = min(1, memory.bond + 0.09)
        memory.grudge = max(0, memory.grudge - 0.24)
        memory.habits.record(.comforted, at: moment)
      }
      return
    }
    if mode == .fall { return }
    if mode == .act(.pig) || mode == .act(.fishPeek) {
      interruptSuggestion()
      reset(bounds)
      return
    }
    if mode == .sit || mode == .climb || mode == .hop {
      drop()
      return
    }
    touches = clock - lastTap < 1.5 ? touches + 1 : 1
    lastTap = clock
    if touches > 2 {
      memory.habits.record(.teased, at: moment)
      memory.grudge = min(1, memory.grudge + 0.67)
      memory.mischief = 1
      perform(.sulk)
      return
    }
    if head {
      if let suggested, t > 0.25 {
        memory.habits.record(.welcomed, at: moment, gag: suggested)
      }
      memory.habits.record(.stroked, at: moment)
      memory.bond = min(1, memory.bond + 0.065)
      memory.grudge = max(0, memory.grudge - 0.3)
    }
    if caughtInTheAct {
      memory.habits.noticed()
      perform(.busted)
    } else if head {
      perform(.happy)
    } else {
      memory.mischief = min(1, memory.mischief + 0.14)
      if kind.manifest != nil { playRoutine(touches > 1 ? "doubleTap" : "tap") }
      else { perform(touches > 1 ? kind.doubleTap : kind.tap) }
    }
  }
  func carry(to p: CGPoint, on screen: CGRect) {
    if mode != .carried {
      if plan != nil { memory.habits.record(.interrupted, at: moment, gag: kind.sneakGoal) }
      activity.cancel()
      interruptSuggestion()
      route = nil
      shake = 0
      if scene != nil {
        let a = look
        point = CGPoint(x: a.x, y: a.y)
      }
      dragStart = point
      enter(.carried)
    }
    bounds = screen
    let next = CGPoint(x: safeX(p.x), y: min(screen.maxY - h, max(p.y, screen.minY)))
    shake += hypot(point.x - next.x, point.y - next.y)
    point = next
  }
  func drop(horizontal speed: CGFloat = 0) {
    fallHeight = max(0, point.y - bounds.minY)
    if mode == .carried && shake - hypot(point.x - dragStart.x, point.y - dragStart.y) > h * 6 {
      memory.grudge = min(1, memory.grudge + 0.47)
      memory.mischief = 1
      memory.habits.record(.teased, at: moment)
    } else if mode == .carried && fallHeight < 0.45 * h && abs(speed) < h * 0.5 {
      let u = (point.x - bounds.minX) / bounds.width
      memory.habits.settle(in: u < 0.33 ? .left : u > 0.67 ? .right : .middle, at: moment)
    }
    route = nil
    velocity = 0
    drift = max(-h * 2, min(h * 2, speed))
    enter(.fall)
  }
  private func interruptSuggestion() {
    guard let suggested else { return }
    memory.habits.record(.interrupted, at: moment, gag: suggested)
    self.suggested = nil
  }
  // Only the current and previous cursor sample are needed, neither is persisted.
  func observePointer(
    _ p: CGPoint, elapsed dt: Double, allowFlop: Bool = true, trackActivity: Bool = true
  ) {
    let previous = lastPointer
    let moved = lastPointer.map { hypot(p.x - $0.x, p.y - $0.y) > 2 } ?? false
    lastPointer = p
    motionTime = min(1, max(0, motionTime + (moved ? dt : -dt * 1.5)))
    if motionTime >= 0.65 { busyUntil = clock + 2.5 }
    busy = clock < busyUntil
    if moved { lastMotion = clock }
    if trackActivity && mode != .carried
      && activity.sample(moved: moved, busy: busy, dt: dt, clock: clock) {
      memory.rhythm.note(interaction: false, at: moment)
    }
    mouseX = p.x
    let range = hypot(p.x - point.x, p.y - point.y - h * 0.6) / h
    let near = range < (nearMouse ? 1.55 : 1.35)
    // Require the owner to come back towards her. Her own footsteps must
    // never count as a discovery, even if she reaches a stationary cursor.
    let looking = range < (watched ? 1.40 : 1.05)
    if plan != nil && moved && looking && !watched { approached = true }
    watched = looking
    mayInvite = allowFlop && bounds.contains(p) && range <= 3.8 && clock - lastMotion >= 1.2
    if !near || busy || activity.returning { nearSince = nil }
    else if !nearMouse && mode == .idle { nearSince = clock }
    nearMouse = near
    // A pass across the belly can happen between two slow idle ticks.
    // Require a fresh approach, never a stationary pointer, drag or long jump.
    guard allowFlop, level == .wild, playful, !busy, !activity.returning, mode == .idle, t > 0.4,
      let previous, dt > 0, dt <= 0.25 else { return }
    let dx = p.x - previous.x, dy = p.y - previous.y
    let travel = hypot(dx, dy)
    let x = point.x - previous.x, y = point.y + h * 0.49 - previous.y
    guard travel > h * 0.04, travel < h * 2.5, hypot(x, y) > h * 0.40 else { return }
    let u = min(1, max(0, (dx * x + dy * y) / (travel * travel)))
    if hypot(x - u * dx, y - u * dy) <= h * 0.40,
      mind.canPrank(memory, at: moment, level: level) {
      playPrank(.flop)
      memory.mischief = 0.2
    }
  }
  private var homeX: CGFloat? {
    guard let home = memory.habits.home else { return nil }
    let margin = max(h * 0.55, bounds.width * 0.10)
    switch home {
    case .left: return safeX(bounds.minX + margin)
    case .right: return safeX(bounds.maxX - margin)
    case .middle: return bounds.midX
    }
  }
  private func decide(reacting: Bool = false) {
    let plan = autoClimb && clock - lastTrip > 55 ? bestRoute(ledges) : nil
    let home = homeX
    let candidates = mind.options(
      memory, at: moment, near: nearMouse,
      canClimb: plan != nil, awayFromHome: home.map { abs(point.x - $0) > h } ?? false,
      busy: busy, playful: playful, level: level, reacting: reacting, kind: kind, canSneak: mayInvite)
    let intent = Mind.pick(candidates, roll: Double.random(in: 0..<1))
    if intent != .stunt && intent != .sneak { mind.started(intent, at: moment) }
    switch intent {
    case .sneak: startSneak(manual: false)
    case .stunt:
      guard let next = level.idleChoices(after: lastPrank).randomElement() else { return }
      playPrank(next)
      memory.mischief = 0.2
    case .showPack: playRoutine("tap")
    case .wait:
      timer = t + Double.random(in: 3...8)
    case .nap: enter(.sleep)
    case .climb: if let plan { climb(plan) }
    case .home: if let home { walk(to: home) }
    case .stroll:
      let stride = h * CGFloat.random(in: 1.2...3.5)
      let right =
        point.x < bounds.minX + stride || (point.x <= bounds.maxX - stride && Bool.random())
      walk(to: point.x + (right ? stride : -stride))
    case .approach:
      // Stop beside the cursor rather than putting the window under the next click.
      let dx = mouseX - point.x
      if abs(dx) <= h * 0.58 {
        perform(.happy)
      } else {
        walk(to: mouseX - (dx > 0 ? 1 : -1) * h * 0.52)
        afterWalk = .happy
      }
    case .retreat:
      let away = safeX(point.x + (mouseX >= point.x ? -1 : 1) * h * 0.84)
      if abs(away - point.x) < h * 0.1 {
        perform(.peekaboo)
      } else {
        walk(to: away)
        afterWalk = .peekaboo
      }
    case .play(let gag):
      perform(gag)
      if playful && nearMouse && gag == .steal {
        // Dash away from the pointer when there is room for the full stride.
        let away: CGFloat = mouseX >= point.x ? -1 : 1
        let target = point.x + away * h * 1.52
        if safeX(target) == target { sign = away }
      }
      suggested = gag
      memory.mischief = playful ? 0.25 : 0.15
    }
  }
  // Keep physics responsive while avoiding 60 wakeups/s for a static expression.
  var cadence: Double {
    if let plan { return plan.phase == .sneaking ? 30 : 12 }
    if let scene {
      if scene.caught != nil { return scene.trick == .freeze ? 60 : 30 }
      return scene.trick.cadence(at: t)
    }
    if let m = kind.manifest {
      let clip = m.clips[packState] ?? m.clips["idle"]!
      let rate = clip.frames.count == 1 ? 2.0 : min(60, 1000.0 / Double(clip.ms.min()!))
      switch mode {
      case .idle: return max(10, rate)
      case .sleep: return rate
      case .sit: return max(15, rate)
      case .routine: return min(60, max(30, 2 * rate))
      case .walk, .climb: return max(30, rate)
      default: return 60
      }
    }
    switch mode {
    case .routine, .stunt, .sneak: return 30
    case .idle: return blinkEnd > clock || nextBlink - clock < 0.14 ? 30 : 10
    case .sleep: return min(t, timer - t) < 0.92 ? 20 : 2
    case .sit: return 15
    case .walk, .climb: return 30
    case .act(let gag):
      switch gag {
      case .tumble: return tumbleTime < 1.05 || (4.4...5.3).contains(tumbleTime) ? 60 : 30
      case .steal: return (0.96...2.33).contains(t) ? 60 : 24
      case .slide: return (0.33...1.90).contains(t) ? 60 : 24
      case .pig, .fishPeek: return (2.22...3.08).contains(t) || t > 4.92 ? 60 : 24
      default: return 30
      }
    case .hop, .land, .fall, .carried: return 60
    }
  }
  func tick(_ dt: Double, waitingForClick: Bool = false) {
    clock += dt
    t += dt
    memory.grudge = max(0, memory.grudge - dt / 180)
    memory.energy = min(1, max(0, memory.energy + (mode == .sleep ? dt / 26 : -dt / 360)))
    let recharge: Double = !playful || level == .gentle ? 55 : (level == .wild ? 27 : 36)
    memory.mischief = min(1, memory.mischief + dt / recharge)
    if clock >= nextBlink {
      blinkEnd = clock + 0.19
      nextBlink = clock + Double.random(in: 2.3...5.6)
    }
    if !waitingForClick && (mode == .idle || mode == .sleep) && activity.returning {
      guard activity.welcome(at: clock, busy: busy) else { return }
      guard memory.rhythm.preference(at: moment) != .quiet else { return }
      if let m = kind.manifest {
        let key = m.behavior?["welcome"] ?? "greet"
        guard let clip = m.clips[key] ?? m.clips["tap"], clip.seconds <= 8 else { return }
        playRoutine(key)
      } else {
        greet()
      }
      welcoming = true
      mind.started(.approach, at: moment)
      mind.started(.showPack, at: moment)
      return
    }
    switch mode {
    case .sneak: advanceSneak(dt, interrupted: waitingForClick)
    case .idle:
      if waitingForClick {
        nearSince = nil
        return
      }
      if let nearSince, clock - nearSince >= 0.48 {
        self.nearSince = nil
        if !busy && moment - mind.lastSocial > 18 { decide(reacting: true) }
      } else if nearSince == nil && t >= timer {
        if activity.resting { enter(.sleep) } else { decide() }
      }
    case .walk:
      let dx = destination - point.x
      // Accelerate over the first steps and slow down in the last half step.
      let cruise = h * (route == nil ? 0.84 : 1.22)
      let speed = min(cruise, sqrt(12 * h * abs(dx)))
      walkSpeed = min(walkSpeed + 6 * h * dt, speed)
      let step = walkSpeed * dt
      sign = dx >= 0 ? 1 : -1
      distance += min(abs(dx), step)
      if abs(dx) <= step {
        point.x = destination
        if route != nil {
          enter(.climb)
        } else if let afterWalk {
          perform(afterWalk)
        } else {
          enter(.idle)
        }
      } else {
        point.x += sign * step
      }
    case .climb:
      guard let path = route else {
        drop()
        return
      }
      point.y += h * (climbHeight(t) - climbHeight(t - dt))
      // Grip is just over halfway up the climbing sprite. Begin the vault at palm contact.
      let contact = path.ledge.box.maxY - h * 0.56
      if point.y >= contact {
        liftStart = contact
        point.y = liftStart
        enter(.hop)
      }
    case .hop:
      guard let path = route else {
        drop()
        return
      }
      positionHop(path)
      if t >= 0.61 {
        point = path.seat(h)
        enter(.sit)
      }
    case .sit: if t >= timer { drop(horizontal: sign * h * 0.48) }
    case .carried: break
    case .fall:
      velocity -= h * 9.2 * dt
      point.y += velocity * dt
      point.x = safeX(point.x + drift * dt)
      if point.y <= bounds.minY {
        point.y = bounds.minY
        if kind.manifest != nil {
          if fallHeight >= h * 0.45 { memory.habits.record(.fell, at: moment) }
          enter(.land)
        } else { enter(fallHeight >= h * 0.45 ? .act(.tumble) : .land) }
      }
    case .stunt:
      if let scene, scene.finished(at: t) {
        point.x = safeX(look.x)
        enter(.idle)
      }
    case .land: if t >= (kind.manifest?.clips["land"]?.seconds ?? 0.76) { enter(.idle) }
    case .routine(let key):
      if t >= (kind.manifest?.clips[key]?.seconds ?? 0) { enter(.idle) }
    case .sleep: if t > timer { enter(.idle) }
    case .act(let gag):
      if gag == .steal {
        // Integrate the part of this tick that actually overlaps the running beat.
        let progress = dashProgress(t) - dashProgress(t - dt)
        point.x = safeX(point.x + sign * h * 1.52 * progress)
      } else if gag == .slide {
        // Push off once, then coast under friction. Integrate differences so
        // the same slide covers the same distance at any timer cadence.
        func glide(_ time: Double) -> Double {
          let f = min(1, max(0, (time - 0.42) / 1.40))
          return 1 - pow(1 - f, 2.3)
        }
        let next = point.x + sign * h * 2.08 * (glide(t) - glide(t - dt))
        let margin = min(h * 0.53, bounds.width / 2)
        point.x = min(bounds.maxX - margin, max(bounds.minX + margin, next))
      } else if gag == .tumble {
        let advance = scoot(tumbleTime) - scoot(tumbleTime - dt)
        point.x = safeX(point.x + (leftShoe ? -1 : 1) * h * advance)
      }
      if (gag == .tumble ? tumbleTime : t) >= gag.duration { enter(.idle) }
    }
  }

  private func ease(_ p: Double) -> Double {
    let f = min(1, max(0, p))
    return f * f * (3 - 2 * f)
  }
  // Integrate a smooth pull and a short planted-hand pause twice per climbing cycle.
  private func climbHeight(_ seconds: Double) -> Double {
    if kind == .baby {
      return 0.36 * seconds - 0.02 * sin(seconds * 4 * Double.pi)
    }
    let phase = seconds * 8 * Double.pi
    return 0.95 * seconds - 0.70 * sin(phase) / (7.4 * Double.pi)
  }
  private func positionHop(_ path: Climb) {
    let end = path.seat(h)
    let f = ease((t - 0.045) / 0.51)
    point.x = path.start(h) + (end.x - path.start(h)) * f
    let u = min(1, t / 0.61)
    point.y = liftStart + (end.y - liftStart) * ease(u) + 0.17 * h * 4 * u * (1 - u)
  }
  private func dashProgress(_ seconds: Double) -> Double {
    let f = max(0, min(1, (seconds - 1.18) / 1.14))
    // Almost constant pace between takeoff and braking.
    return f - sin(2 * Double.pi * f) / (2 * Double.pi) * 0.42
  }

  private func sequence(_ seconds: Double, _ keys: [(Double, Pose)]) -> Pose {
    keys.last(where: { $0.0 <= seconds })?.1 ?? keys[0].1
  }
  private func cycle(_ phase: Double, _ frames: [Pose]) -> Pose {
    frames[Int(phase * Double(frames.count)) % frames.count]
  }
  private var packState: String {
    switch mode {
    case .routine(let key): return key
    case .walk: return "walk"
    case .hop, .climb: return "climb"
    case .sit: return "sit"
    case .carried: return "carry"
    case .fall: return "fall"
    case .land: return "land"
    case .sleep: return "sleep"
    case .idle, .act, .stunt, .sneak: return "idle"
    }
  }

  private func packLook(_ m: PetManifest) -> Look {
    let clip = m.clips[packState] ?? m.clips["idle"]!
    var a = Look(pose: .calm, x: safeX(point.x), y: point.y - h * m.footOffset, size: h)
    a.tile = clip.frame(at: t, loop: mode != .land && !PetManifest.actions.contains(packState))
    switch mode {
    case .walk:
      a.y += h * 0.036 * abs(sin(distance / h * 8))
      a.flip = m.mirror && sign < 0
    case .climb, .sit, .hop: a.flip = m.mirror && route?.side == 1
    case .carried: a.y += h * 0.018 * sin(t * 11)
    default: break
    }
    return a
  }

  var look: Look {
    if let plan { return sneakLook(plan) }
    if let scene { return scene.look(at: t, kind: kind, height: h, bounds: bounds) }
    if let m = kind.manifest { return packLook(m) }
    var a = Look(pose: .calm, x: point.x, y: point.y, size: h)
    switch mode {
    case .routine, .stunt, .sneak: break
    case .idle:
      let blink = blinkEnd - clock
      if blink > 0 {
        a.pose = blink < 0.06 || blink > 0.14 ? .lid : .blink
      } else if nearMouse || memory.grudge > 0.5 {
        a.pose = .glance
        a.flip = mouseX < point.x
      }
    case .walk:
      let phase = distance / (0.64 * h)
      a.pose = cycle(
        phase, [.stride1, .stride2, .stride3, .stride4, .stride5, .stride6, .stride7, .stride8])
      a.flip = sign < 0
      // Two gentle centre-of-gravity peaks per stride, lowest at foot contact.
      a.y += h * 0.013 * (1 - cos((phase - 0.06) * 4 * Double.pi))
    case .climb:
      if kind == .baby, let path = route {
        // The sheet faces right and the supporting toe is 144 px right of centre.
        a.flip = path.side > 0
        let edge = a.flip ? path.ledge.box.maxX : path.ledge.box.minX
        a.x = edge + path.side * h * (144.0 / 512)
        a.pose = sequence(
          t.truncatingRemainder(dividingBy: 0.98),
          [(0, .climb1), (0.16, .climb2), (0.28, .climb3), (0.38, .climb4),
           (0.49, .climb5), (0.64, .climb6), (0.75, .climb7), (0.87, .climb8)])
      } else {
        a.pose = cycle(t * 2, [.reach, .bend, .pull, .stretch])
        a.flip = route?.side == 1
      }
    case .hop:
      a.flip = route?.side == 1
      a.pose = sequence(
        t, [(0, .stretch), (0.085, .mantle), (0.28, .turn), (0.405, .swing), (0.54, .kick)])
    case .sit:
      let swing = t.truncatingRemainder(dividingBy: 3.7)
      a.pose = sequence(
        swing,
        [
          (0, .sitting), (0.68, .kick), (0.86, .swing), (1.04, .kick), (1.21, .sitting),
          (1.46, .kick), (1.64, .sitting),
        ])
      if kind == .penguin {
        if (3.7..<6.8).contains(t) { a.pose = .loaf }
        if (9.05..<12.25).contains(t) { a.pose = .asleep }
      }
      a.flip = route?.side == 1
    case .fall:
      a.pose =
        fallHeight < h * 0.45
        ? .brace : sequence(t, [(0, .surprised), (0.09, .dangle), (0.21, .airborne)])
    case .land:
      a.pose = sequence(
        t,
        [
          (0, .brace), (0.055, .knees), (0.11, .crouch), (0.30, .knees), (0.42, .brace),
          (0.51, .calm), (0.60, .glance),
        ])
    case .carried:
      a.pose = cycle(t * 1.75, [.surprised, .dangle, .surprised, .surprised])
      a.y += h * 0.018 * sin(t * 11)
    case .sleep:
      let settling = min(t, timer - t)
      a.pose = sequence(settling, [(0, .lid), (0.16, .blink), (0.29, .knees), (0.4, .asleep)])
    case .act(let g):
      switch g {
      case .tumble:
        tumbleLook(&a)
      case .peekaboo:
        a.pose = sequence(
          t,
          [
            (0, .glance), (0.32, .smirk), (0.48, .cheeks), (0.72, .cover), (1.42, .spy),
            (1.78, .cover), (2.22, .spy), (2.41, .cover), (2.62, .tongue),
            (3.32, .cheeks), (3.49, .grin), (3.88, .smirk),
          ])
        a.y += h * 0.105 * arc((t - 2.59) / 0.42)
      case .sneeze:
        a.pose = sequence(
          t,
          [
            (0, .calm), (0.31, .twitch), (0.59, .inhale), (0.93, .twitch),
            (1.13, .calm), (1.48, .twitch), (1.66, .inhale), (2.03, .achoo),
            (2.33, .sniff), (2.73, .twitch), (2.89, .achoo), (3.05, .sniff),
            (3.39, .glance), (3.64, .lid),
          ])
        a.y += h * (0.062 * arc((t - 1.85) / 0.35) + 0.035 * arc((t - 2.78) / 0.23))
      case .steal:
        if realPointerAct {
          // The usual thief artwork already contains a printed arrow. Keep only
          // the real system pointer visible for this version of the trick.
          if t < 1.18 {
            a.pose = sequence(
              t,
              [
                (0, .glance), (0.48, .calm), (0.61, .smirk),
                (0.83, .grin), (1.02, .brace), (1.10, .knees),
              ])
          } else if t < 2.32 {
            let phase = dashProgress(t) * 5
            a.pose = cycle(
              phase,
              [.stride1, .stride2, .stride3, .stride4, .stride5, .stride6, .stride7, .stride8])
            a.flip = sign < 0
            a.y += h * 0.022 * (1 - cos(phase * 4 * Double.pi))
          } else {
            a.pose = sequence(
              t,
              [
                (0, .knees), (2.49, .cheeks), (2.67, .cover), (3.13, .spy),
                (3.49, .cover), (3.88, .tongue), (4.49, .grin), (5.03, .smirk),
              ])
            a.y += h * 0.068 * arc((t - 3.83) / 0.35)
          }
        } else if t < 1.18 {
          a.pose = sequence(
            t,
            [
              (0, .glance), (0.48, .calm), (0.61, .smirk), (0.83, .grin),
              (1.09, .thief),
            ])
          a.flip = sign > 0 && a.pose == .thief
        } else if t < 2.32 {
          let phase = dashProgress(t) * 3
          a.pose = cycle(phase, [.dash1, .dash2, .dash3, .dash2])
          a.flip = sign > 0
          a.y += h * 0.034 * (1 - cos((phase + 0.125) * 4 * Double.pi))
        } else {
          a.pose = sequence(t, [(0, .stash), (2.51, .hiding), (5.04, .knees), (5.17, .glance)])
          a.flip = sign > 0 && (a.pose == .stash || a.pose == .hiding)
        }
      case .busted:
        // Freeze, feign innocence, peek through the fingers, then spoil the act.
        a.pose = sequence(
          t,
          [
            (0, .caught), (0.31, .lid), (0.39, .calm), (0.74, .glance),
            (0.98, .cheeks), (1.11, .cover), (1.43, .spy), (1.68, .cover),
            (1.84, .cheeks), (1.95, .tongue), (2.49, .grin), (2.81, .smirk),
          ])
        a.flip = sign < 0
        a.y += h * (0.088 * arc((t - 1.90) / 0.34) + 0.035 * arc((t - 2.24) / 0.23))
      case .phone:
        a.pose = sequence(
          t,
          [
            (0, .glance), (0.38, .slipper), (0.54, .inspect), (0.97, .speak), (1.10, .phone),
            (1.55, .speak), (1.69, .answer), (1.84, .speak), (1.94, .phone), (2.84, .speak),
            (2.94, .answer), (3.21, .speak),
            (3.37, .phone), (3.96, .speak), (4.08, .inspect), (4.33, .slipper), (4.51, .pout),
          ])
      case .chill:
        a.pose = sequence(
          t,
          [
            (0, .sly), (0.40, .lid), (0.57, .knees), (0.77, .asleep),
            (4.11, .crouch), (4.36, .loaf), (7.43, .crouch), (7.64, .knees), (7.82, .sly),
          ])
        if a.pose == .asleep { a.x += h * 0.018 * sin((t - 0.77) * 7.5) }
      case .slide:
        a.pose = sequence(
          t,
          [
            (0, .glance), (0.20, .knees), (0.33, .skid), (0.48, .glide),
            (1.61, .brake), (1.94, .skid), (2.15, .knees), (2.31, .glance), (2.58, .grin),
          ])
        a.flip = sign < 0
        a.y += h * (0.065 * arc((t - 0.29) / 0.23) + 0.036 * arc((t - 1.64) / 0.23))
      case .flap:
        if t < 0.25 || t > 2.02 {
          a.pose = .smirk
        } else {
          let u = (t - 0.25) / 0.59
          a.pose = cycle(u, [.wings, .wave, .wave, .wings, .grin])
          a.flip = Int(u) % 2 == 1
          a.y += h * 0.096 * arc(u - floor(u))
        }
      case .snack:
        a.pose = sequence(
          t,
          [
            (0, .glance), (0.3, .fish), (0.78, .nibble), (1.03, .fish),
            (1.26, .nibble), (1.49, .chew), (1.68, .crumbs), (1.94, .chew), (2.14, .crumbs),
            (2.37, .chew), (2.55, .caught), (3.05, .smirk), (3.3, .grin),
          ])
        a.y += h * (0.04 * arc((t - 0.7) / 0.31) + 0.058 * arc((t - 1.18) / 0.33))
      case .pig, .fishPeek:
        if t < 2.55 {
          a.pose = sequence(
            t,
            [
              (0, .glance), (0.34, .lid), (0.42, .pigLook), (0.91, .pigChin), (1.07, .pigCheek),
              (1.19, .pig), (1.59, .pigCheek), (1.77, .pig), (2.06, .pigCheek), (2.17, .pigChin),
              (2.30, .pigLook),
            ])
          if t >= 0.42 {
            a.size = h * 1.16
            a.y -= a.size * ease((t - 2.28) / 0.27)
          }
        } else if t < 5.44 {
          a.pose = .peek
          a.size = min(h * 1.92, bounds.height * 0.52, bounds.width * 0.66)
          a.x = max(bounds.minX + a.size / 2, min(bounds.maxX - a.size / 2, point.x))
          let open = ease((t - 2.55) / 0.49)
          let close = ease((t - 4.98) / 0.46)
          a.y -= a.size * (1 - open + close)
        } else {
          a.pose = .smirk
          a.y -= h * (1 - ease((t - 5.44) / 0.21))
        }
      case .prank:
        a.pose = sequence(
          t,
          [
            (0, .calm), (0.11, .brace), (0.21, .surprised), (0.4, .brace), (0.49, .knees),
            (0.57, .crouch), (1.94, .knees), (2.12, .pout), (2.28, .glare), (2.96, .pout),
          ])
        if t >= 0.11 && t < 0.49 {
          let u = (t - 0.11) / 0.38
          a.y += h * 0.097 * 4 * u * (1 - u)
        }
      case .sulk:
        a.pose = sequence(min(t, g.duration - t), [(0, .calm), (0.05, .pout), (0.22, .glare)])
        if t > 0.22 && t < 1.22 { a.y += h * 0.038 * abs(sin((t - 0.22) * 3 * Double.pi)) }
      case .happy:
        a.pose = sequence(min(t, g.duration - t), [(0, .smirk), (0.19, .grin)])
        a.y += h * 0.065 * max(0, sin(t * 9)) * max(0, 1 - t)
      case .nose:
        a.pose = sequence(
          t,
          [
            (0, .calm), (0.18, .hand), (0.33, .lip), (0.5, .nose),
            (1.6, .caught), (2.12, .nose), (2.57, .caught), (3.11, .lip), (3.27, .hand),
            (3.42, .calm),
          ])
      }
    }
    // Keep the hips planted on the sill and soles level during changes in silhouette.
    switch a.pose {
    case .mantle:
      a.size *= 0.89
      a.y += h * 0.11
    case .turn:
      a.size *= 0.85
      a.y += h * 0.15
    case .swing:
      a.size *= 0.90
      a.y += h * 0.106
    case .kick:
      a.size *= 1.01
      a.y -= h * 0.018
    case .airborne: a.size *= 0.91
    case .impact: a.size *= 0.81
    case .plop, .sock, .unsure, .misty, .sob, .wail, .rub, .peekEye: a.size *= 0.862
    case .rubHigh, .wipe, .relief, .reachFoot, .shoeOn: a.size *= 0.87
    case .pushUp: a.size *= 0.91
    case .bow: a.size *= 0.975
    case .knees: a.size *= 0.934
    case .crouch, .asleep, .hiding: a.size *= 0.89
    case .speak: a.x += h * 0.018
    case .answer: a.x += h * 0.015
    case .stash: a.size *= 0.92
    default: break
    }
    if kind == .penguin {
      Penguin.align(&a, height: h, onLedge: mode == .sit, bounds: bounds)
    }
    return a
  }

  private func arc(_ time: Double) -> Double {
    let u = min(1, max(0, time))
    return 4 * u * (1 - u)
  }

  // A tap cuts the crying short. The airborne slipper keeps its original clock.
  private var tumbleTime: Double {
    guard let start = comfortAt, t >= start else { return t }
    return 4.12 + (t - start)
  }

  // Two little seated hops take her within reach of the stationary slipper.
  private func scoot(_ beat: Double) -> Double {
    0.145 * (ease((beat - 4.45) / 0.20) + ease((beat - 4.70) / 0.20))
  }

  private func tumbleLook(_ a: inout Look) {
    let beat = tumbleTime
    a.flip = leftShoe
    a.pose = sequence(
      beat,
      [
        (0, .impact), (0.09, .plop), (0.44, .sock), (0.90, .unsure), (1.25, .misty),
        (1.62, .sob), (1.82, .wail), (2.14, .sob), (2.29, .wail), (2.58, .sob),
        (2.73, .rub), (2.88, .rubHigh), (3.07, .rub), (3.26, .rubHigh), (3.44, .rub),
        (3.62, .peekEye), (4.12, .wipe), (4.43, .relief), (4.86, .reachFoot),
        (5.23, .shoeOn), (5.51, .pushUp), (5.67, .bow), (5.86, .grin), (6.06, .smirk),
      ])
    a.y += h * (0.048 * arc((beat - 0.06) / 0.26) + 0.025 * arc((beat - 5.70) / 0.29))
    a.y += h * 0.033 * (arc((beat - 4.45) / 0.2) + arc((beat - 4.70) / 0.2))
    if beat > 1.55 && beat < 2.73 {
      a.x += h * 0.009 * sin(beat * 35)
    }
    if nearMouse && beat >= 3.08 && beat < 3.62 { a.pose = .peekEye }
    guard t >= 0.09 && beat < 5.23 else { return }
    let side: CGFloat = leftShoe ? -1 : 1
    let elapsed = t - 0.09
    let spin = min(1, elapsed / 0.56)
    let bounce = arc((elapsed - 0.56) / 0.24)
    let reach = ease((beat - 4.9) / 0.33)
    let slide = min(1, elapsed / 0.92)
    let outward = 0.23 + 0.37 * slide * (2 - slide) - scoot(beat)
    let x = outward + (0.17 - outward) * reach
    let height =
      0.43 * arc(spin) + 0.09 * bounce + 0.022 * arc((elapsed - 0.80) / 0.12)
      + 0.047 * arc(reach)
    a.shoe = Shoe(
      center: CGPoint(x: point.x + side * x * h, y: point.y + h * (0.066 + height)),
      height: h * 0.131,
      angle: side * (-2 * .pi * spin + 0.39 * bounce - 0.32 * arc(reach)))
  }
}

// The plan controls anticipation only. Its payoff uses the ordinary action
// clock, sounds, hit testing and collision rules, never a PointerRide.
extension Pet {
  func startSneak(manual: Bool = true) {
    if manual { requestPrank(goal: kind.sneakGoal) }
    if scene != nil { point.x = look.x }
    reset(bounds)
    enter(.sneak)
    plan = SneakPlan(manual: manual, habits: memory.habits, level: level)
    mind.started(.sneak, at: moment)
    distance = 0
    sign = mouseX < point.x ? -1 : 1
    memory.mischief = 0.15
  }

  private func advanceSneak(_ dt: Double, interrupted: Bool) {
    guard var p = plan, !interrupted, p.manual || (playful && level != .gentle) else {
      enter(.idle)
      return
    }
    let oldPhase = p.phase
    let result = p.step(dt, watched: watched, approached: approached, busy: busy)
    approached = false
    plan = p
    switch result {
    case .abandon: enter(.idle)
    case .caught:
      memory.habits.noticed()
      finishSneak(caught: true)
    case .spotted:
      memory.habits.noticed()
    case .finish:
      if p.discoveries == 0 { memory.habits.slippedAway() }
      finishSneak(caught: false)
    case .ongoing:
      guard p.phase == .sneaking else { return }
      if oldPhase != .sneaking {
        // Choose a short route once, never chase across windows or screens.
        let dx = mouseX - point.x
        sign = dx < 0 ? -1 : 1
        let room = max(0, abs(dx) - h * 0.64)
        destination = safeX(point.x + sign * min(room, h * 0.84))
        distance = 0
      }
      let step = min(abs(destination - point.x), dt * h * 0.85)
      point.x = safeX(point.x + sign * step)
      distance += step
    }
  }

  private func finishSneak(caught: Bool) {
    if let manifest = kind.manifest {
      let key = caught ? "caught" : "sneak"
      playRoutine(manifest.behavior?[key] ?? (caught ? "tease" : "tap"))
    } else if caught {
      perform(.busted)
    } else if let goal = kind.sneakGoal {
      mind.started(.play(goal), at: moment)
      perform(goal)
      if goal == .steal {
        let away: CGFloat = mouseX >= point.x ? -1 : 1
        let end = point.x + away * h * 1.52
        if safeX(end) == end { sign = away }
      }
      suggested = goal
    }
  }

  private func sneakLook(_ plan: SneakPlan) -> Look {
    let pose = plan.pose(kind: kind, distance: distance, height: h)
    let elapsed = plan.elapsed
    var look = Look(pose: pose, x: point.x, y: point.y, size: h)
    let facingLeft = plan.phase == .innocent ? mouseX >= point.x : sign < 0
    look.flip = facingLeft
    if plan.phase == .sneaking && elapsed < 1.09 {
      look.y += h * 0.022 * abs(sin(distance * 2 * .pi / (h * 0.64)))
    } else if plan.phase == .innocent {
      look.y += h * 0.06 * arc(elapsed / 0.26)
    }
    if let m = kind.manifest {
      let key: String
      switch plan.phase {
      case .watching: key = "idle"
      case .sneaking: key = "walk"
      case .innocent: key = plan.feignSleep ? "sleep" : "sit"
      case .checking: key = "tease"
      }
      let clip = m.clips[key] ?? m.clips["idle"]!
      look.tile = clip.frame(at: elapsed, loop: true)
      look.y -= h * m.footOffset
      look.flip = m.mirror && facingLeft
    }
    return look
  }
}
