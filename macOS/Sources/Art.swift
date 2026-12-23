import AppKit
import ImageIO

struct Sprite {
  let bitmap: CGImage
  let w: Int
  let h: Int
  let alpha: [UInt8]
  let aspect: CGFloat
  var byteCount: Int { bitmap.bytesPerRow * h + alpha.count }

  struct ClimbFrame {
    let angle, edge, top, bob, headShift, nod: CGFloat
    init(_ angle: CGFloat, _ edge: CGFloat, _ top: CGFloat, _ bob: CGFloat,
         _ headShift: CGFloat, _ nod: CGFloat) {
      self.angle = angle
      self.edge = edge
      self.top = top
      self.bob = bob
      self.headShift = headShift
      self.nod = nod
    }
    static let poses: [Pose] = [.climb1, .climb2, .climb3, .climb4, .climb5, .climb6, .climb7, .climb8]
    static let offsets: [Pose: ClimbFrame] = [
      .climb1: .init(0.133, 354.9, -16.9,  3,  0, 0.066),
      .climb2: .init(0.156, 353.4, -21.5,  1, -1, 0.070),
      .climb3: .init(0.165, 354.4, -23.6, -3,  0, 0.086),
      .climb4: .init(0.181, 357.7, -26.7,  0,  1, 0.095),
      .climb5: .init(0.181, 357.0, -25.9,  3,  2, 0.096),
      .climb6: .init(0.195, 358.8, -28.7,  1,  1, 0.083),
      .climb7: .init(0.202, 362.5, -30.3, -3,  0, 0.072),
      .climb8: .init(0.195, 360.6, -28.6,  0, -1, 0.065),
    ]

    func draw(in ctx: CGContext, body: CGImage, walk: CGImage) {
      // Scale the entire pose around the supporting toe, retaining the GIF's grip.
      let bodyScale: CGFloat = 0.805
      ctx.saveGState()
      ctx.translateBy(x: 304, y: 9)
      ctx.scaleBy(x: bodyScale, y: bodyScale)
      ctx.translateBy(x: -edge, y: 494 + top - bob)
      ctx.rotate(by: angle)
      ctx.scaleBy(x: 1.03, y: 1.03)
      ctx.draw(body, in: CGRect(x: 0, y: -512, width: 384, height: 512))
      ctx.restoreGState()

      // Trace the jaw on stride 2 in the original walk sheet's top-left coordinates.
      ctx.saveGState()
      ctx.translateBy(x: 181 + headShift, y: 221 - bob * bodyScale)
      ctx.rotate(by: nod)
      ctx.scaleBy(x: 1, y: -1)
      ctx.translateBy(x: -566, y: -291)
      ctx.beginPath()
      ctx.move(to: CGPoint(x: 390, y: 0))
      ctx.addLine(to: CGPoint(x: 702, y: 0))
      ctx.addLine(to: CGPoint(x: 702, y: 291))
      ctx.addLine(to: CGPoint(x: 592, y: 290))
      ctx.addCurve(to: CGPoint(x: 505, y: 278), control1: CGPoint(x: 563, y: 296),
                   control2: CGPoint(x: 522, y: 287))
      ctx.addLine(to: CGPoint(x: 390, y: 276))
      ctx.closePath()
      ctx.clip()
      ctx.translateBy(x: 0, y: CGFloat(walk.height))
      ctx.scaleBy(x: 1, y: -1)
      ctx.draw(walk, in: CGRect(x: 0, y: 0, width: walk.width, height: walk.height))
      ctx.restoreGState()
    }
  }

