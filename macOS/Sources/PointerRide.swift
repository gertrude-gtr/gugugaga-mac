import CoreGraphics
import Foundation

// One short, interruptible run. Positions are in AppKit screen points throughout.
// The animation driver discards this value on either stop or finish.
struct PointerRide {
  enum Step: Equatable {
    case wait
    case move(CGPoint)
    case stop, finish
  }

  private let start: CGPoint
  private let area: CGRect
  private let started: Double
  private var lastTick: Double
  private var firstMove: Double?
  private var expected: CGPoint
  private let input: UInt32

  init(point: CGPoint, area: CGRect, time: Double, input: UInt32) {
    start = point
    expected = point
    self.area = area
    started = time
    lastTick = time
    self.input = input
  }

  mutating func step(
    time: Double, beat: Double, pointer: CGPoint, hand: CGPoint, input: UInt32, buttons: Int
  ) -> Step {
    // Never catch up after a stall, a desktop change or any physical mouse input.
    guard input == self.input, buttons == 0,
      abs(pointer.x - expected.x) < 0.5, abs(pointer.y - expected.y) < 0.5,
      area.contains(pointer), time >= lastTick, time - lastTick <= 0.16,
      time - started <= 2.65
    else { return .stop }
    lastTick = time
    if beat >= 2.32 { return .finish }
    guard beat >= 1.02 else { return .wait }
    if let firstMove, time - firstMove >= 1.4 { return .stop }
    let f = min(1.0, (beat - 1.02) / 0.32)
    let pull = f * f * (3 - 2 * f)
    let target = CGPoint(
      x: (start.x + (hand.x - start.x) * pull).rounded(),
      y: (start.y + (hand.y - start.y) * pull).rounded())
    guard area.insetBy(dx: 2, dy: 2).contains(target),
      hypot(target.x - start.x, target.y - start.y) <= 425,
      hypot(target.x - pointer.x, target.y - pointer.y) <= 40
    else { return .stop }
    guard target != expected else { return .wait }
    if firstMove == nil { firstMove = time }
    expected = target
    return .move(target)
  }

  // Counts only. In particular, no input hook, key listener or click synthesis.
  static func inputStamp() -> UInt32 {
    var stamp: UInt32 = 0
    for event in [
      CGEventType.mouseMoved, .leftMouseDown, .rightMouseDown, .otherMouseDown, .scrollWheel,
    ] {
      stamp &+= CGEventSource.counterForEventType(.combinedSessionState, eventType: event)
    }
    return stamp
  }

  static func quartz(_ point: CGPoint, primaryTop: CGFloat) -> CGPoint {
    CGPoint(x: point.x, y: primaryTop - point.y)
  }

  static func move(to point: CGPoint, primaryTop: CGFloat) -> Bool {
    CGWarpMouseCursorPosition(quartz(point, primaryTop: primaryTop)) == .success
  }
}
