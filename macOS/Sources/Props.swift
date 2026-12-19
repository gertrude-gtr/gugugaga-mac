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
    }
  }
  func propRect(_ prop: StageProp) -> CGRect {
    let w = propSprite(prop).aspect * prop.height
    return CGRect(
      x: prop.center.x - w / 2, y: prop.center.y - prop.height / 2, width: w, height: prop.height)
  }
  func target(in look: Look, at p: CGPoint) -> Int? {
    // Frontmost opaque body pixels cover any decoy behind them.
    let body = bodyRect(look)
    if body.contains(p),
      sprite(look).contains(
        x: (p.x - body.minX) / body.width,
        y: (p.y - body.minY) / body.height, mirrored: look.flip)
    {
      return nil
    }
    for prop in look.props.reversed() {
      guard let id = prop.target, prop.opacity > 0.1, prop.height > 0 else { continue }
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
