import AppKit
import UniformTypeIdentifiers

final class MenuCommand: NSMenuItem {
  let actionBlock: () -> Void
  init(_ title: String, checked: Bool = false, _ block: @escaping () -> Void) {
    actionBlock = block
    super.init(title: title, action: nil, keyEquivalent: "")
    target = self
    action = #selector(runCommand)
    state = checked ? .on : .off
  }
  required init(coder: NSCoder) { fatalError() }
  @objc func runCommand() { actionBlock() }
}

final class Companion: NSObject, NSApplicationDelegate, NSMenuDelegate {
  let testing = CommandLine.arguments.contains("--smoke-test")
  let prefs = UserDefaults.standard
  var pet: Pet!
  let view = PetView(frame: NSRect(x: 0, y: 0, width: 110, height: 144))
  var panel: PetPanel!
  var item: NSStatusItem!
  var demo: DemoWindow?
  var ticker: Timer?
  var screen: NSScreen!
  var lastTime = 0.0, nextScan = 0.0, nextSave = 0.0
  var startMouse: CGPoint?, anchor = CGPoint.zero, lastMouse = CGPoint.zero
  var lastDrag = 0.0, speed: CGFloat = 0
  var pass = false, paused = false, hidden = false, covered = false
  var quiet = true, hideFull = true, started = false
  var sound: Cues?
  var customVoice: Bool {
    !testing && prefs.bool(forKey: "personalVoice")
      && FileManager.default.fileExists(atPath: VoiceClip.personalURL.path)
  }
  private func speak(_ line: VoiceLine) {
    guard !quiet && playing else { return }
    if sound == nil, let url = Bundle.main.resourceURL {
      sound = Cues(directory: url.appendingPathComponent("Voice"),
                   customURL: customVoice ? VoiceClip.personalURL : nil)
      if customVoice && sound?.hasPersonalVoice != true { prefs.set(false, forKey: "personalVoice") }
    }
    sound?.play(line)
  }
  var screenId: NSNumber? {
    screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber
  }
  var playing: Bool { !paused && !hidden && !covered }
  var scanDelay: Double { pet.route != nil ? 0.045 : 1.2 }
  var now: Double { ProcessInfo.processInfo.systemUptime }
  func applicationDidFinishLaunching(_ notification: Notification) {
    guard let initial = NSScreen.main else {
      NSApp.terminate(nil)
      return
    }
    screen = initial
    var memory = Personality()
    let size = prefs.integer(forKey: "height")
    if !testing, let data = prefs.data(forKey: "memory"),
      let value = try? JSONDecoder().decode(Personality.self, from: data)
    {
      memory = value
    }
    memory.rest(since: Date())
    pet = Pet(
      bounds: screen.visibleFrame,
      size: !testing && [108, 144, 192].contains(size) ? CGFloat(size) : 144, memory: memory)
    pet.autoClimb = !prefs.bool(forKey: "noClimb")
    hideFull = !prefs.bool(forKey: "showFull")
    quiet = !prefs.bool(forKey: "sounds")
    view.atlas = Atlas(Bundle.main.resourceURL!.appendingPathComponent("Art"))
    panel = PetPanel(
      contentRect: view.frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered,
      defer: false)
    panel.isOpaque = false
    panel.backgroundColor = .clear
    panel.hasShadow = false
    panel.hidesOnDeactivate = false
    panel.isReleasedWhenClosed = false
    panel.isMovable = false
    panel.level = .floating
    panel.collectionBehavior = [
      .canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle, .stationary,
    ]
    panel.contentView = view
    view.down = { [weak self] p in self?.press(p) }
    view.drag = { [weak self] p in self?.move(p) }
    view.up = { [weak self] p in self?.release(p) }
    view.context = { [weak self] in
      let m = NSMenu()
      self?.fill(m)
      return m
    }
    item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    item.button?.image = view.atlas.icon(width: 22)
    item.button?.toolTip = "咕咕嘎嘎"
    let menu = NSMenu()
    menu.delegate = self
    item.menu = menu
    if testing {
      pet.autoClimb = false
      quiet = true
      hideFull = false
    }
    NSApp.applicationIconImage = NSImage(
      cgImage: view.atlas[.grin].bitmap, size: NSSize(width: 90, height: 152))
    started = true
    nextSave = now + 25
    refresh()
    pet.perform(.happy)
    draw()
    scheduleTicks()
    lastTime = now
    if testing { smokeTest() }
  }
  func applicationDidChangeScreenParameters(_ notification: Notification) {
    guard started, let primary = NSScreen.main else { return }
    screen =
      NSScreen.screens.first(where: {
        $0.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber == screenId
      }) ?? primary
    pet.reset(screen.visibleFrame)
    nextScan = 0
  }
  func save() {
    guard started, !testing else { return }
    pet.memory.saved = Date()
    prefs.set(try? JSONEncoder().encode(pet.memory), forKey: "memory")
    prefs.set(Int(pet.h), forKey: "height")
    prefs.set(!pet.autoClimb, forKey: "noClimb")
    prefs.set(!hideFull, forKey: "showFull")
    prefs.set(!quiet, forKey: "sounds")
  }
  func applicationWillTerminate(_ n: Notification) { save() }
  func refresh() {
    let demoID = demo.flatMap { $0.isVisible && !$0.isMiniaturized ? $0.windowNumber : nil }
    let result = Desktop.scan(on: screen, testWindow: demoID)
    if screen.visibleFrame != pet.bounds && startMouse == nil { pet.reset(screen.visibleFrame) }
    let front = result.windows.first
    let list = front.map { [$0] } ?? []
    pet.updateWindows(list)
    covered = hideFull && result.fullscreen && startMouse == nil
    nextScan = now + scanDelay
  }
  func draw() {
    if !playing { sound?.stop() }
    if hidden || covered {
      if panel.isVisible { panel.orderOut(nil) }
      return
    }
    view.paint(pet.look, floor: pet.bounds.minY)
    if !panel.isVisible { panel.orderFrontRegardless() }
    let ignores = pass || (startMouse == nil && !view.containsScreenPoint(NSEvent.mouseLocation))
    if panel.ignoresMouseEvents != ignores { panel.ignoresMouseEvents = ignores }
  }
  private func scheduleTicks() {
    let interval: TimeInterval
    if hidden || covered {
      interval = 0.25
    } else if paused || pet.mode == .sleep {
      interval = 1.0 / 20
    } else if pet.mode == .idle || pet.mode == .sit {
      interval = 1.0 / 30
    } else {
      interval = 1.0 / 60
    }
    if let ticker, abs(ticker.timeInterval - interval) < 0.0001 { return }
    ticker?.invalidate()
    let timer = Timer(timeInterval: interval, repeats: true) { [weak self] _ in self?.step() }
    timer.tolerance = interval * 0.08
    RunLoop.main.add(timer, forMode: .common)
    ticker = timer
  }
  func step() {
    defer { scheduleTicks() }
    let time = now
    let dt = min(0.067, max(0, time - lastTime))
    lastTime = time
    if !hidden && time >= nextScan { refresh() }
    if time >= nextSave {
      save()
      nextSave = time + 25
    }
    if playing && (startMouse == nil || pet.mode == .carried) {
      let p = NSEvent.mouseLocation
      pet.mouseX = p.x
      pet.nearMouse = hypot(p.x - pet.point.x, p.y - pet.point.y - pet.h * 0.6) < pet.h * 1.35
      let mode = pet.mode
      let before = pet.t
      pet.tick(dt)
      if pet.mode != mode {
        sound?.stop()
      } else if !quiet, let line = pet.voiceLine(since: before) {
        speak(line)
      }
    }
    draw()
  }
  func press(_ p: CGPoint) {
    guard playing && !pass else { return }
    startMouse = p
    lastMouse = p
    lastDrag = now
    speed = 0
    anchor = CGPoint(x: p.x - pet.point.x, y: p.y - pet.point.y)
  }
  func move(_ p: CGPoint) {
    guard let first = startMouse, pet.mode == .carried || hypot(p.x - first.x, p.y - first.y) > 4
    else { return }
    if let other = NSScreen.screens.first(where: { $0.frame.contains(p) }) { screen = other }
    let time = now
    speed = (p.x - lastMouse.x) / max(0.01, time - lastDrag)
    lastMouse = p
    lastDrag = time
    if pet.mode != .carried { sound?.stop() }
    pet.carry(to: CGPoint(x: p.x - anchor.x, y: p.y - anchor.y), on: screen.visibleFrame)
    draw()
  }
  func release(_ p: CGPoint) {
    guard startMouse != nil else { return }
    startMouse = nil
    if pet.mode == .carried {
      refresh()
      let handOff = pet.bestRoute(pet.ledges)
      if let ledge = handOff, abs(pet.point.y - ledge.ledge.box.maxY) < pet.h * 0.28,
        (ledge.ledge.box.minX...ledge.ledge.box.maxX).contains(pet.point.x)
      {
        pet.perch(ledge, at: pet.point.x)
      } else {
        pet.drop(horizontal: now - lastDrag < 0.09 ? speed * 0.35 : 0)
      }
    } else {
      let comfort = pet.needsComfort
      pet.touch(head: anchor.y > pet.h * 0.73)
      if pet.mode == .act(.tumble) {
        if comfort { sound?.stop() }
        draw()
        return
      }
    }
    sound?.stop()
    draw()
  }
  func menuNeedsUpdate(_ menu: NSMenu) { fill(menu) }
  func wake() {
    sound?.stop()
    startMouse = nil
    hidden = false
    paused = false
    nextScan = 0
  }
  func showDemo() {
    wake()
    let window = DemoWindow(area: screen.visibleFrame, h: pet.h, icon: view.atlas.icon(width: 54))
    demo?.close()
    demo = window
    window.orderFrontRegardless()
    let ledge = Ledge(id: window.windowNumber, box: window.frame)
    if let plan = pet.bestRoute([ledge]) { pet.climb(plan) }
    nextScan = now + 0.36
    draw()
  }
  func usePersonalVoice(_ enabled: Bool) {
    sound?.stop()
    sound = nil
    prefs.set(enabled, forKey: "personalVoice")
    speak(.hello)
  }
  func selectVoiceFile() {
    sound?.stop()
    let picker = NSOpenPanel()
    picker.title = "导入本地音源"
    picker.prompt = "选取片段"
    picker.allowedContentTypes = [.wav, .mp3, .mpeg4Audio, .aiff]
    picker.allowsMultipleSelection = false
    NSApp.activate(ignoringOtherApps: true)
    guard picker.runModal() == .OK, let url = picker.url else { return }
    do {
      let clip = try VoiceClip(url)
      if try VoicePicker(clip: clip).choose() { usePersonalVoice(true) }
    } catch {
      NSAlert(error: error).runModal()
    }
  }
  func voiceMenu() -> NSMenuItem {
    let root = NSMenuItem(title: "音源", action: nil, keyEquivalent: "")
    let menu = NSMenu()
    menu.addItem(MenuCommand("内置语气", checked: !customVoice) { [unowned self] in
      usePersonalVoice(false)
    })
    if FileManager.default.fileExists(atPath: VoiceClip.personalURL.path) {
      menu.addItem(MenuCommand("本地录音", checked: customVoice) { [unowned self] in
        usePersonalVoice(true)
      })
    }
    menu.addItem(.separator())
    menu.addItem(MenuCommand("导入本地音源…") { [unowned self] in selectVoiceFile() })
    root.submenu = menu
    return root
  }
  func fill(_ m: NSMenu) {
    m.removeAllItems()
    let status = pet.needsComfort ? "等你哄哄" : pet.memory.feeling
    let info = NSMenuItem(title: "咕咕嘎嘎  ·  " + status, action: nil, keyEquivalent: "")
    m.addItem(info)
    m.addItem(.separator())
    m.addItem(
      MenuCommand("爬到窗沿上") { [unowned self] in
        wake()
        refresh()
        if let plan = pet.bestRoute(pet.ledges) { pet.climb(plan) } else { showDemo() }
      })
    m.addItem(MenuCommand("打开练习窗台") { [unowned self] in showDemo() })
    if pet.route != nil {
      m.addItem(
        MenuCommand("跳下来") { [unowned self] in
          wake()
          pet.drop()
        })
    }
    let play = NSMenuItem(title: "表演一下", action: nil, keyEquivalent: "")
    let gags = NSMenu()
    for gag in Gag.allCases {
      gags.addItem(
        MenuCommand(gag.rawValue) { [unowned self] in
          wake()
          pet.perform(gag)
        })
    }
    play.submenu = gags
    m.addItem(play)
    m.addItem(.separator())
    let sizes = NSMenuItem(title: "桌宠大小", action: nil, keyEquivalent: "")
    let choices = NSMenu()
    for size in [108, 144, 192] {
      choices.addItem(
        MenuCommand("\(size) pt", checked: Int(pet.h) == size) { [unowned self] in
          pet.h = CGFloat(size)
          pet.reset(screen.visibleFrame)
          save()
        })
    }
    sizes.submenu = choices
    m.addItem(sizes)
    m.addItem(
      MenuCommand("自己找窗口爬", checked: pet.autoClimb) { [unowned self] in
        pet.autoClimb.toggle()
        save()
      })
    m.addItem(
      MenuCommand("播放音效", checked: !quiet) { [unowned self] in
        quiet.toggle()
        save()
        if quiet { sound?.stop() } else { speak(.hello) }
      })
    m.addItem(voiceMenu())
    m.addItem(
      MenuCommand("全屏时隐藏", checked: hideFull) { [unowned self] in
        hideFull.toggle()
        nextScan = 0
        save()
      })
    m.addItem(MenuCommand("鼠标穿透", checked: pass) { [unowned self] in pass.toggle() })
    m.addItem(MenuCommand(paused ? "继续活动" : "暂停活动") { [unowned self] in
        paused.toggle()
        if paused { sound?.stop() }
      })
    m.addItem(
      MenuCommand(hidden ? "显示咕咕嘎嘎" : "暂时隐藏") { [unowned self] in
        hidden.toggle()
        if hidden { sound?.stop() }
        nextScan = 0
      })
    m.addItem(
      MenuCommand("回到鼠标所在屏幕") { [unowned self] in
        wake()
        pass = false
        screen =
          NSScreen.screens.first(where: { $0.frame.contains(NSEvent.mouseLocation) }) ?? NSScreen
          .main!
        pet.point.x = screen.visibleFrame.midX
        pet.reset(screen.visibleFrame)
      })
    m.addItem(.separator())
    m.addItem(MenuCommand("退出咕咕嘎嘎") { NSApp.terminate(nil) })
  }
}
let app = NSApplication.shared
let companion = Companion()
app.setActivationPolicy(.accessory)
app.delegate = companion
app.run()
