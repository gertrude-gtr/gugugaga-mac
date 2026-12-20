// Maintainer-only release step. Never compiled into the app or public verifier.
import CryptoKit
import Foundation
import Security

@main
struct SignRelease {
  typealias Key = Curve25519.Signing.PrivateKey

  static func fail(_ reason: String) -> Never {
    FileHandle.standardError.write(Data(("签名中止 · " + reason + "\n").utf8))
    exit(1)
  }

  static func loadKey() throws -> Key {
    let query: [String: Any] = [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: "com.github.gertrude-gtr.gugugaga-mac.AppRelease",
      kSecAttrAccount as String: "app-ed25519-v1",
      kSecAttrSynchronizable as String: false,
      kSecReturnData as String: true,
      kSecMatchLimit as String: kSecMatchLimitOne,
    ]
    var result: CFTypeRef?
    let status = SecItemCopyMatching(query as CFDictionary, &result)
    guard status == errSecSuccess, let bytes = result as? Data else {
      fail("无法读取应用发布密钥（\(status)）。本地构建请用 build.sh。")
    }
    let key = try Key(rawRepresentation: bytes)
    guard key.publicKey.rawRepresentation == AppRelease.key.rawRepresentation else {
      fail("发布密钥与项目公钥不匹配。")
    }
    return key
  }

  static func run(_ path: String, _ arguments: [String]) throws -> String {
    let task = Process()
    task.executableURL = URL(fileURLWithPath: path)
    task.arguments = arguments
    let pipe = Pipe()
    task.standardOutput = pipe
    try task.run()
    let bytes = pipe.fileHandleForReading.readDataToEndOfFile()
    task.waitUntilExit()
    guard task.terminationStatus == 0 else { fail(path) }
    return String(decoding: bytes, as: UTF8.self)
  }

  // Only the release machine needs otool. Reject fat binaries or an unexpected layout.
  static func codeLength(_ app: URL) throws -> UInt32 {
    let exe = app.appendingPathComponent("Contents/MacOS/Gugu")
    let headers = try run("/usr/bin/otool", ["-l", exe.path])
    let sections = headers.components(separatedBy: "cmd LC_CODE_SIGNATURE\n")
    guard sections.count == 2 else { fail("需要单架构的 macOS 应用。") }
    let fields = sections[1].split(whereSeparator: \.isWhitespace)
    guard fields.count >= 6, fields[0] == "cmdsize", fields[2] == "dataoff", fields[4] == "datasize",
      let length = UInt32(fields[3]), let tail = UInt32(fields[5]),
      Int(length) + Int(tail) == (try exe.resourceValues(forKeys: [.fileSizeKey])).fileSize
    else { fail("无法确认系统签名的位置。") }
    return length
  }

  static func main() {
    do {
      guard CommandLine.arguments.count == 3 else { fail("请使用 macOS/release.sh") }
      let app = URL(fileURLWithPath: CommandLine.arguments[1]).standardizedFileURL
      let zip = URL(fileURLWithPath: CommandLine.arguments[2]).standardizedFileURL
      guard AppRelease.inspect(app) == .unsigned,
        !FileManager.default.fileExists(atPath: zip.path),
        !FileManager.default.fileExists(atPath: zip.appendingPathExtension("sig").path)
      else { fail("需要新的构建和空的发布路径。") }

      let length = try codeLength(app)
      let message = try AppRelease.payload(app, executableLength: length)
      #if TEST_RELEASE
      let key = Key() // ephemeral test only, no Keychain access
      #else
      let key = try loadKey()
      #endif
      var receipt = withUnsafeBytes(of: length.bigEndian) { Data($0) }
      receipt.append(try key.signature(for: message))
      try receipt.write(to: app.appendingPathComponent(AppRelease.receipt), options: .withoutOverwriting)
      _ = try run("/usr/bin/codesign", ["--force", "--sign", "-", app.path])
      guard AppRelease.inspect(app, using: key.publicKey) == .verified else {
        fail("应用内容或签名未通过复核。")
      }

      _ = try run("/usr/bin/ditto", ["-c", "-k", "--norsrc", "--keepParent", app.path, zip.path])
      let bytes = try Data(contentsOf: zip, options: .mappedIfSafe)
      let signature = try key.signature(for: bytes)
      try signature.write(to: zip.appendingPathExtension("sig"), options: .withoutOverwriting)
      guard AppRelease.verifyArchive(zip, using: key.publicKey) else { fail("ZIP 签名复核失败。") }
      #if TEST_RELEASE
      try testCopies(app: app, zip: zip, key: key.publicKey)
      #endif
      print("应用和 ZIP 均已签名并复核。")
    } catch { fail(error.localizedDescription) }
  }
}