  init(_ sheet: CGImage, _ rect: CGRect, heightLimit: Int?, climb: ClimbFrame? = nil,
       walk: CGImage? = nil) {
    let part = sheet.cropping(to: rect)!
    aspect = climb == nil ? CGFloat(part.width) / CGFloat(part.height) : 320.0 / 512
    h = min(part.height, heightLimit ?? part.height)
    w = max(1, Int((CGFloat(h) * aspect).rounded()))
    let space = CGColorSpaceCreateDeviceRGB()
    let context = CGContext(
      data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
      space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    context.interpolationQuality = .high
    if let climb, let walk {
      let scale = CGFloat(h) / 512
      context.scaleBy(x: scale, y: scale)
      climb.draw(in: context, body: part, walk: walk)
    } else {
      context.draw(part, in: CGRect(x: 0, y: 0, width: w, height: h))
    }
    let bytes = context.data!.assumingMemoryBound(to: UInt8.self)
    // Low-opacity matte left by the sprite generator must not form a visible rectangle.
    var hits = [UInt8](repeating: 0, count: (w * h + 7) / 8)
    for pixel in 0..<(w * h) {
      let i = pixel * 4
      if bytes[i + 3] <= 21 {
        bytes[i] = 0
        bytes[i + 1] = 0
        bytes[i + 2] = 0
        bytes[i + 3] = 0
      } else if bytes[i + 3] > 50 {
        hits[pixel >> 3] |= 1 << (pixel & 7)
      }
    }
    bitmap = context.makeImage()!
    alpha = hits
  }
  func contains(x: CGFloat, y: CGFloat, mirrored: Bool) -> Bool {
    guard x >= 0, x < 1, y >= 0, y < 1 else { return false }
    let col = min(w - 1, Int(x * CGFloat(w)))
    let row = h - 1 - min(h - 1, Int(y * CGFloat(h)))
    let pixel = row * w + (mirrored ? w - 1 - col : col)
    return alpha[pixel >> 3] & (1 << (pixel & 7)) != 0
  }
}
final class Atlas {
  let badge: CGImage
  private(set) var package: PetPackage?
  private var tiles = [Int: Sprite]()

