// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Shared by the app and the stand-alone verifier. No private key or network access.
import CryptoKit
import Foundation
import Security

enum AppRelease {
  typealias PublicKey = Curve25519.Signing.PublicKey
  static let publisher = "nsgw4zaR1pGzv/MnPrV6gglTPdhs7bJB0VceQeUFN1c="
  static let key = try! PublicKey(rawRepresentation: Data(base64Encoded: publisher)!)
  static let receipt = "Contents/Resources/Legal/AppRelease.sig"
  private static let executable = "Contents/MacOS/Gugu"
  private static let codeResources = "Contents/_CodeSignature/CodeResources"

  enum Status: String {
    case verified = "官方签名已验证"
    case unsigned = "未提供项目签名"
    case invalid = "版本验证未通过"
  }

  enum Failure: Error { case invalid }

  static func verifyArchive(_ archive: URL, using key: PublicKey = key) -> Bool {
    let file = archive.appendingPathExtension("sig")
    guard let attrs = try? FileManager.default.attributesOfItem(atPath: archive.path),
      attrs[.type] as? FileAttributeType == .typeRegular,
      let signature = try? readSignature(file, length: 64),
      let bytes = try? Data(contentsOf: archive, options: .mappedIfSafe)
    else { return false }
    switch archive.pathExtension.lowercased() {
    case "zip": guard bytes.starts(with: [0x50, 0x4b, 0x03, 0x04]) else { return false }
    case "dmg": guard bytes.count >= 512, bytes.suffix(512).starts(with: "koly".utf8) else { return false }
    default: return false
    }
    return key.isValidSignature(signature, for: bytes)
  }

  private static func readSignature(_ file: URL, length: Int) throws -> Data {
    let attrs = try FileManager.default.attributesOfItem(atPath: file.path)
    guard attrs[.type] as? FileAttributeType == .typeRegular,
      (attrs[.size] as? NSNumber)?.intValue == length else { throw Failure.invalid }
    let bytes = try Data(contentsOf: file)
    guard bytes.count == length else { throw Failure.invalid }
    return bytes
  }

  // Recreate the static code object on every request. A prior success is not cached.
  static func inspect(_ app: URL, using key: PublicKey = key) -> Status {
    var code: SecStaticCode?
    let flags = SecCSFlags(rawValue: kSecCSStrictValidate | kSecCSCheckAllArchitectures)
      .union(.noNetworkAccess)
    guard SecStaticCodeCreateWithPath(app as CFURL, [], &code) == errSecSuccess, let code,
      SecStaticCodeCheckValidity(code, flags, nil) == errSecSuccess else { return .invalid }
    let file = app.appendingPathComponent(receipt)
    let seal: Data
    do { seal = try readSignature(file, length: 4 + 64) }
    catch CocoaError.fileReadNoSuchFile { return .unsigned }
    catch { return .invalid }

    // v1 uses ad-hoc macOS signing with no additional capabilities.
    var info: CFDictionary?
    guard SecCodeCopySigningInformation(code, SecCSFlags(rawValue: kSecCSSigningInformation), &info) == errSecSuccess,
      let fields = info as? [String: Any],
      fields[kSecCodeInfoIdentifier as String] as? String == "local.gugugaga.macpet",
      fields[kSecCodeInfoFlags as String] as? UInt32 == SecCodeSignatureFlags.adhoc.rawValue,
      fields[kSecCodeInfoEntitlements as String] == nil,
      fields[kSecCodeInfoEntitlementsDict as String] == nil else { return .invalid }
    let limit = seal.prefix(4).reduce(UInt32(0)) { ($0 << 8) | UInt32($1) }
    guard let message = try? payload(app, executableLength: limit) else { return .invalid }
    return key.isValidSignature(seal.suffix(64), for: message) ? .verified : .invalid
  }

  // Signing this receipt changes the system's resource seal, which in turn changes
  // the LC_CODE_SIGNATURE trailer. Sign all bytes before that trailer (including
  // its load command), its signed offset, total binary size and every resource.
  // Security.framework checks the system seal separately. The ZIP signature
  // additionally covers every byte including these final system-generated fields.
  static func payload(_ app: URL, executableLength: UInt32) throws -> Data {
    var message = Data("gertrude-gtr/gugugaga-mac/app/v1\0".utf8)
    withUnsafeBytes(of: executableLength.bigEndian) { message.append(contentsOf: $0) }
    let fm = FileManager.default
    var pending = [""]
    var entries = [String: Data]()
    while let relative = pending.popLast() {
      let url = relative.isEmpty ? app : app.appendingPathComponent(relative)
      let attrs = try fm.attributesOfItem(atPath: url.path)
      switch attrs[.type] as? FileAttributeType {
      case .typeDirectory:
        let children = try fm.contentsOfDirectory(atPath: url.path)
        pending += children.map { relative.isEmpty ? $0 : relative + "/" + $0 }
      case .typeRegular:
        if relative == receipt || relative == codeResources { continue }
        let name = relative.precomposedStringWithCanonicalMapping
        guard entries[name] == nil else { throw Failure.invalid }
        entries[name] = try autoreleasepool {
          let data = try Data(contentsOf: url, options: .mappedIfSafe)
          if name == executable {
            guard executableLength > 0, executableLength < data.count else { throw Failure.invalid }
            withUnsafeBytes(of: UInt64(data.count).bigEndian) { message.append(contentsOf: $0) }
            return Data(SHA256.hash(data: data.prefix(Int(executableLength))))
          }
          return Data(SHA256.hash(data: data))
        }
      default: throw Failure.invalid // includes symlinks
      }
    }
    guard entries[executable] != nil, entries["Contents/Info.plist"] != nil else { throw Failure.invalid }
    for name in entries.keys.sorted(by: { $0.utf8.lexicographicallyPrecedes($1.utf8) }) {
      message.append(contentsOf: name.utf8)
      message.append(0)
      message.append(entries[name]!)
    }
    return message
  }
}
