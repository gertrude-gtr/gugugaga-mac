import AppKit

extension Companion {
  func smokeTest() {
    showDemo()
    ticker?.invalidate()
    afterUpdate { [self] in
      guard let demo else { fail("No window") }
      refresh()
      guard pet.ledges.first?.id == demo.windowNumber, let plan = pet.bestRoute(pet.ledges) else {
        fail("Cannot attach to exercise window: \(demo.frame) vs \(pet.bounds)")
      }
      pet.climb(plan)
      for _ in 0..<1800 where pet.mode != .sit {
        pet.tick(1.0 / 60)
        draw()
      }
      guard pet.mode == .sit && panel.isVisible else { fail("Not seated") }
      let y = pet.point.y
      demo.setFrameOrigin(CGPoint(x: demo.frame.minX + 12, y: demo.frame.minY - 16))
      afterUpdate { [self] in
        refresh()
        guard abs(pet.point.y - y + 16) < 2 else {
          fail("Follow: \(pet.mode) y=\(pet.point.y) previous y=\(y)")
        }
        demo.orderOut(nil)
        afterUpdate { [self] in
          refresh()
          guard pet.mode == .fall else { fail("Expected fall, got \(pet.mode)") }
          for _ in 0..<150 {
            pet.tick(1.0 / 60)
            draw()
          }
          guard pet.mode == .idle else { fail("Not on ground") }
          guard view.containsScreenPoint(CGPoint(x: panel.frame.midX, y: panel.frame.midY)) else {
            fail("Centre not clickable")
          }
          guard !view.containsScreenPoint(CGPoint(x: panel.frame.minX + 1, y: panel.frame.minY + 1))
          else { fail("Corner hit") }
          for gag in Gag.allCases {
            pet.perform(gag)
            while pet.mode == .act(gag) && pet.t < 7 {
              pet.tick(1.0 / 30)
              draw()
            }
            guard pet.mode == .idle else { fail("stuck in \(gag)") }
          }
          print("PASS · native AppKit, transparent hit test, window climb/follow/drop, 7 gags")
          NSApp.terminate(nil)
        }
      }
    }
  }
  private func afterUpdate(_ block: @escaping () -> Void) {
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.28, execute: block)
  }
  private func fail(_ reason: String) -> Never {
    FileHandle.standardError.write(Data(("Smoke failure: " + reason + "\n").utf8))
    exit(2)
  }
}
