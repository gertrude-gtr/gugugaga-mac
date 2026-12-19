import AVFAudio
import AppKit
import UniformTypeIdentifiers

final class VoicePicker: NSObject {
  private let clip: VoiceClip
  private var preview: AVAudioPlayer?
  private let start = NSTextField(string: "0.000")
  private let end = NSTextField(string: "")
  private let errorLabel = NSTextField(labelWithString: "")
  init(clip: VoiceClip) {
    self.clip = clip
    super.init()
    end.stringValue = String(format: "%.3f", min(VoiceClip.maxLength, clip.duration))
  }

  private func selected() throws -> Data {
    guard let a = Double(start.stringValue), let b = Double(end.stringValue)
    else { throw VoiceClip.ClipError.range }
    return try clip.extract(from: a, to: b)
  }

  @objc private func listen() {
    preview?.stop()
    do {
      preview = try AVAudioPlayer(data: selected())
      if preview?.play() == true {
        errorLabel.stringValue = ""
      } else {
        errorLabel.stringValue = "无法播放，请检查音频输出。"
      }
    } catch { errorLabel.stringValue = error.localizedDescription }
  }

  func choose(for name: String, destination: URL) throws -> Bool {
    defer { preview?.stop() }
    let alert = NSAlert()
    alert.messageText = "给\(name)选一句「咕咕嘎嘎」"
    alert.informativeText = String(
      format: "录音共 %.3f 秒。选取最长 1.6 秒，所有动作都将直接播放这一句。仅保存在这台 Mac 上。", clip.duration)
    alert.addButton(withTitle: "使用这句")
    alert.addButton(withTitle: "取消")
    let test = NSButton(title: "试听", target: self, action: #selector(listen))
    let row = NSStackView(views: [
      NSTextField(labelWithString: "从"), start,
      NSTextField(labelWithString: "到"), end, NSTextField(labelWithString: "秒"), test,
    ])
    for field in [start, end] { field.widthAnchor.constraint(equalToConstant: 72).isActive = true }
    start.setAccessibilityLabel("开始秒数")
    end.setAccessibilityLabel("结束秒数")
    errorLabel.textColor = .systemRed
    errorLabel.font = .systemFont(ofSize: 11)
    let stack = NSStackView(views: [row, errorLabel])
    stack.orientation = .vertical
    stack.alignment = .leading
    stack.frame = NSRect(x: 0, y: 0, width: 332, height: 56)
    alert.accessoryView = stack
    while alert.runModal() == .alertFirstButtonReturn {
      do {
        try VoiceClip.save(selected(), to: destination)
        return true
      } catch let error as VoiceClip.ClipError {
        errorLabel.stringValue = error.localizedDescription
      }
    }
    return false
  }
}
