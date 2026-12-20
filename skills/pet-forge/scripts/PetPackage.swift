// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Required Notice: gugugaga-mac (https://github.com/gertrude-gtr/gugugaga-mac)
import AVFAudio
import CoreGraphics
// Shared by the packer and the macOS host. A .pet contains only data.
// No paths, archive extraction, dynamic classes or executable behavior.
import Foundation
import ImageIO

struct PackError: LocalizedError {
  let message: String
  init(_ message: String) { self.message = message }
  var errorDescription: String? { message }
}

struct PetClip: Codable {
  let title: String?
  let frames: [Int]  // 1-based in row-major order
  let ms: [Int]
  var seconds: Double { Double(ms.reduce(0, +)) / 1000 }

  func frame(at seconds: Double, loop: Bool) -> Int {
    let elapsed = max(0, seconds) * 1000
    let time = loop ? elapsed.truncatingRemainder(dividingBy: Double(ms.reduce(0, +))) : elapsed
    var end = 0
    for (frame, delay) in zip(frames, ms) {
      end += delay
      if time < Double(end) { return frame }
    }
    return frames[frames.count - 1]
  }
}

struct PetManifest: Codable {
  struct Traits: Codable {
    let affection, curiosity, caution, drowsiness: Double
  }
  let traits: Traits?
  let version: Int
  let id, name, author, license: String
  let columns, rows: Int
  let groundInset: Int  // pixels from the bottom of a tile to the resting feet
  let mirror: Bool
  let clips: [String: PetClip]
  // Derived exclusively from the validated PNG, never supplied by the file.
  fileprivate(set) var aspect: CGFloat = 1
  fileprivate(set) var footOffset: CGFloat = 0
  enum CodingKeys: String, CodingKey {
    case version, id, name, author, license, columns, rows, groundInset, mirror, clips, traits
  }

  static let actions = ["tap", "doubleTap", "pat", "tease", "greet"]
  static let states = ["idle", "walk", "climb", "sit", "carry", "fall", "land", "sleep"]

  static func validID(_ id: String) -> Bool {
    (1...64).contains(id.utf8.count)
      && id.range(
        of: #"\A[a-z][a-z0-9-]*(?:\.[a-z0-9][a-z0-9-]*)*\z"#,
        options: .regularExpression) != nil
  }

  func validate() throws {
    func valid(_ s: String, _ max: Int) -> Bool {
      !s.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        && s.unicodeScalars.count <= max
        && s.rangeOfCharacter(from: CharacterSet.controlCharacters.union(.newlines)) == nil
    }
    guard version == 1 else { throw PackError("无法打开角色包版本 \(version)，当前支持版本 1。") }
    if let t = traits,
      ![t.affection, t.curiosity, t.caution, t.drowsiness].allSatisfy({ (0...1).contains($0) })
    {
      throw PackError("性格参数应在 0 到 1 之间。")
    }
    guard Self.validID(id), valid(name, 32), valid(author, 64), valid(license, 256) else {
      throw PackError("请核对角色 ID、名称、作者和素材授权说明。")
    }
    guard (1...64).contains(columns), (1...64).contains(rows), columns * rows <= 64,
      clips["idle"] != nil, clips["tap"] != nil
    else {
      throw PackError("角色需要 idle 和 tap，图集须有 1 到 64 格。")
    }
    for (key, clip) in clips {
      guard Self.states.contains(key) || Self.actions.contains(key),
        (1...128).contains(clip.frames.count), clip.frames.count == clip.ms.count,
        clip.frames.allSatisfy({ (1...columns * rows).contains($0) }),
        clip.ms.allSatisfy({ (20...10000).contains($0) }), clip.seconds <= 60,
        clip.title.map({ valid($0, 32) }) ?? true
      else {
        throw PackError("请核对动作名称、帧号及逐帧时长。帧号从 1 开始，每帧 20 到 10000 毫秒。")
      }
    }
  }
}

struct PetPackage {
  let manifest: PetManifest
  let png: Data
  let voice: Data?
  let tileWidth, tileHeight: Int
  private struct Envelope: Codable {
    let manifest: PetManifest
    let png: Data
    let voice: Data?
  }
  static let maxBytes = 8 * 1024 * 1024

