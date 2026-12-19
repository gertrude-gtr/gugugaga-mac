import CoreGraphics
import Foundation
import ImageIO

// The source grids have different amounts of air under the feet. Register each
// row to the same baseline before scaling, keeping a narrow transparent margin.
enum Penguin {
  typealias Tile = (Pose, Int, Int, Int, Int)

  static func icon(in dir: URL) -> CGImage {
    let file = dir.appendingPathComponent("0.png")
    let source = CGImageSourceCreateWithURL(file as CFURL, nil)!
    let image = CGImageSourceCreateThumbnailAtIndex(
      source, 0,
      [
        kCGImageSourceCreateThumbnailFromImageAlways: true,
        kCGImageSourceThumbnailMaxPixelSize: 768,
      ] as CFDictionary)!
    // The face is too busy at 22 pt. Use the hood's eyes and golden bill.
    return image.cropping(to: CGRect(x: 46, y: 9, width: 100, height: 58))!
  }

  static func sheets(_ load: (Int, [Tile]) -> Void) {
    func row(_ poses: [Pose], _ y: Int, _ height: Int, _ width: Int = 364) -> [Tile] {
      precondition(poses.count == 4)
      return poses.enumerated().map { (i, p) in (p, i * 384 + (384 - width) / 2, y, width, height) }
    }
    load(
      0,
      row([.calm, .lid, .blink, .glance], 7, 489) + row([.smirk, .grin, .pout, .glare], 519, 489))
    load(
      1,
      row([.stride1, .stride2, .stride3, .stride4], 8, 477)
        + row([.stride5, .stride6, .stride7, .stride8], 521, 477))
    load(
      2,
      row([.wings, .wave, .fish, .nibble], 1, 495, 382)
        + row([.chew, .crumbs, .caught, .tongue], 514, 495))
    load(
      3,
      row([.reach, .bend, .pull, .stretch], 2, 480) + [
        (.mantle, 10, 546, 374, 396), (.turn, 412, 526, 348, 431),
        (.swing, 792, 522, 344, 471), (.kick, 1160, 525, 368, 482),
      ])
    load(
      4,
      row([.impact, .sock, .unsure, .misty], 10, 470, 384)
        + row([.sob, .wail, .rub, .peekEye], 524, 474))
    load(
      5,
      row([.rubHigh, .wipe, .relief, .reachFoot], 12, 473) + [
        (.shoeOn, 30, 526, 346, 472), (.pushUp, 410, 566, 340, 424),
        (.bow, 805, 516, 310, 478), (.looseShoe, 1198, 640, 288, 233),
      ])
    load(
      6,
      [
        (.thief, 11, 2, 370, 494), (.dash1, 400, 4, 359, 488),
        (.dash2, 770, 11, 382, 466), (.dash3, 1152, 26, 378, 452),
      ]
        + row([.stash, .hiding, .cover, .spy], 515, 494))
    load(
      7,
      [
        (.surprised, 20, 11, 354, 464), (.dangle, 404, 11, 346, 457),
        (.airborne, 780, 24, 358, 444), (.knees, 1164, 73, 362, 396),
      ]
        + row([.twitch, .inhale, .achoo, .sniff], 524, 476, 372))
    load(
      8,
      row([.pigLook, .pigChin, .pigCheek, .pig], 0, 505)
        + [
          (.cheeks, 30, 522, 324, 477), (.brace, 394, 552, 370, 445),
          (.crouch, 799, 585, 329, 397), (.sitting, 1168, 522, 352, 451),
          (.peek, 1, 0, 382, 382),
        ])
    load(
      9,
      [
        (.skid, 47, 44, 570, 473), (.glide, 635, 138, 611, 370),
        (.brake, 24, 728, 594, 414), (.plop, 688, 652, 506, 568),
      ])
    load(10, [(.asleep, 0, 0, 1060, 1484)])
    load(11, [(.loaf, 0, 0, 1672, 941)])
    load(12, [(.sly, 0, 0, 1060, 1484)])
  }

  // A penguin sits lower than the baby's dangling legs. Align its seat with
  // the actual ledge even when the headphones or the belly replace the feet.
  static func align(_ a: inout Look, height h: CGFloat, onLedge: Bool, bounds: CGRect) {
    switch a.pose {
    case .sitting, .swing, .kick:
      a.size = h * 0.91
      a.y += h * (a.pose == .kick ? 0.119 : 0.147)
    case .loaf:
      a.size = h * 0.59
      if onLedge { a.y += h * 0.207 }
    case .asleep: if onLedge { a.y += h * 0.152 }
    case .skid: a.size = h * 0.76
    case .glide: a.size = h * 0.572
    case .brake: a.size = h * 0.641
    case .pigLook, .pigChin, .pigCheek: a.size *= 0.932
    case .plop: a.size = h * 0.84
    default: break
    }
    if [.loaf, .skid, .glide, .brake].contains(a.pose) {
      let safe = min(h * 0.53, bounds.width / 2)
      a.x = min(bounds.maxX - safe, max(bounds.minX + safe, a.x))
    }
  }
}
