import CoreGraphics
import Foundation

enum Lightweight {
  static func check() throws {
    let old = Data(#"{"bond":0.7,"energy":0.8,"grudge":0.3,"mischief":0.4,"saved":1234}"#.utf8)
    let decoder = JSONDecoder()
    var m = try decoder.decode(Personality.self, from: old)
    assert(m.bond == 0.7 && m.energy == 0.8 && m.grudge == 0.3 && m.mischief == 0.4)
    assert(m.habits.recent.isEmpty)
    var mind = Mind()
    func options(_ time: Double, active: Bool = false, climbing: Bool = true) -> [(
      Intention, Double
    )] {
      mind.options(
        m, at: time, near: true, canClimb: climbing, awayFromHome: false, busy: active,
        playful: true)
    }
    func has(_ intent: Intention, at now: Double) -> Bool {
      options(now).contains { $0.0 == intent }
    }
    func always(_ intent: Intention, at now: Double) {
      for roll in [0.0, 0.12, 0.50, 0.95, 0.99999] {
        assert(Mind.pick(options(now), roll: roll) == intent)
      }
    }
    assert(!options(10, climbing: false).contains { $0.0 == .climb })
    assert(options(10, active: true).map { $0.0 } == [.wait])
    m.habits.record(.fell, at: 10)
    assert(!has(.climb, at: 70) && has(.climb, at: 151))
    assert(!has(.play(.phone), at: 18))
    m.habits.record(.comforted, at: 12)
    always(.approach, at: 15)
    m.habits.record(.teased, at: 17)
    m.grudge = 0.88
    always(.retreat, at: 19)
    m.energy = 0.05
    always(.nap, at: 22)
    m.energy = 0.8
    m.grudge = 0
    mind.started(.play(.pig), at: 71)
    assert(!has(.play(.nose), at: 93) && has(.play(.nose), at: 100))
    assert(!has(.play(.pig), at: 185) && has(.play(.pig), at: 192))
    assert(!has(.play(.tumble), at: 192))
    assert(Mind.pick([(.wait, 0.8), (.stroll, 0.85), (.nap, 0.1)], roll: 0.1) == .wait)
    assert(Mind.pick([(.wait, 0.8), (.stroll, 0.85), (.nap, 0.1)], roll: 0.9) == .stroll)
    let base = options(200).first { $0.0 == .play(.phone) }!.1
    for i in 0..<100 { m.habits.record(.welcomed, at: Double(i) + 201, gag: .phone) }
    assert(m.habits.recent.count == 32 && m.habits.recent.first?.at == 269)
    assert(m.habits.bias(for: .phone) == 1 && m.habits.favorite == .phone)
    assert(options(301).first { $0.0 == .play(.phone) }!.1 > base)
    for _ in 0..<10 { m.habits.record(.interrupted, at: 302, gag: .phone) }
    assert(m.habits.bias(for: .phone) == (-1) && m.habits.favorite == nil)
    for _ in 0..<3 { m.habits.settle(in: .left, at: 303) }
    let enc = try JSONEncoder().encode(m)
    let restored = try decoder.decode(Personality.self, from: enc)
    assert(restored.habits.home == .left && restored.habits.character == m.habits.character)
    assert(restored.habits.recent.count == 32 && restored.habits.bias(for: .phone) == (-1))
    assert(enc.count < 100_000)
    m.rest(since: Date(timeIntervalSinceReferenceDate: 100000))
    assert(m.habits.recent.isEmpty && m.habits.home == .left)
    print("PASS · 0.3 migration, scoring, cooldowns, feedback, 32 events, \(enc.count) bytes")
    try behavior()
    mischief()
    pointerRides()
    try feedback()
    sprites()
  }

  static func behavior() throws {
    let frame = CGRect(x: 0, y: 0, width: 1200, height: 760)
    let p = Pet(bounds: frame, size: 108)
    let dt = 1.0 / 60
    func advance(_ frames: Int) { for _ in 0..<frames { p.tick(dt) } }
    func approach() {
      p.observePointer(CGPoint(x: p.point.x - 100, y: 60), elapsed: dt)
      advance(32)
    }
    p.perform(.tumble)
    for _ in 0..<240 where p.mode == .fall || p.t < 1.55 { p.tick(dt) }
    assert(p.needsComfort)
    p.touch(head: true)
    advance(135)
    assert(p.mode == .idle)
    let x = p.point.x
    approach()
    assert(p.mode == .walk)
    advance(46)
    assert(p.mode == .act(.happy) && p.point.x < x)
    p.forgetInteractions()
    for _ in 0..<3 {
      p.touch(head: false)
      advance(10)
    }
    assert(p.mode == .act(.sulk))
    advance(204)
    p.observePointer(.zero, elapsed: dt)
    approach()
    assert(p.mode == .walk)
    advance(80)
    assert(p.mode == .act(.peekaboo))
    for _ in 0..<3 {
      p.carry(to: CGPoint(x: 66, y: 1), on: frame)
      p.drop()
      advance(60)
      p.request(.pig)
    }
    assert(p.memory.habits.favorite == .pig && p.memory.habits.home == .left)
    let snapshot = try JSONEncoder().encode(p.memory)
    let decoded = try JSONDecoder().decode(Personality.self, from: snapshot)
    assert(decoded.habits.recent.count == p.memory.habits.recent.count)
    let later = p.memory.saved.addingTimeInterval(100000)
    p.syncTime(to: later)
    assert(p.memory.habits.recent.isEmpty && p.memory.habits.home == .left)
    p.request(.pig)
    assert(p.memory.habits.recent.last?.at == later.timeIntervalSinceReferenceDate)
    p.forgetInteractions()
    assert(
      p.memory.habits.recent.isEmpty && p.memory.habits.favorite == nil
        && p.memory.habits.home == nil)
    p.reset(frame)
    for i in 0..<120 {
      p.observePointer(CGPoint(x: 500 + i % 2 * 50, y: 630), elapsed: 0.1)
      p.tick(0.1)
      assert(p.mode == .idle)
    }
    assert(p.busy)
    p.memory.energy = 0.01
    for _ in 0..<100 where p.mode == .idle { p.tick(0.1) }
    assert(p.mode == .sleep)
    advance(70)
    assert(p.cadence == 2)
    for _ in 0..<250 where p.mode == .sleep { p.tick(1 / p.cadence) }
    assert(p.mode == .idle)
    for gag in PetKind.baby.acts {
      p.perform(gag)
      var signals = 0
      for _ in 0..<600 where p.mode != .idle {
        let old = p.mode
        let before = p.t
        p.tick(1 / p.cadence)
        if old == p.mode && p.voiceLine(since: before) != nil { signals += 1 }
      }
      assert(p.mode == .idle && signals == 1)
    }
    print("PASS · affection, teasing, home, quiet while busy, sleeping, adaptive timing")
  }

  static func mischief() {
    let frame = CGRect(x: 0, y: 34, width: 1200, height: 760)
    var memory = Personality()
    memory.mischief = 0.8
    var mind = Mind()
    func hover(_ now: Double, active: Bool = false, playful: Bool = true) -> Intention {
      let options = mind.options(
        memory, at: now, near: true, canClimb: true, awayFromHome: true,
        busy: active, playful: playful, reacting: true)
      return Mind.pick(options, roll: 0.9)
    }
    assert(hover(0) == .play(.steal))
    assert(hover(0, active: true) == .wait && hover(0, playful: false) != .play(.steal))
    mind.started(.play(.prank), at: 0)
    assert(hover(23) != .play(.steal) && hover(24) == .play(.steal))
    mind.started(.play(.steal), at: 24)
    assert(hover(88) != .play(.steal) && hover(89) == .play(.steal))
    memory.habits.record(.comforted, at: 90)
    assert(hover(91) == .approach)
    memory.habits.record(.teased, at: 92)
    memory.grudge = 0.9
    assert(hover(93) == .retreat)
    memory.habits.record(.interrupted, at: 100, gag: .steal)
    assert(hover(151) != .play(.steal))
    for h in [108.0, 144, 192] {
      for side in [-1.0, 1.0] {
        let p = Pet(bounds: frame, size: h)
        p.memory.mischief = 0.75
        p.point.x = frame.midX
        let mouse = CGPoint(x: frame.midX + side * h, y: frame.minY + h * 0.6)
        for _ in 0..<32 {
          p.observePointer(mouse, elapsed: 1 / 60)
          p.tick(1 / 60)
        }
        assert(p.mode == .act(.steal))
        for _ in 0..<160 { p.tick(1 / 60) }
        assert((p.point.x - frame.midX) * side < -1.51 * h)
        p.touch(head: true)
        assert(p.mode == .act(.busted) && p.look.pose == .caught)
        assert(p.memory.habits.bias(for: .steal) > 0 && p.memory.bond > 0)
      }
    }
    for gag in [Gag.steal, .nose, .prank] {
      for enabled in [true, false] {
        let p = Pet(bounds: frame, size: 144)
        p.playful = enabled
        p.perform(gag)
        for _ in 0..<81 { p.tick(1 / 60) }
        p.touch(head: true)
        assert(p.mode == .act(enabled ? .busted : .happy))
      }
    }
    print("PASS · hover, two dash directions, catching three tricks, calm setting, cooldowns")
  }

  static func pointerRides() {
    let screen = CGRect(x: -1600, y: -130, width: 1600, height: 900)
    assert(
      PointerRide.quartz(CGPoint(x: -440, y: -104), primaryTop: 900)
        == CGPoint(x: -440, y: 1004))
    for size in [108.0, 144, 192] {
      for direction in [-1.0, 1.0] {
        for offset in [0.12, 0.60, 0.92] {
          let p = Pet(bounds: screen, size: size)
          p.point.x = screen.midX - direction * size
          let origin = CGPoint(x: p.point.x + 0.25, y: p.point.y + offset * size)
          var point = origin
          var ride = PointerRide(point: point, area: screen, time: 0, input: 1)
          p.request(.steal)
          p.useRealPointer()
          var moves = 0
          var finished = false
          for _ in 0..<180 {
            p.tick(1 / p.cadence)
            let result = ride.step(
              time: p.clock, beat: p.t, pointer: point, hand: p.handPosition, input: 1, buttons: 0)
            assert(![Pose.thief, .dash1, .dash2, .dash3, .stash, .hiding].contains(p.look.pose))
            switch result {
            case .move(let next):
              assert(p.t >= 1.02 && p.t < 2.32 && screen.contains(next))
              point = next
              moves += 1
            case .wait: break
            case .finish: finished = true
            case .stop: assertionFailure("uninterrupted run cancelled")
            }
            if finished { break }
          }
          assert(finished && moves > 35 && (point.x - origin.x) * direction > 1.5 * size)
          assert(hypot(point.x - p.handPosition.x, point.y - p.handPosition.y) < 5)
          p.touch(head: true)
          assert(!p.realPointerAct && p.mode == .act(.busted))
        }
      }
    }
    let a = CGPoint(x: -400, y: 550)
    func stops(
      at time: Double = 0.04, x: CGFloat = -400, stamp: UInt32 = 1,
      button: Int = 0, target: CGPoint? = nil
    ) -> Bool {
      var ride = PointerRide(point: a, area: screen, time: 0, input: 1)
      return ride.step(
        time: time, beat: 1.6, pointer: CGPoint(x: x, y: 550),
        hand: target ?? a, input: stamp, buttons: button) == .stop
    }
    assert(stops(x: -399.5) && stops(stamp: 2) && stops(button: 1) && stops(button: 2))
    assert(stops(at: 0.25) && stops(target: .zero) && stops(target: CGPoint(x: -600, y: 550)))
    let interrupted = Pet(bounds: screen, size: 108)
    interrupted.request(.steal)
    interrupted.useRealPointer()
    interrupted.losePointer()
    assert(!interrupted.realPointerAct && interrupted.mode == .act(.steal))
    interrupted.useRealPointer()
    for _ in 0..<84 { interrupted.tick(1 / 60) }
    interrupted.losePointer()
    assert(!interrupted.realPointerAct && interrupted.mode == .act(.busted))
    print("PASS · 18 pointer paths, bounds, movement, mouse buttons, scroll and timeout")
  }

  static func feedback() throws {
    let frame = CGRect(x: 0, y: 0, width: 1200, height: 760)
    var memory = Personality()
    let now = memory.saved.timeIntervalSinceReferenceDate
    memory.mischief = 1
    for _ in 0..<10 { memory.habits.record(.requested, at: now, gag: .phone) }
    let score = memory.habits.bias(for: .phone)
    for welcome in [true, false] {
      let p = Pet(bounds: frame, size: 108, memory: memory)
      for _ in 0..<90 where p.mode == .idle { p.tick(0.1) }
      assert(p.mode == .act(.phone))
      for _ in 0..<15 { p.tick(1 / 30) }
      if welcome {
        p.touch(head: true)
        assert(p.memory.habits.bias(for: .phone) > score)
      } else {
        p.carry(to: CGPoint(x: 104, y: 350), on: frame)
        p.drop()
        assert(p.memory.habits.bias(for: .phone) < score)
        assert(!p.memory.habits.recent.contains { $0.kind == .settled })
      }
    }
    // Exercise every summary bucket as well as the event ring, including across relaunches.
    for i in 0..<20_000 {
      let gag = Habits.tricks[i % Habits.tricks.count]
      let place: Habits.Corner = [.left, .middle, .right][i % 3]
      let time = now + Double(i)
      memory.habits.settle(in: place, at: time)
      memory.habits.record(.interrupted, at: time, gag: gag)
      if i % 1000 == 999 {
        let data = try JSONEncoder().encode(memory)
        assert(data.count < 10_000)
        memory = try JSONDecoder().decode(Personality.self, from: data)
        assert(memory.habits.recent.count == 32)
      }
    }
    let bytes = try JSONEncoder().encode(memory).count
    print("PASS · real feedback, 40,000 interactions, 20 reloads, \(bytes) bytes")
  }

  static func sprites() {
    let dir = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
      .deletingLastPathComponent().appendingPathComponent("造型素材")
    let atlas = Atlas(dir, pixelHeight: 216)
    for px in [108, 216, 288, 384, 216] {
      atlas.resize(to: px)
      assert(atlas.cachedBytes == 0)
      for pose in PetKind.baby.poses {
        let item = atlas[pose]
        assert(item.alpha.count == (item.w * item.h + 7) / 8)
        assert(atlas.cachedBytes <= Atlas.capacity)
        assert(item.h <= Int(ceil(1.92 * Double(px))))
      }
      for pose in Sprite.ClimbFrame.poses {
        let sprite = atlas[pose]
        // The head must stay as wide as the walking head at eye level.
        func eyeLineWidth(_ item: Sprite) -> CGFloat {
          let pixels = (0..<item.w).filter { column in
            item.contains(x: (CGFloat(column) + 0.5) / CGFloat(item.w), y: 0.70, mirrored: false)
          }
          return CGFloat(pixels.count) / CGFloat(item.h)
        }
        assert(abs(eyeLineWidth(sprite) - eyeLineWidth(atlas[.stride2])) < 0.04)
        for mirror in [false, true] {
          let edge: CGFloat = mirror ? 0.05 : 0.95
          let shoe = (0..<sprite.h / 3).contains { row in
            (-2...2).contains { dx in
              sprite.contains(x: edge + CGFloat(dx) / CGFloat(sprite.w),
                y: CGFloat(row) / CGFloat(sprite.h), mirrored: mirror)
            }
          }
          assert(shoe, "Missing foot contact for \(pose) at \(px)px")
        }
      }
      let face = atlas[.calm]
      assert(face.h == px && face.contains(x: 0.50, y: 0.75, mirrored: false))
      assert(!face.contains(x: 0, y: 0, mirrored: false))
      assert(atlas[.looseShoe].contains(x: 0.5, y: 0.5, mirrored: true))
      for i in 0..<47 {
        let x = (Double(i) + 0.5) / 47
        assert(
          face.contains(x: x, y: 0.23, mirrored: true)
            == face.contains(x: 1 - x, y: 0.23, mirrored: false))
      }
      print("PASS · \(px) px, \(PetKind.baby.poses.count) poses, cache \(atlas.cachedBytes) bytes")
    }
    atlas.clear()
    assert(atlas.cachedBytes == 0)
  }
}
