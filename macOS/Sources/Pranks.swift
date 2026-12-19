import CoreGraphics
import Foundation

enum Prank: String, CaseIterable {
  case rocket = "屁屁火箭"
  case pointers = "喷出一窝鼠标"
  case twins = "分身捉迷藏"

  var duration: Double {
    switch self {
    case .rocket: return 4.5
    case .pointers: return 7.8
    case .twins: return 7.2
    }
  }
  var cue: Double {
    switch self {
    case .rocket: return 1.36
    case .pointers: return 0.82
    case .twins: return 2.95
    }
  }
}

// The panel, offline renderer and hit test use the exact same geometry.
// Only a cursor critter or a double has a target. Smoke and stars never intercept clicks.
struct StageProp: Equatable {
  enum Graphic: Equatable {
    case twin(Pose, Int?)
    case pointer(Int)
    case puff, star
  }
  let graphic: Graphic
  let center: CGPoint
  let height: CGFloat
  var angle: CGFloat = 0
  var opacity: CGFloat = 1
  var flip = false
  var target: Int?
}

struct PrankScene {
  let trick: Prank
  let start: CGFloat
  let direction: CGFloat
  private let shuffleDirection: CGFloat
  private let returnToMiddle: Bool
  private(set) var caught: Double?
  private(set) var cleared = false
  private var popped: [Int: Double] = [:]

  init(_ trick: Prank, x: CGFloat, bounds: CGRect, hidingPlace: Int) {
    self.trick = trick
    self.start = x
    self.direction = x > bounds.midX ? -1 : 1
    self.shuffleDirection = hidingPlace > 0 ? -1 : 1
    self.returnToMiddle = hidingPlace == 0
  }

  var status: String {
    if cleared { return "一个都没跑掉！" }
    if caught != nil { return "怎么被你看见了" }
    switch trick {
    case .rocket: return "刚才谁放的？"
    case .twins: return "偷看的那只是真的"
    case .pointers: return "点掉小箭头 · \(popped.count) / 4"
    }
  }

  mutating func tap(_ target: Int?, at time: Double) {
    guard caught == nil else { return }
    if let id = target {
      let total = trick == .pointers ? 4 : (trick == .twins ? 2 : 0)
      guard (0..<total).contains(id), popped[id] == nil else { return }
      popped[id] = time
      guard trick == .pointers && popped.count == total else { return }
      cleared = true
    }
    caught = time
  }

  func finished(at time: Double) -> Bool {
    if let caught { return time >= revealTime(caught) + 1.40 }
    return time >= trick.duration
  }

  private func revealTime(_ time: Double) -> Double {
    // Finish an airborne arc or the shuffle before reacting to a tap.
    switch trick {
    case .rocket:
      if (0.55..<0.86).contains(time) { return 0.86 }
      return (1.24..<2.31).contains(time) ? 2.31 : time
    case .twins:
      if (1.25..<1.80).contains(time) { return 1.80 }
      return (1.84..<2.38).contains(time) ? 2.38 : time
    case .pointers: return time
    }
  }

  private func ease(_ t: Double) -> Double {
    let v = min(1, max(0, t))
    return v * v * (3 - 2 * v)
  }
  private func hop(_ t: Double) -> Double {
    let v = min(1, max(0, t))
    return 4 * v * (1 - v)
  }

