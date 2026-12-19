import AppKit

// A few reusable vector props, rasterized once at Retina scale.
// The twins reuse their owner's atlas, including its transparency masks.
private enum Props {
  static let puff = make { ctx in
    let lobes = [(33, 35, 20), (62, 34, 20), (50, 56, 25), (24, 54, 15), (74, 51, 14)]
    for (x, y, r) in lobes {
      let circle = CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r)
      ctx.setLineWidth(7)
      ctx.setStrokeColor(color(0x43816b))
      ctx.strokeEllipse(in: circle)
    }
    for (x, y, r) in lobes {
      ctx.setFillColor(color(0xa3d780))
      ctx.fillEllipse(in: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r))
    }
    for (x, y, r) in lobes {
      ctx.setFillColor(color(0xd3f5ac))
      ctx.fillEllipse(in: CGRect(x: x - r + 2, y: y - r + 8, width: 2 * r - 4, height: 2 * r - 8))
    }
    ctx.setFillColor(color(0xfaffdb))
    ctx.fillEllipse(in: CGRect(x: 32, y: 61, width: 15, height: 9))
    ctx.fillEllipse(in: CGRect(x: 19, y: 50, width: 7, height: 7))
    for (x, y, r) in [(16, 22, 6), (85, 77, 5)] {
      ctx.setFillColor(color(0xb1e38b))
      ctx.fillEllipse(in: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r))
      ctx.setLineWidth(3)
      ctx.strokeEllipse(in: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r))
    }
  }

  static let star = make { ctx in
    let path = CGMutablePath()
    for i in 0..<10 {
      let a = CGFloat(i) * .pi / 5
      let r: CGFloat = i.isMultiple(of: 2) ? 42 : 23
      let point = CGPoint(x: 48 + r * sin(a), y: 48 + r * cos(a))
      if i == 0 { path.move(to: point) } else { path.addLine(to: point) }
    }
    path.closeSubpath()
    ctx.setLineWidth(6)
    ctx.setLineJoin(.round)
    ctx.setStrokeColor(color(0xaa5d29))
    ctx.setFillColor(color(0xffcf49))
    ctx.addPath(path)
    ctx.drawPath(using: .fillStroke)
    ctx.setFillColor(color(0xfff4ba))
    ctx.fillEllipse(in: CGRect(x: 36, y: 52, width: 16, height: 9))
  }

  static let pointers = [0xff9eae, 0x87d9ff, 0xffce4c, 0x9fe4bb].map { fill in
    make { ctx in
      let points = [(18, 87), (81, 44), (54, 41), (68, 18), (53, 10), (39, 34), (19, 17)]
      let path = CGMutablePath()
      path.addLines(between: points.map { CGPoint(x: $0.0, y: $0.1) })
      path.closeSubpath()
      ctx.setLineJoin(.round)
      ctx.setLineWidth(12)
      ctx.setStrokeColor(color(0xffffff))
      ctx.addPath(path)
      ctx.strokePath()
      ctx.setStrokeColor(color(0x302739))
      ctx.setFillColor(color(fill))
      ctx.setLineWidth(6)
      ctx.addPath(path)
      ctx.drawPath(using: .fillStroke)
      for x in [27, 43] {
        ctx.setFillColor(color(0x302739))
        ctx.fillEllipse(in: CGRect(x: x, y: 48, width: 6, height: 9))
      }
      ctx.setFillColor(color(0xfff5df))
      ctx.fillEllipse(in: CGRect(x: 24, y: 65, width: 7, height: 7))
      ctx.setLineWidth(3)
      ctx.move(to: CGPoint(x: 34, y: 47))
      ctx.addQuadCurve(to: CGPoint(x: 42, y: 47), control: CGPoint(x: 38, y: 40))
      ctx.strokePath()
    }
  }

  // All accessories are small reusable textures, independent of Finder or screen contents.
  static let spinner = make { ctx in
    ctx.translateBy(x: 48, y: 48)
    ctx.setLineCap(.round)
    ctx.setLineWidth(10)
    for i in 0..<10 {
      ctx.setStrokeColor(
        color(
          [
            0xe95974, 0xff9650, 0xffca50, 0x8bc977, 0x5ec6bc, 0x66a8f9, 0x997ee4, 0xd17adb, 0xe870a6,
            0xfaa0a5,
          ][i]))
      ctx.move(to: CGPoint(x: 0, y: 23))
      ctx.addLine(to: CGPoint(x: 0, y: 38))
      ctx.strokePath()
      ctx.rotate(by: .pi / 5)
    }
  }

  private static func box(
    _ c: CGContext, _ rect: CGRect, _ radius: CGFloat, _ fill: Int, _ edge: Int? = nil
  ) {
    c.addPath(CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil))
    c.setFillColor(color(fill))
    if let edge {
      c.setStrokeColor(color(edge))
      c.setLineWidth(4)
      c.drawPath(using: .fillStroke)
    } else {
      c.fillPath()
    }
  }

  static let folders = (0...2).map { bites in
    make { c in
      box(c, CGRect(x: 6, y: 19, width: 40, height: 64), 7, 0x6aa8de, 0x28547e)
      box(c, CGRect(x: 6, y: 15, width: 84, height: 58), 7, 0x75baec, 0x28547e)
      box(c, CGRect(x: 11, y: 25, width: 74, height: 41), 4, 0xfffcee)
      box(c, CGRect(x: 4, y: 13, width: 88, height: 47), 6, 0x84d9ff, 0x28547e)
      box(c, CGRect(x: 9, y: 50, width: 76, height: 5), 2, 0xc4f1ff)
      // Little pink heart sticker.
      c.setFillColor(color(0xff6385))
      c.addLines(between: [CGPoint(x: 48, y: 22), CGPoint(x: 35, y: 36), CGPoint(x: 61, y: 36)])
      c.fillPath()
      for x in [35, 47] { c.fillEllipse(in: CGRect(x: x, y: 29, width: 14, height: 14)) }
      c.setBlendMode(.clear)
      for i in 0..<bites {
        for (x, y) in [(59, 72), (70, 63), (85, 61), (90, 46)] {
          c.fillEllipse(in: CGRect(x: x - 11 - i * 9, y: y - 11 - i * 6, width: 23, height: 23))
        }
      }
    }
  }
  static let sponge = make { c in
    box(c, CGRect(x: 5, y: 18, width: 86, height: 52), 13, 0x4ba6a2, 0x225f69)
    box(c, CGRect(x: 5, y: 29, width: 86, height: 49), 13, 0xffcf52, 0xb5672d)
    box(c, CGRect(x: 15, y: 66, width: 64, height: 6), 3, 0xffed92)
    c.setFillColor(color(0xe89438))
    for (x, y) in [(14, 45), (51, 37), (34, 54), (70, 50)] {
      c.fillEllipse(in: CGRect(x: x, y: y, width: 9, height: 8))
    }
    for (x, y, r) in [(7, 69, 10), (23, 80, 8), (77, 21, 10), (65, 13, 7)] {
      c.setFillColor(color(0xffffff))
      c.fillEllipse(in: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r))
      c.setFillColor(color(0x96e8fa))
      c.fillEllipse(in: CGRect(x: x - r + 2, y: y - r + 2, width: r, height: r))
    }
  }
  static let paw = make { c in
    for (x, y, w, h) in [
      (7, 43, 16, 22), (25, 62, 19, 25), (51, 62, 19, 25), (73, 43, 16, 22), (21, 10, 54, 40),
    ] {
      let rect = CGRect(x: x, y: y, width: w, height: h)
      c.setLineWidth(6)
      c.setStrokeColor(color(0xfff0d8))
      c.strokeEllipse(in: rect)
      c.setFillColor(color(0x90503f))
      c.fillEllipse(in: rect)
    }
  }
  static let poop = make { c in
    let shape = CGMutablePath()
    shape.move(to: CGPoint(x: 20, y: 10))
    shape.addCurve(
      to: CGPoint(x: 19, y: 42), control1: CGPoint(x: 0, y: 12), control2: CGPoint(x: 0, y: 37))
    shape.addCurve(
      to: CGPoint(x: 32, y: 64), control1: CGPoint(x: 11, y: 53), control2: CGPoint(x: 19, y: 63))
    shape.addQuadCurve(to: CGPoint(x: 41, y: 87), control: CGPoint(x: 25, y: 78))
    shape.addCurve(
      to: CGPoint(x: 67, y: 63), control1: CGPoint(x: 44, y: 73), control2: CGPoint(x: 72, y: 81))
    shape.addQuadCurve(to: CGPoint(x: 77, y: 42), control: CGPoint(x: 86, y: 57))
    shape.addCurve(
      to: CGPoint(x: 76, y: 10), control1: CGPoint(x: 96, y: 35), control2: CGPoint(x: 95, y: 12))
    shape.closeSubpath()
    c.setLineJoin(.round)
    c.addPath(shape)
    c.setLineWidth(10)
    c.setStrokeColor(color(0xffedcf))
    c.strokePath()
    c.addPath(shape)
    c.setLineWidth(4)
    c.setStrokeColor(color(0x512c24))
    c.setFillColor(color(0xac633a))
    c.drawPath(using: .fillStroke)
    box(c, CGRect(x: 29, y: 52, width: 26, height: 6), 3, 0xd78b52)
    box(c, CGRect(x: 38, y: 65, width: 13, height: 5), 2, 0xe79963)
    for x in [24, 58] {
      box(c, CGRect(x: x, y: 29, width: 13, height: 15), 6, 0x402025)
      c.setFillColor(color(0xffffff))
      c.fillEllipse(in: CGRect(x: x + 3, y: 36, width: 5, height: 5))
    }
    c.move(to: CGPoint(x: 40, y: 29))
    c.addQuadCurve(to: CGPoint(x: 55, y: 29), control: CGPoint(x: 47, y: 17))
    c.strokePath()
    for x in [14, 68] { box(c, CGRect(x: x, y: 23, width: 12, height: 5), 2, 0xff9984) }
  }

  static let tear = make { c in
    c.move(to: CGPoint(x: 48, y: 87))
    c.addCurve(to: CGPoint(x: 48, y: 8), control1: CGPoint(x: 37, y: 71), control2: CGPoint(x: -13, y: 11))
    c.addCurve(to: CGPoint(x: 48, y: 87), control1: CGPoint(x: 109, y: 11), control2: CGPoint(x: 59, y: 71))
    c.setFillColor(color(0x66cfff))
    c.setStrokeColor(color(0xe3ffff))
    c.setLineWidth(6)
    c.drawPath(using: .fillStroke)
    c.setFillColor(color(0xffffff))
    c.fillEllipse(in: CGRect(x: 32, y: 30, width: 12, height: 17))
  }

  static func color(_ hex: Int) -> CGColor {
    CGColor(
      red: CGFloat(hex >> 16) / 255, green: CGFloat(hex >> 8 & 255) / 255,
      blue: CGFloat(hex & 255) / 255, alpha: 1)
  }

  static func make(_ draw: (CGContext) -> Void) -> Sprite {
    let ctx = CGContext(
      data: nil, width: 96, height: 96, bitsPerComponent: 8, bytesPerRow: 384,
      space: CGColorSpaceCreateDeviceRGB(),
      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    draw(ctx)
    return Sprite(ctx.makeImage()!, CGRect(x: 0, y: 0, width: 96, height: 96), heightLimit: nil)
  }
}

