import AVFoundation
import AppKit

// A synthetic desktop, driven by the same motion and pose logic as the app.
// It never records display contents.
@main struct Preview {
  static func main() throws {
    let width = 960
    let height = 600
    let frame = CGRect(x: 0, y: 0, width: width, height: height)
    let atlas = Atlas(URL(fileURLWithPath: "../造型素材", isDirectory: true))
    let pet = Pet(bounds: frame, size: 171)
    pet.point.x = 88
    let url = URL(fileURLWithPath: CommandLine.arguments[1])
    let writer = try AVAssetWriter(outputURL: url, fileType: .mp4)
    let input = AVAssetWriterInput(
      mediaType: .video,
      outputSettings: [
        AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: width, AVVideoHeightKey: height,
        AVVideoCompressionPropertiesKey: [
          AVVideoAverageBitRateKey: 4_600_000, AVVideoMaxKeyFrameIntervalKey: 60,
        ],
      ])
    let adapter = AVAssetWriterInputPixelBufferAdaptor(
      assetWriterInput: input,
      sourcePixelBufferAttributes: [
        kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
        kCVPixelBufferWidthKey as String: width, kCVPixelBufferHeightKey as String: height,
      ])
    writer.add(input)
    guard writer.startWriting() else { throw writer.error! }
    writer.startSession(atSourceTime: .zero)
    let space = CGColorSpaceCreateDeviceRGB()
    func c(_ hex: Int, _ a: CGFloat = 1) -> CGColor {
      CGColor(
        red: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255,
        blue: CGFloat(hex & 255) / 255, alpha: a)
    }
    let sky = CGGradient(
      colorsSpace: space, colors: [c(0x93bfe7), c(0xd8ebfa), c(0xffe3dc)] as CFArray,
      locations: [0, 0.64, 1])!
    func ease(_ f: Double) -> Double {
      let p = max(0, min(1, f))
      return p * p * (3 - 2 * p)
    }
    for i in 0..<1392 {
      while !input.isReadyForMoreMediaData {
        if let err = writer.error { throw err }
        Thread.sleep(forTimeInterval: 0.003)
      }
      try autoreleasepool {
        var px: CVPixelBuffer?
        CVPixelBufferPoolCreatePixelBuffer(nil, adapter.pixelBufferPool!, &px)
        let buffer = px!
        CVPixelBufferLockBaseAddress(buffer, [])
        let ctx = CGContext(
          data: CVPixelBufferGetBaseAddress(buffer)!, width: width, height: height,
          bitsPerComponent: 8, bytesPerRow: CVPixelBufferGetBytesPerRow(buffer), space: space,
          bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue
            | CGBitmapInfo.byteOrder32Little.rawValue)!
        ctx.drawLinearGradient(
          sky, start: CGPoint(x: 260, y: 600), end: CGPoint(x: 460, y: 0),
          options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        let t = Double(i) / 60
        let f = ease((t - 3.8) / 1.35)
        let box = CGRect(
          x: 317 + 90 * f, y: 89 + 74 * f - 440 * ease((t - 5.8) / 0.45), width: 413, height: 207)
        let window = Ledge(id: 1, box: box)
        if i == 24 { pet.climb(pet.bestRoute([window])!) }
        if i == 348 { pet.updateWindows([]) } else if i < 348 { pet.updateWindows([window]) }
        if i == 438 { pet.perform(.steal) }
        if i == 756 { pet.perform(.pig) }
        if i == 1098 { pet.perform(.phone) }
        pet.tick(1.0 / 60)
        let a = pet.look
        let sprite = atlas[a.pose]
        let rect = CGRect(
          x: a.x - a.size * sprite.aspect / 2, y: a.y, width: a.size * sprite.aspect, height: a.size
        )
        func dot(_ p: CGPoint, _ radius: CGFloat, _ color: CGColor) {
          ctx.setFillColor(color)
          ctx.fillEllipse(
            in: CGRect(x: p.x - radius, y: p.y - radius, width: radius * 2, height: radius * 2))
        }
        if box.maxY > 0 {
          ctx.saveGState()
          ctx.setShadow(offset: CGSize(width: 0, height: -11), blur: 35, color: c(0x2b4060, 0.17))
          ctx.setFillColor(c(0xffffff, 0.88))
          ctx.addPath(CGPath(roundedRect: box, cornerWidth: 17, cornerHeight: 17, transform: nil))
          ctx.fillPath()
          ctx.restoreGState()
          for (j, color) in [0xf47b73, 0xf5c357, 0x71cf82].enumerated() {
            dot(CGPoint(x: box.minX + 20 + Double(j) * 19, y: box.maxY - 20), 5.6, c(color))
          }
          ctx.setFillColor(c(0x728294, 0.15))
          ctx.fill(CGRect(x: box.minX, y: box.maxY - 39, width: box.width, height: 1))
          let center = CGPoint(x: box.midX, y: box.midY - 19)
          ctx.interpolationQuality = .high
          ctx.draw(
            atlas.snout, in: CGRect(x: center.x - 35, y: center.y - 22, width: 70, height: 45))
        }
        if a.pose != .peek && pet.point.y < 55 {
          ctx.saveGState()
          ctx.translateBy(x: a.x, y: 3)
          ctx.scaleBy(x: 1, y: 0.15)
          let shadow = CGGradient(
            colorsSpace: space, colors: [c(0x57435b, 0.2), c(0x57435b, 0)] as CFArray,
            locations: [0, 1])!
          ctx.drawRadialGradient(
            shadow, startCenter: .zero, startRadius: 0, endCenter: .zero, endRadius: 72, options: []
          )
          ctx.restoreGState()
        }
        ctx.saveGState()
        if a.flip {
          ctx.translateBy(x: 2 * a.x, y: 0)
          ctx.scaleBy(x: -1, y: 1)
        }
        ctx.interpolationQuality = .high
        ctx.draw(sprite.bitmap, in: rect)
        ctx.restoreGState()
        if t > 6.45 && t < 8.37 {
          let k = ease((t - 6.45) / 1.6)
          let end = ease((t - 8.05) / 0.45)
          ctx.saveGState()
          ctx.translateBy(x: 835 - 266 * k - 80 * end, y: 373 - 215 * k - 85 * end)
          let arrow = CGMutablePath()
          arrow.addLines(between: [
            CGPoint(x: 0, y: 0), CGPoint(x: 0, y: -34), CGPoint(x: 8, y: -26),
            CGPoint(x: 14, y: -39), CGPoint(x: 21, y: -36), CGPoint(x: 15, y: -23),
            CGPoint(x: 26, y: -23),
          ])
          arrow.closeSubpath()
          ctx.setLineJoin(.round)
          ctx.setStrokeColor(c(0xffffff))
          ctx.setLineWidth(2)
          ctx.setFillColor(c(0x151515))
          ctx.addPath(arrow)
          ctx.drawPath(using: .fillStroke)
          ctx.restoreGState()
        }
        CVPixelBufferUnlockBaseAddress(buffer, [])
        if !adapter.append(
          buffer, withPresentationTime: CMTime(value: CMTimeValue(i), timescale: 60))
        {
          throw writer.error!
        }
      }
    }
    input.markAsFinished()
    let done = DispatchSemaphore(value: 0)
    writer.finishWriting { done.signal() }
    done.wait()
    if let err = writer.error { throw err }
    print("Preview rendered to", url.path)
  }
}
