import CoreGraphics
import Foundation

@main struct Behavior {
  static func main() throws {
    try Lightweight.check()
    try CompanionTests.check()
    try CharacterTests.check()
    try PackageTests.check()
    try PrankTests.check()
    let voices = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
      .appendingPathComponent("Voice")
    let temporary = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    let custom = temporary.appendingPathComponent("voice.wav")
    defer { try? FileManager.default.removeItem(at: temporary) }
    let take = try VoiceClip(voices.appendingPathComponent("upset.wav"))
    let part = try take.extract(from: 0.3, to: 1.2)
    try VoiceClip.save(part, to: custom)
    let imported = try VoiceClip(custom)
    assert(abs(imported.duration - 0.9) < 0.001)
    assert(Cues(directory: voices, customURL: custom).hasPersonalVoice)
    assert(!Cues(directory: voices).hasPersonalVoice)
    for (start, end) in [(-0.1, 0.6), (1, 0), (0.1, 2), (.nan, 0.3)] {
      do {
        _ = try take.extract(from: start, to: end)
        assertionFailure("Accepted invalid voice range")
      } catch VoiceClip.ClipError.range {}
    }
    print("PASS · local clip, duration, invalid ranges and built-in voice fallback")
    let frame = CGRect(x: 0, y: 34, width: 1200, height: 760)
    let window = Ledge(id: 32, box: CGRect(x: 260, y: 118, width: 580, height: 336))
    // Verify that each intermediate remains visible even at the lower idle tick rate.
    for hz in [30.0, 60.0] {
      let demo = Pet(bounds: frame, size: 144)
      let dt = 1 / hz
      func lines(_ gag: Gag, comfort: Double? = nil) -> [VoiceLine] {
        let child = Pet(bounds: frame, size: 144)
        child.perform(gag)
        var heard: [VoiceLine] = []
        for _ in 0..<600 where child.mode != .idle {
          if let comfort, child.needsComfort, child.t >= comfort { child.touch(head: true) }
          let mode = child.mode
          let previous = child.t
          child.tick(dt)
          if child.mode == mode, let line = child.voiceLine(since: previous) {
            heard.append(line)
            if gag == .phone { assert(child.t >= 0.94 && child.t < 1.1) }
            if gag == .pig { assert(child.look.pose == .peek) }
          }
        }
        return heard
      }
      for gag in PetKind.baby.acts { assert(lines(gag).count == 1) }
      assert(lines(.tumble) == [.upset])
      assert(lines(.tumble, comfort: 0.15) == [.relieved])
      assert(lines(.tumble, comfort: 1.6) == [.upset, .relieved])
      assert(lines(.phone) == [.question])
      assert(lines(.sulk) == [.grumpy])
      print(
        "PASS · \(PetKind.baby.acts.count) timed voice cues and early/late comfort at \(Int(hz)) Hz"
      )
      func collect(_ gag: Gag) -> [Pose] {
        demo.perform(gag)
        var out = [Pose]()
        while demo.mode == .act(gag) {
          let pose = demo.look.pose
          if out.last != pose { out.append(pose) }
          demo.tick(dt)
        }
        return out
      }
      let pig = collect(.pig)
      assert(
        pig == [
          .glance, .lid, .pigLook, .pigChin, .pigCheek, .pig, .pigCheek, .pig, .pigCheek, .pigChin,
          .pigLook, .peek, .smirk,
        ])
      let phone = collect(.phone)
      assert(Array(phone.prefix(5)) == [.glance, .slipper, .inspect, .speak, .phone])
      assert(phone.contains(.answer))
      let old = demo.point.x
      let run = collect(.steal)
      assert(run.contains(.dash2) && run.contains(.stash) && run.contains(.hiding))
      assert(abs(abs(old - demo.point.x) - demo.h * 1.52) < 0.01)
      assert(
        collect(.nose) == [.calm, .hand, .lip, .nose, .caught, .nose, .caught, .lip, .hand, .calm])
      assert(collect(.sneeze).filter { $0 == .achoo }.count == 2)
      assert(collect(.peekaboo).filter { $0 == .spy }.count == 2)
      assert(
        collect(.busted) == [
          .caught, .lid, .calm, .glance, .cheeks, .cover, .spy, .cover, .cheeks, .tongue, .grin,
          .smirk,
        ])
      assert(lines(.busted) == [.cheeky])
      for height: CGFloat in [108, 144, 192] {
        for x in [frame.minX, frame.maxX] {
          let child = Pet(bounds: frame, size: height)
          child.carry(to: CGPoint(x: x, y: frame.minY + height * 0.2), on: frame)
          child.drop()
          while child.mode == .fall { child.tick(dt) }
          assert(child.mode == .land && child.look.shoe == nil)
          child.carry(to: CGPoint(x: x, y: frame.minY + 2 * height), on: frame)
          child.drop(horizontal: x == frame.minX ? -350 : 350)
          var seen = Set<Pose>()
          var peak = 0.0
          var parkedShoe: CGPoint?
          for _ in 0..<Int(hz * 8) where child.mode != .idle {
            let a = child.look
            seen.insert(a.pose)
            if let shoe = a.shoe {
              assert(a.flip == (x == frame.maxX))
              assert(
                shoe.center.x > frame.minX + shoe.height && shoe.center.x < frame.maxX - shoe.height
              )
              assert(shoe.center.y - shoe.height / 2 >= frame.minY)
              peak = max(peak, shoe.center.y - frame.minY)
              if (1.1...4.89).contains(child.t) {
                if let parkedShoe {
                  assert(abs(parkedShoe.x - shoe.center.x) < 0.001)
                  assert(abs(parkedShoe.y - shoe.center.y) < 0.001)
                } else {
                  parkedShoe = shoe.center
                }
              }
            }
            if a.pose == .shoeOn { assert(a.shoe == nil) }
            child.tick(dt)
          }
          assert(
            seen.isSuperset(of: [
              .dangle, .airborne, .impact, .plop, .sock, .unsure, .misty, .sob, .wail, .rub,
              .rubHigh, .peekEye, .wipe, .relief, .reachFoot, .shoeOn, .pushUp, .bow, .grin,
            ]))
          assert(
            parkedShoe != nil && peak > height * 0.48 && child.mode == .idle
              && child.look.shoe == nil)
          for tap in [0.14, 1.93, 3.86] {
            child.perform(.tumble)
            while child.mode == .fall || child.t < tap { child.tick(dt) }
            let bond = child.memory.bond
            let shoe = child.look.shoe
            child.touch(head: true)
            child.touch(head: true)
            assert(child.look.shoe == shoe && abs(child.memory.bond - bond - 0.09) < 0.0001)
            for _ in 0..<Int(hz * 2.55) where child.mode != .idle {
              assert(child.look.pose != .wail)
              child.tick(dt)
            }
            assert(child.mode == .idle && child.look.shoe == nil)
          }
          child.perform(.tumble)
          for _ in 0..<Int(hz * 1.1) { child.tick(dt) }
          assert(child.look.shoe != nil)
          child.carry(to: CGPoint(x: x, y: frame.midY), on: frame)
          assert(child.look.shoe == nil)
        }
      }
      let target = demo.bestRoute([window])!
      demo.point.x = frame.maxX - 105
      demo.walk(to: 280)
      var gait = Set<Pose>()
      for _ in 0..<900 where demo.mode == .walk {
        gait.insert(demo.look.pose)
        demo.tick(dt)
      }
      assert(gait.count == 8 && demo.point.x == 280)
      demo.climb(target)
      var climb = Set<Pose>()
      var hop = Set<Pose>()
      for _ in 0..<1000 where demo.mode != .sit {
        demo.tick(dt)
        if demo.mode == .climb {
          let look = demo.look
          climb.insert(look.pose)
          assert(look.flip == (target.side > 0))
          let edge = look.flip ? window.box.maxX : window.box.minX
          assert(abs(look.x - target.side * look.size * 144 / 512 - edge) < 0.01)
        } else if demo.mode == .hop {
          hop.insert(demo.look.pose)
        }
      }
      assert(climb == [.climb1, .climb2, .climb3, .climb4, .climb5, .climb6, .climb7, .climb8])
      assert(hop == [.stretch, .mantle, .turn, .swing, .kick])
      assert(demo.mode == .sit)
      print(
        "PASS · \(Int(hz)) Hz, \(PetKind.baby.poses.count) poses, gait, climb, gestures and handoffs"
      )
    }
    let pet = Pet(bounds: frame, size: 144)
    func advance(_ frames: Int) { for _ in 0..<frames { pet.tick(1.0 / 60) } }
    assert(pet.bestRoute([Ledge(id: 1, box: frame)]) == nil)
    let path = pet.bestRoute([window])!
    pet.climb(path)
    for _ in 0..<800 where pet.mode != .sit { advance(1) }
    assert(pet.mode == .sit)
    let from = pet.point
    var moved = window
    moved.box.origin.x += 52
    pet.updateWindows([moved])
    assert(pet.point.x == from.x + 52)
    pet.updateWindows([])
    assert(pet.mode == .fall)
    advance(130)
    assert(pet.needsComfort)
    advance(330)
    assert(pet.mode == .idle && pet.point.y == frame.minY)
    pet.perch(path, at: window.box.midX)
    assert(pet.point.x == window.box.midX)
    pet.touch(head: true)
    assert(pet.mode == .fall)
    advance(460)
    for _ in 0..<3 {
      pet.touch(head: false)
      advance(15)
    }
    assert(pet.mode == .act(.sulk) && pet.memory.grudge > 0.55)
    advance(210)
    let grudge = pet.memory.grudge
    pet.touch(head: true)
    assert(pet.mode == .act(.happy) && pet.memory.grudge < grudge)
    var restored = try JSONDecoder().decode(
      Personality.self, from: JSONEncoder().encode(pet.memory))
    let bond = restored.bond
    restored.rest(since: restored.saved.addingTimeInterval(1000))
    assert(restored.bond == bond && restored.grudge == 0 && restored.energy == 1)
    let other = CGRect(x: -1600, y: -140, width: 1600, height: 900)
    pet.carry(to: CGPoint(x: -1290, y: 560), on: other)
    assert(pet.mode == .carried && pet.point.y == 560)
    pet.drop(horizontal: 340)
    advance(460)
    assert(pet.point.y == other.minY && pet.point.x > -1290)
    pet.perform(.pig)
    advance(180)
    assert(pet.look.pose == .peek)
    pet.touch(head: false)
    assert(pet.mode == .idle)
    for height in [108.0, 144, 192] {
      let narrow = Ledge(id: 98, box: CGRect(x: 230, y: 90, width: 155, height: 220))
      let atLeft = Climb(ledge: window, side: -1, seatFraction: 0)
      assert(atLeft.seat(height).x - height * 0.2 >= window.box.minX + 82)
      if height == 192 { assert(!Climb(ledge: narrow, side: -1).fits(frame, height)) }
      pet.h = height
      pet.reset(frame)
      pet.updateWindows([window])
      for _ in 0..<18000 {
        advance(1)
        assert(pet.point.x >= frame.minX && pet.point.x <= frame.maxX)
        assert(pet.point.y >= frame.minY && pet.point.y + pet.h * 0.94 <= frame.maxY)
      }
    }
    print("PASS · route, gravity, release, touch, memory, displays, 15 simulated minutes")
  }
}