  func look(at t: Double, kind: PetKind, height h: CGFloat, bounds: CGRect) -> Look {
    let m = kind.manifest
    let floor = bounds.minY
    let bodyWidth = m?.aspect ?? 0.85
    let pad = min(bounds.width / 2, h * bodyWidth * 0.5)
    func safe(_ x: CGFloat) -> CGFloat { min(bounds.maxX - pad, max(bounds.minX + pad, x)) }
    let center = safe(start)
    let reveal = caught.map { t - revealTime($0) } ?? -1
    let lastPop = popped.values.max() ?? -10
    func pose(_ keys: [(Double, Pose)]) -> Pose {
      keys.last(where: { $0.0 <= t })?.1 ?? .calm
    }
    // Use semantic clips and their actual number of frames. No package ID or
    // sheet coordinates are hardcoded. Even a two-clip pet can join in.
    func tile(_ p: Pose) -> Int? {
      guard let m else { return nil }
      let key: String
      let progress: Double
      switch p {
      case .calm, .glance, .smirk: (key, progress) = ("idle", 0)
      case .lid, .blink, .cover: (key, progress) = ("sleep", 0)
      case .airborne, .surprised, .inhale: (key, progress) = ("fall", 0)
      case .brace, .knees, .impact, .plop: (key, progress) = ("land", 0)
      case .grin, .cheeks, .tongue: (key, progress) = ("pat", 0.5)
      case .achoo: (key, progress) = ("tap", 0.44)
      case .spy, .caught: (key, progress) = ("tap", 0.69)
      default: (key, progress) = ("tease", 0.42)
      }
      let clip = m.clips[key] ?? m.clips["tap"]!
      return clip.frame(at: clip.seconds * progress, loop: false)
    }
    let offset = h * (m?.footOffset ?? 0)
    var a = Look(pose: .calm, x: center, y: floor - offset, size: h)
    let spacing = min((bounds.width / 2 - pad) * 0.94, h * max(0.81, bodyWidth * 0.96))
    let pointerReach = max(0, min(1.33 * spacing, bounds.width / 2 - h * 0.23))
    let margin = min(
      bounds.width / 2, trick == .pointers ? max(pad, pointerReach + h * 0.23) : pad + spacing)
    let middle = min(bounds.maxX - margin, max(bounds.minX + margin, center))
    let stageX = trick == .rocket ? safe(center + direction * 0.56 * h) : middle
    let extent = max(1.58 * h, spacing + pad + h * 0.25, pointerReach + 0.38 * h)
    a.stage = CGRect(x: stageX - extent, y: floor - offset, width: extent * 2, height: 2.05 * h + offset)
    func sparks(x: CGFloat, y: CGFloat, age: Double) {
      guard (0..<0.38).contains(age) else { return }
      let u = age / 0.38
      for i in 0..<4 {
        let angle = Double(i) * .pi / 2 + 0.38
        let radius = h * (0.06 + 0.25 * ease(u))
        a.props.append(
          StageProp(
            .star, x + radius * cos(angle), y + radius * sin(angle),
            h * (0.12 - 0.075 * u), angle: angle + u, opacity: 1 - u * u))
      }
    }

    switch trick {
    case .rocket:
      let time = caught.map { min(t, revealTime($0)) } ?? t
      let flight = (time - 1.24) / 0.86
      let push = ease(flight) + 0.12 * ease((time - 2.10) / 0.21)
      a.x = safe(center + h * direction * push)
      a.y +=
        h
        * (0.092 * hop((time - 0.55) / 0.31)
          + 0.78 * hop(flight) + 0.105 * hop((time - 2.10) / 0.21))
      a.pose = pose([
        (0, .glance), (0.25, .pout), (0.43, .knees), (0.55, .surprised), (0.86, .brace),
        (1.04, .glare), (1.15, .knees), (1.24, .airborne), (1.83, .surprised),
        (2.10, .impact), (2.18, .plop), (2.52, .unsure), (2.93, .caught),
        (3.16, .cover), (3.50, .spy), (3.80, .pushUp), (4.05, .smirk), (4.21, .grin),
      ])
      a.flip = direction < 0
      for i in 0..<5 {
        let at = [0.53, 1.22, 1.31, 1.43, 1.60][i]
        let age = (t - at) / (i == 0 ? 0.64 : 1.12)
        guard (0..<1).contains(age), caught.map({ at <= revealTime($0) }) ?? true else { continue }
        let launch = hop((at - 1.24) / 0.86)
        let shift = direction * (ease((at - 1.24) / 0.86) - 0.14 - age * 0.22)
        let size = h * (i == 0 ? 0.25 : 0.48 - Double(i) * 0.04) * (0.54 + 0.72 * ease(age * 3))
        let px = min(bounds.maxX - size / 2, max(bounds.minX + size / 2, center + h * shift))
        let py = floor + max(size * 0.52, h * (0.11 + 0.74 * launch + age * 0.20))
        a.props.append(
          StageProp(
            .puff, px, py, size, angle: direction * age * 0.6,
            opacity: 1 - ease((age - 0.45) / 0.55)))
      }
    case .pointers:
      let x = center + (middle - center) * ease(t / 0.72)
      a.x = x
      a.pose = pose([
        (0, .glance), (0.28, .twitch), (0.48, .inhale), (0.79, .achoo), (1.11, .sniff),
        (1.39, .surprised), (1.86, .glance), (2.24, .smirk), (3.34, .spy), (3.88, .grin),
        (4.88, .glance), (5.65, .smirk), (6.25, .inhale), (6.93, .cheeks), (7.31, .tongue),
      ])
      a.y += h * 0.11 * hop((t - 0.73) / 0.40)
      for i in 0..<4 {
        let k = Double(i)
        let birth = 0.80 + 0.064 * k
        let flight = (t - birth) / (0.61 + k * 0.062)
        let back = ease((t - 6.24 - k * 0.07) / 0.50)
        guard flight >= 0 && back < 1 else { continue }
        let dir: CGFloat = i.isMultiple(of: 2) ? -1 : 1
        let distance =
          i < 2 ? min(spacing * 0.81, max(pointerReach * 0.50, pointerReach - h * 0.36)) : pointerReach
        let size = h * 0.315 * (0.35 + 0.65 * ease(flight * 3)) * (1 - back)
        let dx = dir * min(bounds.width / 2 - size * 0.7, distance) * ease(flight) * (1 - back)
        let px = min(bounds.maxX - size * 0.7, max(bounds.minX + size * 0.7, x + dx))
        let bounce = 0.23 * hop((flight - 1) / 0.40) + 0.08 * hop((flight - 1.40) / 0.23)
        let floating = 0.043 * (1 + sin(t * 4.8 + k * 2)) * ease(flight - 1.4)
        let y = 0.20 + 0.43 * (1 - min(1, flight)) + 0.70 * hop(flight) + bounce + floating
        let py = floor + h * (y + back * (0.66 - y) + 0.16 * hop(back))
        if let when = popped[i] {
          sparks(x: px, y: py, age: t - when)
        } else if reveal < 0 {
          a.props.append(
            StageProp(
              .pointer(i), px, py, size, angle: dir * (0.24 + 0.18 * sin(t * 5 + k)),
              flip: dir < 0, target: i))
        }
      }
    case .twins:
      let shuffleTime = caught.map { min(t, revealTime($0)) } ?? t
      let spread = ease((shuffleTime - 0.50) / 0.50)
      let swap = ease((shuffleTime - 1.25) / 0.55)
      let swapAgain = ease((shuffleTime - 1.84) / 0.54)
      let returnHome = ease((shuffleTime - 6.10) / 0.43)
      let x = center + (middle - center) * ease(shuffleTime / 0.52)
      let step = spacing * shuffleDirection * (1 - returnHome)
      let peek = (2.83..<3.30).contains(t) || (4.08..<4.63).contains(t) || (5.45..<5.90).contains(t)
      // Swap with the first double, then either hop back to center
      // or leap across both. The real pet can end in any of the three slots.
      let secondHop = returnToMiddle ? swapAgain : 2 * swapAgain
      a.x = safe(x + step * (swap - secondHop))
      a.y += h * (0.27 * hop(swap) + 0.32 * hop(swapAgain))
      a.pose = t < 0.50 ? (t < 0.23 ? .smirk : .cheeks) : (peek ? .spy : .cover)
      if t >= 6.46 { a.pose = t < 6.93 ? .tongue : .grin }
      if peek && reveal < 0 { sparks(x: a.x, y: floor + h, age: t - (t < 4 ? 2.83 : t < 5 ? 4.08 : 5.45)) }
      if t > 0.50 && t < 6.53 && reveal < 0 {
        for i in 0..<2 {
          let first = spread - swap + (returnToMiddle ? swapAgain : 0)
          let second = -spread + (returnToMiddle ? 0 : secondHop)
          let dx = i == 0 ? first : second
          let px = safe(x + step * dx)
          if let when = popped[i] {
            sparks(x: px, y: floor + h * 0.52, age: t - when)
            continue
          }
          let up = h * 0.16 * hop(spread)
          a.props.append(
            StageProp(
              .twin(.cover, tile(.cover)), px, floor - offset + h / 2 + up,
              h, opacity: spread * (1 - returnHome), target: i))
        }
      }
    }
    if t - lastPop < 0.34 && caught == nil { a.pose = .grin }
    if reveal >= 0 {
      a.pose =
        cleared
        ? (reveal < 0.32 ? .surprised : .grin)
        : reveal < 0.27
          ? .caught
          : reveal < 0.56
            ? .cover
            : reveal < 0.82
              ? .spy
              : reveal < 1.19 ? .tongue : .grin
      a.y += h * (cleared ? 0.24 : 0.115) * hop((reveal - 0.78) / 0.38)
      sparks(x: a.x, y: floor + h * 1.03, age: reveal)
    }
    if let m {
      a.tile = tile(a.pose)
      a.flip = m.mirror && a.flip
    } else {
      switch a.pose {
      case .knees: a.size *= 0.934
      case .impact: a.size *= 0.81
      case .plop, .unsure: a.size *= 0.862
      case .pushUp, .airborne: a.size *= 0.91
      default: break
      }
      if kind == .penguin { Penguin.align(&a, height: h, onLedge: false, bounds: bounds) }
    }
    return a
  }
}

extension StageProp {
  fileprivate init(
    _ graphic: Graphic, _ x: CGFloat, _ y: CGFloat, _ height: CGFloat, angle: CGFloat = 0,
    opacity: CGFloat = 1, flip: Bool = false, target: Int? = nil
  ) {
    self.init(
      graphic: graphic, center: CGPoint(x: x, y: y), height: height, angle: angle,
      opacity: opacity, flip: flip, target: target)
  }
}