extension Atlas {
  func propSprite(_ prop: StageProp) -> Sprite {
    switch prop.graphic {
    case .twin(let pose, let tile):
      return sprite(Look(pose: pose, x: 0, y: 0, size: prop.height, tile: tile))
    case .pointer(let i): return Props.pointers[i]
    case .star: return Props.star
    case .puff: return Props.puff
    case .folder(let bites): return Props.folders[bites]
    case .spinner: return Props.spinner
    case .sponge: return Props.sponge
    case .paw: return Props.paw
    case .poop: return Props.poop
    case .tear: return Props.tear
    }
  }
  func propRect(_ prop: StageProp) -> CGRect {
    let w = propSprite(prop).aspect * prop.height
    return CGRect(
      x: prop.center.x - w / 2, y: prop.center.y - prop.height / 2, width: w, height: prop.height)
  }
  func target(in look: Look, at p: CGPoint) -> Int? {
    // Folder and paw prints sit in front. A double can hide behind the body.
    let body = bodyRect(look)
    let overBody =
      body.contains(p)
      && sprite(look).contains(
        x: (p.x - body.minX) / body.width, y: (p.y - body.minY) / body.height, mirrored: look.flip)
    for prop in look.props.reversed() {
      guard let id = prop.target, !overBody || prop.graphic.foreground, prop.opacity > 0.1, prop.height > 0
      else { continue }
      let delta = CGPoint(x: p.x - prop.center.x, y: p.y - prop.center.y)
        .applying(CGAffineTransform(rotationAngle: -prop.angle))
      let sprite = propSprite(prop)
      if sprite.contains(
        x: 0.5 + delta.x / (sprite.aspect * prop.height),
        y: 0.5 + delta.y / prop.height, mirrored: prop.flip)
      {
        return id
      }
    }
    return nil
  }
}
