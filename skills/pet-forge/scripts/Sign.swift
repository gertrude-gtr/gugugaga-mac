// Maintainer tool only. Do not link into the application or the community packer.
import CryptoKit
import Foundation
import Security

@main
struct SignPackage {
  typealias Key = Curve25519.Signing.PrivateKey
  private static var item: [String: Any] {
    [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: "com.github.gertrude-gtr.gugugaga-mac.PetForge",
      kSecAttrAccount as String: "release-ed25519-v1",
      kSecAttrSynchronizable as String: false,
    ]
  }

  private static func signingKey() throws -> Key {
    var request = item
    request[kSecReturnData as String] = true
    request[kSecMatchLimit as String] = kSecMatchLimitOne
    var result: CFTypeRef?
    let status = SecItemCopyMatching(request as CFDictionary, &result)
    guard status == errSecSuccess, let data = result as? Data else {
      throw PackError("未能读取本机的发布密钥（\(status)）。社区作品请使用 pack.sh。")
    }
    let key = try Key(rawRepresentation: data)
    guard key.publicKey.rawRepresentation.base64EncodedString() == PetPackage.publisher else {
      throw PackError("钥匙串中的发布密钥与项目公钥不匹配。")
    }
    return key
  }

  static func main() {
    do {
      let args = CommandLine.arguments.dropFirst()
      guard args.count == 2, let input = args.first, let output = args.last,
        output.hasSuffix(".pet")
      else { throw PackError("用法：sign.sh 已审核的社区包.pet 新的发布包.pet") }
      let pack = try PetPackage(contentsOf: URL(fileURLWithPath: input))
      guard !pack.isOfficial else { throw PackError("输入已带有签名。") }
      let destination = URL(fileURLWithPath: output)
      guard !FileManager.default.fileExists(atPath: destination.path) else {
        throw PackError("请使用新的文件路径。")
      }
      let key = try signingKey()
      let bytes = try pack.signedBytes(using: key)
      try bytes.write(to: destination, options: .withoutOverwriting)
      guard try PetPackage(contentsOf: destination).isOfficial else { throw PackError("签名验证失败。") }
      print("已签名并复核 · \(pack.manifest.id)")
    } catch {
      FileHandle.standardError.write(Data(("PetForge: " + error.localizedDescription + "\n").utf8))
      exit(2)
    }
  }
}
