// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Required Notice: gugugaga-mac (https://github.com/gertrude-gtr/gugugaga-mac)
import AVFAudio
import CoreGraphics
import CryptoKit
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
  // Optional v1 aliases point only at the pack's validated, non-executable clips.
  let behavior: [String: String]?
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
    case version, id, name, author, license, columns, rows, groundInset, mirror, clips, traits, behavior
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
    for (event, key) in behavior ?? [:] {
      guard ["sneak", "caught", "welcome"].contains(event),
        Self.actions.contains(key), let clip = clips[key], clip.seconds <= 8
      else { throw PackError("behavior 只能为 sneak、caught、welcome 指定包内已有、时长不超过 8 秒的互动动作。") }
    }
  }
}

struct PetPackage {
  let manifest: PetManifest
  let png: Data
  let voice: Data?
  let tileWidth, tileHeight: Int
  // Only the project public key is distributed. A pack cannot supply its own trust root.
  static let publisher = "neVsYWbXCZtjSePeprQAqPk7pM2dMs5l8YwxJc+A3qY="
  private var signature: Data?
  // Keep a second copy only if this OS serializes the signed data differently.
  private var originalEncoding: Data?
  var isOfficial: Bool { signature != nil }
  var originLabel: String { isOfficial ? "官方签名" : "社区" }
  private struct Envelope: Codable {
    let manifest: PetManifest
    let png: Data
    let voice: Data?
    let signature: Data?

    init(_ manifest: PetManifest, _ png: Data, _ voice: Data?) {
      self.manifest = manifest
      self.png = png
      self.voice = voice
      self.signature = nil
    }

    init(from decoder: Decoder) throws {
      let c = try decoder.container(keyedBy: CodingKeys.self)
      manifest = try c.decode(PetManifest.self, forKey: .manifest)
      png = try c.decode(Data.self, forKey: .png)
      voice = try c.decodeIfPresent(Data.self, forKey: .voice)
      // Explicit null or malformed signatures are never treated as legacy packages.
      signature = c.contains(.signature) ? try c.decode(Data.self, forKey: .signature) : nil
    }

    func bytes() throws -> Data {
      let encoder = JSONEncoder()
      encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
      let data = try encoder.encode(self)
      guard data.count <= PetPackage.maxBytes else { throw PackError("打包后超过 8 MiB，请缩小图集。") }
      return data
    }

  }
  static let maxBytes = 8 * 1024 * 1024

  // Signed v1 appends a single final JSON field. Verify the original bytes,
  // independent of key sorting and floating point formatting on the reader's OS.
  private static let domain = Data("gugugaga-mac/PetForge/v1/Ed25519\0".utf8)
  private static func suffix(_ proof: Data) -> Data {
    Data(",\"signature\":\"\(proof.base64EncodedString())\"}".utf8)
  }

  private static func attach(_ proof: Data, to unsigned: Data) throws -> Data {
    let suffix = suffix(proof)
    guard unsigned.last == 0x7d, unsigned.count - 1 + suffix.count <= maxBytes else {
      throw PackError("无法追加签名，请将角色包缩小到 8 MiB 以内。")
    }
    return unsigned.dropLast() + suffix
  }

  private static func verifies(_ proof: Data, in data: Data) -> Bool {
    guard proof.count == 64, let raw = Data(base64Encoded: publisher),
      let key = try? Curve25519.Signing.PublicKey(rawRepresentation: raw) else { return false }
    let tail = suffix(proof)
    guard data.suffix(tail.count) == tail else { return false }
    var message = domain
    message.append(data.dropLast(tail.count))
    message.append(0x7d)
    return key.isValidSignature(proof, for: message)
  }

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

  private static func checked(_ data: Data) throws -> Envelope {
    guard let envelope = try? JSONDecoder().decode(Envelope.self, from: data) else {
      throw PackError("无法读取角色包或签名。请检查文件是否完整。")
    }
    if let proof = envelope.signature, !verifies(proof, in: data) {
      throw PackError("官方签名验证失败，已停止加载。请重新下载原包。二创请用新 ID 重新打包为社区作品。")
    }
    return envelope
  }

  init(contentsOf file: URL) throws {
    let data = try Self.read(file)
    let envelope = try Self.checked(data)
    try self.init(manifest: envelope.manifest, png: envelope.png, voice: envelope.voice)
    signature = envelope.signature
    if isOfficial, (try? encoded()) != data { originalEncoding = data }
  }

  // Menu verification does not render the sprite sheet or open the audio player.
  static func verifiesLabel(at file: URL, id: String, name: String) -> Bool {
    guard let envelope = try? checked(read(file)), envelope.signature != nil else { return false }
    return envelope.manifest.id == id && envelope.manifest.name == name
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
    if let originalEncoding { return originalEncoding }
    let bytes = try Envelope(manifest, png, voice).bytes()
    guard let signature else { return bytes }
    return try Self.attach(signature, to: bytes)
  }

  #if PETFORGE_SIGNER
    func signedBytes(using key: Curve25519.Signing.PrivateKey) throws -> Data {
      guard !isOfficial else { throw PackError("输入已带有签名。") }
      let bytes = try encoded()
      let message = Self.domain + bytes
      let proof = try key.signature(for: message)
      guard key.publicKey.isValidSignature(proof, for: message) else {
        throw PackError("签名自检失败。")
      }
      return try Self.attach(proof, to: bytes)
    }
  #endif
}

#if PETFORGE_CLI
  @main
  struct Packer {
    static func main() {
      do {
        let args = CommandLine.arguments.dropFirst().map { URL(fileURLWithPath: $0) }
        if args.count == 1 {
          let pack = try PetPackage(contentsOf: args[0])
          print("OK · \(pack.originLabel) · \(pack.manifest.name) · \(pack.manifest.id) · \(pack.manifest.clips.count) clips")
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