  init(package: PetPackage, pixelHeight: Int) {
    self.package = package
    self.pixelHeight = pixelHeight
    let n = package.manifest.clips["idle"]!.frames[0]
    let tile = Sprite(package.sheet(), package.rect(n), heightLimit: 64).bitmap
    let side = max(tile.width, tile.height)
    let ctx = CGContext(data: nil, width: side, height: side, bitsPerComponent: 8,
      bytesPerRow: side * 4, space: CGColorSpaceCreateDeviceRGB(),
      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.draw(tile, in: CGRect(x: (side - tile.width)/2, y: (side - tile.height)/2,
      width: tile.width, height: tile.height))
    badge = ctx.makeImage()!
  }

  func sprite(_ look: Look) -> Sprite {
    guard let package, let tile = look.tile else { return self[look.pose] }
    if let sprite = tiles[tile] { return sprite }
    // Decode once per resize. The format limits the entire grid to 3 MP,
    // including unused cells, so all cropped bitmaps and masks fit in 14 MiB.
    autoreleasepool {
      let sheet = package.sheet()
      for id in Set(package.manifest.clips.values.flatMap { $0.frames }) {
        let item = Sprite(sheet, package.rect(id), heightLimit: pixelHeight)
        tiles[id] = item
        cachedBytes += item.byteCount
      }
    }
    return tiles[tile]!
  }
  func icon(width: CGFloat) -> NSImage {
    NSImage(
      cgImage: badge,
      size: NSSize(width: width, height: width * CGFloat(badge.height) / CGFloat(badge.width)))
  }
  // Decode related poses together so a step or blink never reloads the same PNG.
  private struct Sheet {
    let file: URL
    let tiles: [(Pose, CGRect)]
  }
  private var sheets = [Int: Sheet]()
  private var source = [Pose: Int]()
  private var sprites = [Pose: Sprite]()
  private var recency: [Int] = []
  static let capacity = 14 * 1024 * 1024
  private(set) var cachedBytes = 0
  private(set) var pixelHeight: Int?

  func resize(to pixels: Int) {
    guard pixels != pixelHeight else { return }
    clear()
    pixelHeight = pixels
  }

  func clear() {
    tiles.removeAll()
    sprites.removeAll()
    recency.removeAll()
    cachedBytes = 0
  }

  private func limit(for pose: Pose) -> Int? {
    guard let pixelHeight else { return nil }  // Full detail for the offline video renderer.
    let factor: Double
    switch pose {
    case .peek: factor = 1.92
    case .pigLook, .pigChin, .pigCheek, .pig: factor = 1.16
    case .looseShoe: factor = 0.14
    case .kick: factor = 1.01
    default: factor = 1
    }
    return max(1, Int(ceil(Double(pixelHeight) * factor)))
  }

  subscript(_ pose: Pose) -> Sprite {
    let id = source[pose]!
    if recency.last != id {
      recency.removeAll { $0 == id }
      recency.append(id)
    }
    if let sprite = sprites[pose] { return sprite }
    let sheet = sheets[id]!
    autoreleasepool {
      let image = CGImageSourceCreateImageAtIndex(
        CGImageSourceCreateWithURL(sheet.file as CFURL, nil)!, 0, nil)!
      // Composite once per scale, before generating the shared hit mask.
      let walk: CGImage? = id == source[.climb1]
        ? CGImageSourceCreateImageAtIndex(
            CGImageSourceCreateWithURL(sheets[source[.stride2]!]!.file as CFURL, nil)!, 0, nil)!
        : nil
      for (key, rect) in sheet.tiles {
        let sprite = Sprite(
          image, rect, heightLimit: limit(for: key), climb: Sprite.ClimbFrame.offsets[key], walk: walk)
        sprites[key] = sprite
        cachedBytes += sprite.byteCount
      }
    }
    while pixelHeight != nil && cachedBytes > Self.capacity && recency.count > 1 {
      let oldest = recency.removeFirst()
      for (key, _) in sheets[oldest]!.tiles {
        if let item = sprites.removeValue(forKey: key) { cachedBytes -= item.byteCount }
      }
    }
    return sprites[pose]!
  }

  init(_ dir: URL, pixelHeight: Int? = nil, kind: PetKind = .baby) {
    self.pixelHeight = pixelHeight
    let files = try! FileManager.default.contentsOfDirectory(
      at: dir, includingPropertiesForKeys: nil)
    if kind == .penguin {
      badge = Penguin.icon(in: dir)
    } else {
      let iconURL = files.first { $0.lastPathComponent.hasPrefix("13-") }!
      badge = CGImageSourceCreateThumbnailAtIndex(
        CGImageSourceCreateWithURL(iconURL as CFURL, nil)!, 0,
        [
          kCGImageSourceCreateThumbnailFromImageAlways: true,
          kCGImageSourceThumbnailMaxPixelSize: 256,
        ] as CFDictionary)!
    }
    func load(_ n: Int, _ tiles: [(Pose, Int, Int, Int, Int)]) {
      let file =
        kind == .penguin
        ? dir.appendingPathComponent("\(n).png")
        : files.first { $0.lastPathComponent.hasPrefix(String(format: "%02d-", n)) }!
      sheets[n] = Sheet(
        file: file,
        tiles: tiles.map { pose, x, y, w, h in
          assert(source[pose] == nil)
          source[pose] = n
          return (pose, CGRect(x: x, y: y, width: w, height: h))
        })
    }
    switch kind {
    case .imported: preconditionFailure("Use init(package:pixelHeight:)")
    case .penguin: Penguin.sheets(load)
    case .baby: Self.babySheets(load)
    }
    assert(Set(source.keys) == Set(kind.poses))
  }
  private static func babySheets(_ load: (Int, [(Pose, Int, Int, Int, Int)]) -> Void) {
    load(2, [(.thief, 170, 3, 443, 775), (.phone, 699, 3, 526, 775)])
    load(3, [(.peek, 0, 0, 1254, 1254)])
    load(4, [(.hiding, 177, 2, 808, 1252)])
    load(6, [(.sitting, 994, 1, 421, 759)])
    load(
      7,
      [
        (.crouch, 1034, 69, 450, 707),
        (.asleep, 1513, 48, 484, 730),
      ])

    // Each crop is registered to the face centre, with a small margin below the soles.
    load(
      8,
      [
        (.pigLook, 66, 2, 420, 768), (.pigChin, 556, 2, 420, 768),
        (.pigCheek, 1048, 2, 420, 768), (.pig, 1540, 2, 420, 768),
      ])
    let gait: [Pose] = [
      .stride1, .stride2, .stride3, .stride4, .stride5, .stride6, .stride7, .stride8,
    ]
    let centres = [185, 549, 913, 1278]
    load(
      9,
      gait.enumerated().map { i, pose in
        (pose, centres[i % 4] - 161, i < 4 ? 7 : 548, 322, 505)
      })
    load(
      10,
      [
        (.stretch, 1091, 7, 330, 522),
        (.mantle, 28, 551, 330, 463), (.turn, 383, 551, 306, 445), (.swing, 753, 551, 306, 466),
        (.kick, 1122, 551, 306, 526),
      ])
    load(
      11,
      [
        (.dash1, 22, 0, 324, 502), (.dash2, 363, 0, 324, 502), (.dash3, 724, 0, 324, 502),
        (.stash, 1120, 38, 294, 464),
        (.slipper, 34, 508, 304, 558), (.inspect, 396, 508, 304, 558),
        (.speak, 756, 508, 304, 558), (.answer, 1124, 508, 304, 558),
      ])
    load(19, Sprite.ClimbFrame.poses.enumerated().map { index, pose in
      (pose, index % 4 * 384, index / 4 * 512, 384, 512)
    })
    load(12, [(.brace, 741, 544, 342, 514), (.knees, 1119, 558, 300, 501)])
    // Register the soles together. Keep all the face poses at the same scale.
    load(
      14,
      [
        (.calm, 60, 6, 272, 496), (.lid, 444, 6, 272, 496), (.blink, 828, 6, 272, 496),
        (.glance, 1212, 6, 272, 496),
        (.smirk, 60, 519, 272, 496), (.grin, 444, 519, 272, 496), (.pout, 828, 519, 272, 496),
        (.glare, 1212, 519, 272, 496),
      ])
    load(
      15,
      [
        (.plop, 10, 6, 368, 496), (.sock, 394, 6, 368, 496), (.unsure, 778, 6, 368, 496),
        (.misty, 1162, 6, 368, 496),
        (.sob, 10, 519, 368, 496), (.wail, 394, 519, 368, 496), (.rub, 778, 519, 368, 496),
        (.peekEye, 1162, 519, 368, 496),
      ])
    load(
      16,
      [
        (.rubHigh, 15, 24, 364, 480), (.wipe, 399, 24, 364, 480), (.relief, 783, 24, 364, 480),
        (.reachFoot, 1167, 24, 364, 480),
        (.shoeOn, 10, 529, 368, 486), (.pushUp, 394, 543, 362, 470), (.bow, 815, 509, 288, 497),
        (.looseShoe, 1157, 642, 337, 293),
      ])
    load(
      17,
      [
        (.hand, 62, 9, 272, 496), (.lip, 446, 9, 272, 496), (.nose, 828, 9, 272, 496),
        (.caught, 1208, 9, 272, 496),
        (.cheeks, 62, 522, 272, 496), (.cover, 444, 522, 272, 496), (.spy, 824, 522, 272, 496),
        (.tongue, 1167, 522, 360, 496),
      ])
    load(
      18,
      [
        (.surprised, 54, 8, 300, 496), (.dangle, 399, 6, 362, 496), (.airborne, 794, 9, 330, 443),
        (.impact, 1176, 80, 342, 414),
        (.twitch, 61, 516, 280, 502), (.inhale, 427, 516, 300, 502), (.achoo, 817, 516, 280, 502),
        (.sniff, 1197, 516, 280, 502),
      ])
  }
}

final class PetPanel: NSPanel {
  override var canBecomeKey: Bool { false }
  override var canBecomeMain: Bool { false }
}

final class PetView: NSView {
  var atlas: Atlas!
  var down: ((CGPoint) -> Void)?
  var drag: ((CGPoint) -> Void)?
  var up: ((CGPoint) -> Void)?
  var context: (() -> NSMenu)?
  private var look: Look?
  override var isOpaque: Bool { false }
  override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
  override func mouseDown(with event: NSEvent) { down?(NSEvent.mouseLocation) }
  override func mouseDragged(with event: NSEvent) { drag?(NSEvent.mouseLocation) }
  override func mouseUp(with event: NSEvent) { up?(NSEvent.mouseLocation) }
  override func rightMouseDown(with event: NSEvent) {
    guard let menu = context?() else { return }
    NSMenu.popUpContextMenu(menu, with: event, for: self)
  }
  func target(at p: CGPoint) -> Int? {
    guard let look, !look.props.isEmpty else { return nil }
    return atlas.target(in: look, at: p)
  }
  func containsScreenPoint(_ p: CGPoint) -> Bool {
    guard let window, let look, window.frame.contains(p) else { return false }
    let body = atlas.bodyRect(look)
    if atlas.sprite(look).contains(
      x: (p.x - body.minX) / body.width, y: (p.y - body.minY) / body.height,
      mirrored: look.flip)
    {
      return true
    }
    if target(at: p) != nil { return true }
    guard let shoe = look.shoe else { return false }
    let delta = CGPoint(x: p.x - shoe.center.x, y: p.y - shoe.center.y)
      .applying(CGAffineTransform(rotationAngle: -shoe.angle))
    let sprite = atlas[.looseShoe]
    return sprite.contains(
      x: 0.5 + delta.x / (shoe.height * sprite.aspect),
      y: 0.5 + delta.y / shoe.height, mirrored: look.flip)
  }
  // Keep the panel still while the pet moves inside it. Core Animation can move
  // the existing textures without asking AppKit to redraw or resize the window.
  private var propLayers = [CALayer]()
  private var frontLayers = [CALayer]()
  private let bodyLayer = CALayer()
  private let shoeLayer = CALayer()
  override init(frame frameRect: NSRect) {
    super.init(frame: frameRect)
    let root = CALayer()
    root.masksToBounds = true
    root.addSublayer(bodyLayer)
    root.addSublayer(shoeLayer)
    layer = root
    wantsLayer = true
  }
  required init?(coder: NSCoder) { fatalError() }

