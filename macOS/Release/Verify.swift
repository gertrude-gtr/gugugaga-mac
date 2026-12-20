// Build with AppRelease.swift from a trusted checkout. Never launch the inspected app.
import Foundation

@main
struct VerifyRelease {
  static func main() {
    guard CommandLine.arguments.count == 2 else { exit(2) }
    let target = URL(fileURLWithPath: CommandLine.arguments[1]).standardizedFileURL
    switch target.pathExtension.lowercased() {
    case "app":
      let status = AppRelease.inspect(target)
      print("应用 · \(status.rawValue)")
      if status != .verified { exit(1) }
    case "zip", "dmg":
      let format = target.pathExtension.uppercased()
      guard AppRelease.verifyArchive(target) else {
        print("\(format) 未通过验证，请核对文件和同名 .sig。")
        exit(1)
      }
      print("\(format) · 官方签名已验证")
    default:
      print("请指定 .app、.dmg 或 .zip。")
      exit(2)
    }
  }
}
