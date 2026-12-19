import Foundation

enum PrankTests {
  static func check() throws {
    let pack = try PetPackage(contentsOf: URL(fileURLWithPath: "../skills/pet-forge/examples/pip/Pip.pet"))
    let screen = CGRect(x: -1230, y: 40, width: 1200, height: 750)
    for kind in [PetKind.baby, .penguin, .imported(pack.manifest)] {
      let atlas =
        kind.manifest != nil
        ? Atlas(package: pack, pixelHeight: 288)
        : Atlas(URL(fileURLWithPath: kind == .baby ? "../造型素材" : "Penguin"), pixelHeight: 288, kind: kind)
      let pet = Pet(bounds: screen, size: 144, kind: kind)
      pet.playful = false
      for trick in Prank.allCases {
        for sign in [-1, 1] {
          pet.point.x = sign < 0 ? screen.minX : screen.maxX
          pet.playPrank(trick, hidingPlace: sign)
          var lines = 0
          let stage = pet.look.stage!
          while pet.mode != .idle {
            let a = pet.look
            assert(a.stage == stage && !pet.realPointerAct && a.shoe == nil)
            assert(pet.t < trick.duration + 0.1 && pet.cadence <= 60)
            assert((a.tile != nil) == (kind.manifest != nil))
            let body = atlas.bodyRect(a)
            assert(stage.insetBy(dx: -1, dy: -1).contains(body) && screen.contains(body.centerPoint))
            for prop in a.props {
              assert(atlas.propRect(prop).intersects(stage))
              if let id = prop.target, (2.6...5.9).contains(pet.t) {
                assert(screen.contains(prop.center))
                assert(
                  atlas.target(in: a, at: prop.center) == id,
                  "Missed \(kind.name) \(trick) \(id) at \(pet.t)")
              }
            }
            let before = pet.t
            pet.tick(1 / pet.cadence)
            if pet.voiceLine(since: before) != nil { lines += 1 }
          }
          assert(lines == 1 && pet.scene == nil && pet.look.props.isEmpty)
          assert(atlas.cachedBytes <= Atlas.capacity)
        }
      }
      pet.playPrank(.pointers)
      pet.tick(2.9)
      let targets = pet.look.props.compactMap(\.target)
      assert(targets == [0, 1, 2, 3])
      for id in targets {
        pet.touch(head: false, target: id)
        pet.touch(head: false, target: id)
        pet.tick(0.08)
        assert(!pet.look.props.contains(where: { $0.target == id }))
        assert(pet.scene?.cleared == (id == 3))
      }
      pet.tick(1.5)
      assert(pet.mode == .idle)
      for slot in -1...1 {
        pet.point.x = screen.midX
        pet.playPrank(.twins, hidingPlace: slot)
        pet.tick(3)
        let a = pet.look
        let copies = a.props.filter { $0.target != nil }
        let rank = copies.filter { $0.center.x < a.x }.count
        assert(copies.count == 2 && rank == slot + 1)
        assert(copies.allSatisfy { abs($0.center.x - a.x) > 0.75 * pet.h })
        pet.reset(screen)
      }
      pet.playPrank(.twins)
      pet.tick(3)
      assert(pet.look.pose == .spy && pet.look.props.compactMap(\.target).count == 2)
      pet.touch(head: false, target: 1)
      assert(pet.scene?.caught == nil && pet.look.props.compactMap(\.target) == [0])
      pet.touch(head: false)
      assert(pet.look.pose == .caught && pet.look.props.compactMap(\.target).isEmpty)
      pet.carry(to: screen.centerPoint, on: screen)
      assert(pet.scene == nil && pet.look.props.isEmpty)
      for time in [0.67, 1.65] {
        pet.playPrank(.rocket)
        pet.tick(time)
        let base = screen.minY - pet.h * (kind.manifest?.footOffset ?? 0)
        assert(pet.look.y > base && !pet.look.props.isEmpty)
        pet.touch(head: true)
        pet.tick(time < 1 ? 0.25 : 0.72)
        assert(abs(pet.look.y - base) < 0.01 && pet.look.pose == .caught)
      }

      var mind = Mind()
      var m = Personality()
      m.mischief = 1
      func eligible(_ time: Double = 100, busy: Bool = false, near: Bool = false, playful: Bool = true)
        -> Bool
      {
        mind.options(
          m, at: time, near: near, canClimb: false, awayFromHome: false, busy: busy, playful: playful,
          kind: kind
        )
        .contains { $0.0 == .stunt }
      }
      assert(eligible() && !eligible(busy: true) && !eligible(near: true) && !eligible(playful: false))
      mind.started(.stunt, at: 100)
      assert(!eligible(219) && eligible(220))
      m.habits.record(.comforted, at: 220)
      assert(!eligible(237))
      print("PASS · \(kind.name) 3 pranks, both edges, mask hits, early catches, cache and cooldown")
    }
  }
}

extension CGRect {
  fileprivate var centerPoint: CGPoint { CGPoint(x: midX, y: midY) }
}