  func releasePose() {
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    for layer in propLayers { layer.contents = nil }
    for layer in frontLayers { layer.contents = nil }
    bodyLayer.contents = nil
    shoeLayer.contents = nil
    look = nil
    CATransaction.commit()
  }

  private func place(
    _ layer: CALayer, sprite: Sprite, rect: CGRect, origin: CGPoint, flip: Bool, angle: CGFloat = 0
  ) {
    layer.contents = sprite.bitmap
    layer.bounds = CGRect(origin: .zero, size: rect.size)
    layer.position = CGPoint(x: rect.midX - origin.x, y: rect.midY - origin.y)
    layer.setAffineTransform(
      CGAffineTransform(rotationAngle: angle).scaledBy(x: flip ? -1 : 1, y: 1))
  }

  func paint(_ next: Look, bounds: CGRect, height: CGFloat) {
    guard let window else { return }
    var adjusted = next
    adjusted.x = next.x.rounded()
    adjusted.y = next.y.rounded()
    let frame = window.frame
    if look == adjusted && frame.minY >= bounds.minY { return }
    let body = atlas.bodyRect(adjusted)
    var visible = adjusted.stage ?? body
    if let shoe = adjusted.shoe {
      let radius = ceil(hypot(atlas[.looseShoe].aspect, 1) * shoe.height / 2)
      visible = visible.union(
        CGRect(
          x: shoe.center.x - radius, y: shoe.center.y - radius,
          width: 2 * radius, height: 2 * radius))
    }
    let width = ceil(max(height * 1.56, visible.width + 2))
    let panelHeight = ceil(max(height * 1.40, visible.height + 2))
    // A close-up slides behind the bottom of the desktop. Clip it in the
    // same panel for the entire slide rather than resizing once per frame.
    let floor = bounds.minY
    let bottom = max(floor, visible.minY)
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    defer { CATransaction.commit() }
    if frame.width != width || frame.height != panelHeight || frame.minY < floor
      || visible.minX < frame.minX || visible.maxX > frame.maxX
      || bottom < frame.minY || visible.maxY > frame.maxY
    {
      let x = (visible.midX - width / 2).rounded()
      let y = max(floor, (visible.midY - panelHeight / 2).rounded(.down))
      let rect = CGRect(x: x, y: y, width: width, height: panelHeight)
      if rect.size == frame.size {
        window.setFrameOrigin(rect.origin)
      } else {
        window.setFrame(rect, display: false)
      }
    }
    let origin = window.frame.origin
    func paintProps(front: Bool, layers: inout [CALayer]) {
      var index = 0
      for prop in adjusted.props where prop.graphic.foreground == front {
        if index == layers.count {
          let extra = CALayer()
          layer?.insertSublayer(extra, below: front ? shoeLayer : bodyLayer)
          layers.append(extra)
        }
        let extra = layers[index]
        extra.opacity = Float(prop.opacity)
        place(
          extra, sprite: atlas.propSprite(prop), rect: atlas.propRect(prop), origin: origin,
          flip: prop.flip, angle: prop.angle)
        index += 1
      }
      for layer in layers.dropFirst(index) { layer.contents = nil }
    }
    paintProps(front: false, layers: &propLayers)
    paintProps(front: true, layers: &frontLayers)
    place(bodyLayer, sprite: atlas.sprite(adjusted), rect: body, origin: origin, flip: adjusted.flip)
    if let shoe = adjusted.shoe {
      let sprite = atlas[.looseShoe]
      let size = CGSize(width: sprite.aspect * shoe.height, height: shoe.height)
      let rect = CGRect(
        x: shoe.center.x - size.width / 2, y: shoe.center.y - size.height / 2,
        width: size.width, height: size.height)
      place(
        shoeLayer, sprite: sprite, rect: rect, origin: origin, flip: adjusted.flip,
        angle: shoe.angle)
    } else if look?.shoe != nil {
      shoeLayer.contents = nil
    }
    look = adjusted
  }
}

extension Atlas {
  func bodyRect(_ look: Look) -> CGRect {
    let width = look.size * sprite(look).aspect
    return CGRect(x: look.x - width / 2, y: look.y, width: width, height: look.size)
  }
  // Desktop and video rendering share the same coordinates and rotation pivot.
  func paint(_ look: Look, in ctx: CGContext) {
    func layer(_ image: Sprite, _ rect: CGRect, angle: CGFloat = 0, flip: Bool? = nil, alpha: CGFloat = 1) {
      ctx.saveGState()
      ctx.interpolationQuality = .high
      ctx.translateBy(x: rect.midX, y: rect.midY)
      ctx.rotate(by: angle)
      ctx.setAlpha(alpha)
      if flip ?? look.flip { ctx.scaleBy(x: -1, y: 1) }
      ctx.draw(
        image.bitmap,
        in: CGRect(x: -rect.width / 2, y: -rect.height / 2, width: rect.width, height: rect.height))
      ctx.restoreGState()
    }
    func props(front: Bool) {
      for prop in look.props where prop.graphic.foreground == front {
        layer(propSprite(prop), propRect(prop), angle: prop.angle, flip: prop.flip, alpha: prop.opacity)
      }
    }
    props(front: false)
    layer(sprite(look), bodyRect(look))
    props(front: true)
    if let shoe = look.shoe {
      let w = shoe.height * self[.looseShoe].aspect
      layer(
        self[.looseShoe],
        CGRect(
          x: shoe.center.x - w / 2, y: shoe.center.y - shoe.height / 2, width: w,
          height: shoe.height), angle: shoe.angle)
    }
  }
}
