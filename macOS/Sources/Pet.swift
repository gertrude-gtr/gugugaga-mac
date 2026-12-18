import CoreGraphics
import Foundation

enum Pose: Int, CaseIterable {
  case grin, glance, nose, glare, thief, phone, pig, peek, hiding
  case stride1, stride2, stride3, stride4, stride5, stride6, stride7, stride8
  case reach, bend, pull, stretch, mantle, turn, swing, kick, sitting, surprised
  case pigLook, pigChin, pigCheek
  case dash1, dash2, dash3, stash, slipper, inspect, speak, answer
  case lid, smirk, pout, hand, lip, brace, knees
  case calm, blink, crouch, asleep
  case plop, sock, unsure, misty, sob, wail, rub, peekEye
  case rubHigh, wipe, relief, reachFoot, shoeOn, pushUp, bow, looseShoe
  case caught, cheeks, cover, spy, tongue
  case dangle, airborne, impact, twitch, inhale, achoo, sniff
}
enum Gag: String, CaseIterable {
  case tumble = "摔个屁股墩"
  case peekaboo = "躲猫猫"
  case sneeze = "忍不住的喷嚏"
  case steal = "偷走光标"
  case phone = "拖鞋来电"
  case pig = "小猪贴脸"
  case prank = "碰瓷"
  case sulk = "气鼓鼓"
  case happy = "摸摸头"
  case nose = "抠鼻子"
  var duration: Double {
    switch self {
    case .tumble: return 6.18
    case .peekaboo: return 4.1
    case .sneeze: return 3.75
    case .steal: return 5.3
    case .phone: return 4.8
    case .pig: return 5.65
    case .prank: return 3.1
    case .sulk: return 3.4
    case .happy: return 1.8
    case .nose: return 3.6
    }
  }
}
enum Mode: Equatable {
  case idle, walk, climb, hop, sit, fall, land, carried, sleep
  case act(Gag)
}
struct Personality: Codable {
  var bond = 0.0, grudge = 0.0, energy = 0.8, mischief = 0.3
  var saved = Date()
  mutating func rest(since now: Date) {
    let elapsed = max(0, now.timeIntervalSince(saved))
    grudge = max(0, grudge - elapsed / 180)
    energy = min(1, energy + elapsed / 900)
    saved = now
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
}

final class Pet {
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
  private var destination: CGFloat = 0, velocity: CGFloat = 0, drift: CGFloat = 0
  private var sign: CGFloat = 1, distance: CGFloat = 0, liftStart: CGFloat = 0
  private var walkSpeed: CGFloat = 0
  private var timer = 5.0, nextBlink = 2.6, blinkEnd = 0.0, lastTap = -10.0
  private var lastTrip = -60.0, lastPig = -60.0, lastPayback = -90.0
  private var touches = 0
  private var shake: CGFloat = 0
  private var fallHeight: CGFloat = 0
  private(set) var comfortAt: Double?
  private var leftShoe = false
  var needsComfort: Bool { mode == .act(.tumble) && comfortAt == nil && t < 4.12 }
  init(bounds: CGRect, size: CGFloat, memory: Personality = Personality()) {
    self.bounds = bounds
    self.h = size
    self.memory = memory
    self.point = CGPoint(x: bounds.midX + bounds.width * 0.23, y: bounds.minY)
    reset(bounds)
  }
  private func enter(_ value: Mode) {
    mode = value
    t = 0
    comfortAt = nil
    if value == .act(.tumble) {
      leftShoe = point.x > bounds.midX
      touches = 0
      lastTap = -10
    }
    if value == .walk { walkSpeed = 0 }
    if value == .idle { timer = .random(in: 4...9) }
    if value == .sit { timer = .random(in: 8...18) }
    if value == .sleep { timer = .random(in: 18...35) }
  }
  private func safeX(_ x: CGFloat) -> CGFloat {
    min(bounds.maxX - h * 0.38, max(bounds.minX + h * 0.38, x))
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
  func perform(_ gag: Gag) {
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
    if gag == .pig { lastPig = clock }
    enter(.act(gag))
  }
  func touch(head: Bool) {
    if mode == .act(.tumble) {
      if needsComfort {
        comfortAt = max(0.32, t)
        memory.bond = min(1, memory.bond + 0.09)
        memory.grudge = max(0, memory.grudge - 0.24)
      }
      return
    }
    if mode == .fall { return }
    if mode == .act(.pig) {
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
      memory.grudge = min(1, memory.grudge + 0.67)
      memory.mischief = 1
      perform(.sulk)
    } else if head {
      memory.bond = min(1, memory.bond + 0.065)
      memory.grudge = max(0, memory.grudge - 0.3)
      perform(.happy)
    } else {
      memory.mischief = min(1, memory.mischief + 0.14)
      perform(touches > 1 ? .prank : .nose)
    }
  }
  func carry(to p: CGPoint, on screen: CGRect) {
    if mode != .carried {
      route = nil
      shake = 0
      enter(.carried)
    }
    bounds = screen
    let next = CGPoint(x: safeX(p.x), y: min(screen.maxY - h, max(p.y, screen.minY)))
    shake += min(h * 0.6, hypot(point.x - next.x, point.y - next.y))
    point = next
  }
  func drop(horizontal speed: CGFloat = 0) {
    fallHeight = max(0, point.y - bounds.minY)
    if mode == .carried && shake > h * 6 {
      memory.grudge = min(1, memory.grudge + 0.47)
      memory.mischief = 1
    }
    route = nil
    velocity = 0
    drift = max(-h * 2, min(h * 2, speed))
    enter(.fall)
  }
  private func decide() {
    if memory.grudge > 0.47 && clock - lastPayback > 42 {
      lastPayback = clock
      perform(.steal)
    } else if memory.energy < 0.17 {
      enter(.sleep)
    } else if autoClimb, clock - lastTrip > 40, let plan = bestRoute(ledges) {
      climb(plan)
    } else if Double.random(in: 0...1) < memory.mischief * 0.58 {
      let choices: [Gag] =
        [.phone, .steal, .prank, .nose, .sneeze, .peekaboo] + (clock - lastPig > 120 ? [.pig] : [])
      perform(choices.randomElement()!)
      memory.mischief = 0.15
    } else {
      let follow = nearMouse && Double.random(in: 0...1) < memory.bond
      let stride = h * CGFloat.random(in: 1.2...3.5)
      let direction: CGFloat =
        point.x < bounds.minX + stride
        ? 1 : (point.x > bounds.maxX - stride ? -1 : (Bool.random() ? 1 : -1))
      walk(to: follow ? mouseX : point.x + direction * stride)
    }
  }
  func tick(_ dt: Double) {
    clock += dt
    t += dt
    memory.grudge = max(0, memory.grudge - dt / 180)
    memory.energy = min(1, max(0, memory.energy + (mode == .sleep ? dt / 26 : -dt / 360)))
    memory.mischief = min(1, memory.mischief + dt / 55)
    if clock >= nextBlink {
      blinkEnd = clock + 0.19
      nextBlink = clock + Double.random(in: 2.3...5.6)
    }
    switch mode {
    case .idle: if t >= timer { decide() }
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
        if route != nil { enter(.climb) } else { enter(.idle) }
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
        enter(fallHeight >= h * 0.45 ? .act(.tumble) : .land)
      }
    case .land: if t > 0.76 { enter(.idle) }
    case .sleep: if t > timer { enter(.idle) }
    case .act(let gag):
      if gag == .steal {
        // Integrate the part of this tick that actually overlaps the running beat.
        let progress = dashProgress(t) - dashProgress(t - dt)
        point.x = safeX(point.x + sign * h * 1.52 * progress)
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
  var look: Look {
    var a = Look(pose: .calm, x: point.x, y: point.y, size: h)
    switch mode {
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
      a.pose = cycle(t * 2, [.reach, .bend, .pull, .stretch])
      a.flip = route?.side == 1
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
        if t < 1.18 {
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
      case .phone:
        a.pose = sequence(
          t,
          [
            (0, .glance), (0.38, .slipper), (0.54, .inspect), (0.97, .speak), (1.10, .phone),
            (1.55, .speak), (1.69, .answer), (1.84, .speak), (1.94, .phone), (2.84, .speak),
            (2.94, .answer), (3.21, .speak),
            (3.37, .phone), (3.96, .speak), (4.08, .inspect), (4.33, .slipper), (4.51, .pout),
          ])
      case .pig:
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
