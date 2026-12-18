import CoreGraphics
import Foundation

@main struct Behavior {
  static func main() throws {
    let frame = CGRect(x: 0, y: 34, width: 1200, height: 760)
    let window = Ledge(id: 32, box: CGRect(x: 260, y: 118, width: 580, height: 336))
    // Verify that each intermediate remains visible even at the lower idle tick rate.
    for hz in [30.0, 60.0] {
      let demo = Pet(bounds: frame, size: 144)
      let dt = 1 / hz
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
      assert(collect(.nose) == [.calm, .hand, .lip, .nose, .lip, .hand, .calm])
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
      for _ in 0..<1000 where demo.mode != .sit {
        demo.tick(dt)
        if demo.mode == .climb || demo.mode == .hop { climb.insert(demo.look.pose) }
      }
      assert(climb.count == 8 && demo.mode == .sit)
      print(
        "PASS · \(Int(hz)) Hz, \(Pose.allCases.count) poses, gait, climb, gestures and handoffs")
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
    assert(pet.mode == .idle && pet.point.y == frame.minY)
    pet.perch(path, at: window.box.midX)
    assert(pet.point.x == window.box.midX)
    pet.touch(head: true)
    assert(pet.mode == .fall)
    advance(130)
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
    advance(152)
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
