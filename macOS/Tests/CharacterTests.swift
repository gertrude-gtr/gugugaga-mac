import Foundation

enum CharacterTests {
  static func check() throws {
    let id = "gugu.characters.tests." + UUID().uuidString
    let prefs = UserDefaults(suiteName: id)!
    defer { prefs.removePersistentDomain(forName: id) }
    let store = PetStore(prefs: prefs)
    let area = CGRect(x: -400, y: 52, width: 1100, height: 720)
    let dir = URL(fileURLWithPath: "Penguin", isDirectory: true)
    let now = Date()
    prefs.set("unknown", forKey: "activePet")
    var old = Personality()
    old.bond = 0.72
    old.habits.record(.welcomed, at: now.timeIntervalSinceReferenceDate, gag: .phone)
    prefs.set(try JSONEncoder().encode(old), forKey: "memory")
    prefs.set(true, forKey: "personalVoice")
    prefs.set(true, forKey: "lessMischief")
    let first = store.load(store.selected, bounds: area, size: 144, now: now)
    assert(first.kind == .baby && !first.playful && first.memory.bond == 0.72)
    let voice = URL(fileURLWithPath: "/tmp/example/voice.wav")
    assert(PetKind.baby.recording(beside: voice) == voice)
    assert(PetKind.penguin.recording(beside: voice) != voice)
    assert(!prefs.bool(forKey: PetKind.penguin.key("personalVoice")))
    for _ in 0..<5 { first.request(.phone) }
    store.save(first, now: now)
    let second = store.load(.penguin, bounds: area, size: 144, now: now)
    assert(second.memory.habits.favorite == nil && second.playful && second.memory.bond == 0)
    second.request(.phone)
    assert(second.mode == .idle && second.memory.habits.recent.isEmpty)
    for _ in 0..<5 { second.request(.snack) }
    second.memory.bond = 0.39
    store.save(second, now: now)
    assert(store.selected == .penguin)
    for i in 0..<20 {
      let k: PetKind = i % 2 == 0 ? .baby : .penguin
      let current = store.load(k, bounds: area, size: 144, now: now)
      assert(current.memory.habits.favorite == (k == .baby ? .phone : .snack))
      assert(current.memory.bond == (k == .baby ? 0.72 : 0.39))
      assert(current.playful == (k == .penguin))
      store.save(current, now: now)
    }
    second.forgetInteractions()
    store.save(second, now: now)
    assert(store.load(.baby, bounds: area, size: 144, now: now).memory.bond == 0.72)
    assert(store.load(.penguin, bounds: area, size: 144, now: now).memory.habits.favorite == nil)
    print("PASS · legacy settings, independent recording paths, 20 switches, restart and reset")
    assert(Set(PetKind.allCases.flatMap { $0.acts }) == Set(Gag.allCases))
    assert(Set(PetKind.allCases.flatMap { $0.poses }) == Set(Pose.allCases))
    let babyVoice = URL(fileURLWithPath: "Voice")
    for line in VoiceLine.allCases {
      let name = line.rawValue + ".wav"
      let p = URL(fileURLWithPath: PetKind.penguin.voiceFolder).appendingPathComponent(name)
      let clip = try VoiceClip(p)
      let original = try Data(contentsOf: babyVoice.appendingPathComponent(name))
      let other = try Data(contentsOf: p)
      assert(clip.duration > 0 && clip.duration < VoiceClip.maxLength && other != original)
    }
    let art = Atlas(dir, pixelHeight: 144, kind: .penguin)
    let poses = Set(PetKind.penguin.poses)
    for px in [108, 144, 192, 216, 288, 384] {
      art.resize(to: px)
      for pose in poses {
        let sprite = art[pose]
        assert(sprite.alpha.contains { $0 != 0 } && art.cachedBytes <= Atlas.capacity)
        assert(!sprite.contains(x: 0, y: 0, mirrored: false))
      }
      assert(art[.looseShoe].contains(x: 0.5, y: 0.5, mirrored: false))
      assert(art[.calm].contains(x: 0.5, y: 0.58, mirrored: true))
      print("PASS · penguin", px, "px", poses.count, "poses", art.cachedBytes, "bytes")
      art.clear()
      assert(art.cachedBytes == 0)
    }
    let perch = Pet(bounds: area, size: 144, kind: .penguin)
    let ledge = Ledge(id: 17, box: CGRect(x: -100, y: 150, width: 460, height: 220))
    let plan = Climb(ledge: ledge, side: -1)
    assert(plan.fits(area, perch.h))
    perch.perch(plan, at: 100)
    for _ in 0..<260 { perch.tick(1 / 60) }
    assert(perch.look.pose == .loaf && abs(perch.look.y - ledge.box.maxY) < 4)
    let moved = Ledge(id: 17, box: ledge.box.offsetBy(dx: -28, dy: -26))
    perch.updateWindows([moved])
    assert(perch.look.pose == .loaf && abs(perch.look.y - moved.box.maxY) < 4)
    perch.updateWindows([])
    assert(perch.mode == .fall)
    let m = Mind()
    let options = m.options(
      Personality(), at: 100, near: false, canClimb: true, awayFromHome: false, busy: false,
      playful: true, kind: .penguin)
    let available = options.compactMap { pair -> Gag? in
      if case .play(let g) = pair.0 { return g }
      return nil
    }
    assert(Set(available) == Set(PetKind.penguin.tricks))
    for hz: Double in [30, 60] {
      let p = Pet(bounds: area, size: 144, kind: .penguin)
      p.touch(head: false)
      assert(p.mode == .act(.flap))
      p.touch(head: false)
      assert(p.mode == .act(.slide))
      for gag in p.kind.acts {
        p.point.x = area.minX + 200
        let start = p.point.x
        p.request(gag)
        var lines = 0
        var observed = Set<Pose>()
        for _ in 0..<600 where p.mode != .idle {
          let look = p.look
          assert(poses.contains(look.pose))
          observed.insert(look.pose)
          let old = p.mode
          let t = p.t
          p.tick(1 / hz)
          if old == p.mode && p.voiceLine(since: t) != nil { lines += 1 }
        }
        assert(p.mode == .idle && lines == 1)
        switch gag {
        case .slide:
          assert(observed.contains(.glide) && abs(p.point.x - start - p.h * 2.08) < 0.001)
        case .snack: assert(observed.contains(.nibble))
        case .flap: assert(observed.contains(.wave))
        case .fishPeek: assert(observed.contains(.peek))
        default: break
        }
      }
      p.perform(.snack)
      for _ in 0..<Int(hz) { p.tick(1 / hz) }
      p.touch(head: true)
      assert(p.mode == .act(.busted))
      print(
        "PASS · penguin \(p.kind.acts.count) performances, taps, snack interruption, voice at", hz,
        "Hz")
    }
  }
}