  static func read(_ url: URL, limit: Int = maxBytes) throws -> Data {
    let info = try url.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey])
    guard info.isRegularFile == true, info.isSymbolicLink != true,
      let bytes = info.fileSize, (1...limit).contains(bytes)
    else { throw PackError("请选择非空的普通文件，角色包最大 8 MiB。") }
    let file = try FileHandle(forReadingFrom: url)
    defer { try? file.close() }
    guard let data = try file.read(upToCount: limit + 1), data.count == bytes else {
      throw PackError("文件不完整，请重新选取。")
    }
    return data
  }

  init(contentsOf file: URL) throws {
    let data = try Self.read(file)
    guard let envelope = try? JSONDecoder().decode(Envelope.self, from: data) else {
      throw PackError("这不是有效的 PetForge 角色包，文件可能已损坏。")
    }
    try self.init(manifest: envelope.manifest, png: envelope.png, voice: envelope.voice)
  }

  init(manifest m: PetManifest, png: Data, voice: Data? = nil) throws {
    try m.validate()
    if let voice {
      guard voice.count <= 400 * 1024, voice.starts(with: "RIFF".utf8),
        voice.dropFirst(8).starts(with: "WAVE".utf8),
        let player = try? AVAudioPlayer(data: voice, fileTypeHint: "com.microsoft.waveform-audio"),
        (0.099...1.601).contains(player.duration), (1...2).contains(player.numberOfChannels),
        (8000...48000).contains(player.format.sampleRate),
        player.format.streamDescription.pointee.mFormatID == kAudioFormatLinearPCM
      else { throw PackError("自带声音须为 0.1 至 1.6 秒的单声道或双声道 PCM WAV，最大 400 KiB。") }
    }
    self.voice = voice
    guard png.count <= Self.maxBytes,
      let src = CGImageSourceCreateWithData(png as CFData, nil),
      CGImageSourceGetType(src) as String? == "public.png",
      CGImageSourceGetCount(src) == 1,
      let info = CGImageSourceCopyPropertiesAtIndex(src, 0, nil) as? [CFString: Any],
      let w = info[kCGImagePropertyPixelWidth] as? Int,
      let h = info[kCGImagePropertyPixelHeight] as? Int,
      (1...8192).contains(w), (1...8192).contains(h), w * h <= 3_000_000,
      w % m.columns == 0, h % m.rows == 0
    else {
      throw PackError("请使用能均分的静态 PNG，整张图集最多 300 万像素。")
    }
    let tw = w / m.columns
    let th = h / m.rows
    guard (16...1024).contains(tw), (16...1024).contains(th),
      tw * 4 >= th, tw <= th * 2, (0...th / 3).contains(m.groundInset),
      let image = CGImageSourceCreateImageAtIndex(src, 0, nil),
      CGImageSourceGetStatusAtIndex(src, 0) == .statusComplete,
      let ctx = CGContext(
        data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
        space: CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue),
      let bytes = ctx.data?.assumingMemoryBound(to: UInt8.self)
    else { throw PackError("请核对每格尺寸、脚底留白和 PNG 数据。") }
    ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
    for n in Set(m.clips.values.flatMap { $0.frames }) {
      let x = (n - 1) % m.columns * tw
      let y = (n - 1) / m.columns * th
      var visible = false
      var transparent = false
      for row in y..<(y + th) {
        for col in x..<(x + tw) {
          let alpha = bytes[4 * (row * w + col) + 3]
          if alpha > 54 { visible = true } else { transparent = true }
        }
        if visible && transparent { break }
      }
      guard visible && transparent else { throw PackError("第 \(n) 格为空或缺少透明背景。") }
    }
    var resolved = m
    resolved.aspect = CGFloat(tw) / CGFloat(th)
    resolved.footOffset = CGFloat(m.groundInset) / CGFloat(th)
    self.manifest = resolved
    self.tileWidth = tw
    self.tileHeight = th
    self.png = png
  }

  func rect(_ n: Int) -> CGRect {
    CGRect(
      x: (n - 1) % manifest.columns * tileWidth, y: (n - 1) / manifest.columns * tileHeight,
      width: tileWidth, height: tileHeight)
  }

  // Image data is validated before use and is independent of the source file.
  func sheet() -> CGImage {
    let source = CGImageSourceCreateWithData(png as CFData, nil)!
    return CGImageSourceCreateImageAtIndex(source, 0, nil)!
  }

  func encoded() throws -> Data {
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
    let data = try encoder.encode(Envelope(manifest: manifest, png: png, voice: voice))
    guard data.count <= Self.maxBytes else { throw PackError("打包后超过 8 MiB，请缩小图集。") }
    return data
  }
}

#if PETFORGE_CLI
  @main
  struct Packer {
    static func main() {
      do {
        let args = CommandLine.arguments.dropFirst().map { URL(fileURLWithPath: $0) }
        if args.count == 1 {
          let pack = try PetPackage(contentsOf: args[0])
          print("OK · \(pack.manifest.name) · \(pack.manifest.id) · \(pack.manifest.clips.count) clips")
          return
        }
        guard (3...4).contains(args.count), args[2].pathExtension.lowercased() == "pet" else {
          throw PackError("Usage: pack.sh MANIFEST.json SHEET.png NEW.pet [VOICE.wav] | EXISTING.pet")
        }
        let m = try JSONDecoder().decode(
          PetManifest.self, from: PetPackage.read(args[0], limit: 128 * 1024))
        let voice = args.count == 4 ? try PetPackage.read(args[3], limit: 400 * 1024) : nil
        let pack = try PetPackage(manifest: m, png: PetPackage.read(args[1]), voice: voice)
        let bytes = try pack.encoded()
        try bytes.write(to: args[2], options: .withoutOverwriting)
        print("\(m.name) · \(bytes.count) bytes · \(args[2].lastPathComponent)")
      } catch {
        FileHandle.standardError.write(Data(("PetForge: " + error.localizedDescription + "\n").utf8))
        exit(2)
      }
    }
  }
#endif
