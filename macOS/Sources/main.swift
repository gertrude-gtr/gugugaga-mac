// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Required Notice: gugugaga-mac (https://github.com/gertrude-gtr/gugugaga-mac)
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
  // A smoke run must never change the user's selected character or voice.
  private let smokeSuite = "gugu.test." + UUID().uuidString
  private lazy var prefs = testing ? UserDefaults(suiteName: smokeSuite)! : .standard
  private lazy var store = PetStore(prefs: prefs)
  var pendingImport: URL?
  lazy var library: PetLibrary = {
    let directory = testing
      ? FileManager.default.temporaryDirectory.appendingPathComponent(smokeSuite)
      : VoiceClip.personalURL.deletingLastPathComponent().appendingPathComponent("Pets")
    return PetLibrary(directory: directory, prefs: prefs)
  }()
  private var voiceURL: URL { pet.kind.recording(beside: VoiceClip.personalURL) }
  private var voiceKey: String { pet.kind.key("personalVoice") }
  var pet: Pet!
  let view = PetView(frame: NSRect(x: 0, y: 0, width: 110, height: 144))
  var panel: PetPanel!
  var item: NSStatusItem!
  var demo: DemoWindow?
  var ticker: Timer?
  var screen: NSScreen!
  var lastTime = 0.0, nextScan = 0.0, nextSave = 0.0
  private var pressedProp: Int?
  var startMouse: CGPoint?, anchor = CGPoint.zero, lastMouse = CGPoint.zero
  var lastDrag = 0.0, speed: CGFloat = 0
  var pass = false, paused = false, hidden = false, covered = false
  // Live pointer play is opt-in for this launch only. Never store pointer positions.
  var allowAutoRide = false, fullscreen = false
  var armedUntil = 0.0
  var ride: PointerRide?
  var quiet = true, hideFull = true, started = false
  var sound: Cues?
  var customVoice: Bool {
    !testing && prefs.bool(forKey: voiceKey)
      && FileManager.default.fileExists(atPath: voiceURL.path)
  }
  private func speak(_ line: VoiceLine) {
    guard !quiet && playing else { return }
    if sound == nil, let url = Bundle.main.resourceURL {
      sound = Cues(
        directory: pet.kind.manifest == nil ? url.appendingPathComponent(pet.kind.voiceFolder) : nil,
        customURL: customVoice ? voiceURL : nil, packVoice: view.atlas.package?.voice)
      if customVoice && sound?.hasPersonalVoice != true {
        prefs.set(false, forKey: voiceKey)
      }
    }
    sound?.play(line)
  }
  var screenId: NSNumber? {
    screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber
  }
  var playing: Bool { !paused && !hidden && !covered }
  private var followUntil = 0.0
  private var pressure: DispatchSourceMemoryPressure?
  private var lastSleepTick = 0.0
  var scanDelay: Double {
    if covered || paused || pet.route == nil { return 1.25 }
    return now < followUntil || NSEvent.pressedMouseButtons & 1 != 0 ? 0.045 : 0.25
  }
  var pixelHeight: Int { Int(ceil(pet.h * min(2, screen.backingScaleFactor))) }
  var now: Double { ProcessInfo.processInfo.systemUptime }
  func applicationDidFinishLaunching(_ notification: Notification) {
    guard let initial = NSScreen.main else {
      NSApp.terminate(nil)
      return
    }
    screen = initial
    let size = prefs.integer(forKey: "height")
    var restoreError: Error?
    let restored = library.restored { restoreError = $0 }
    pet = store.load(
      restored.map { .imported($0.manifest) } ?? store.selected, bounds: screen.visibleFrame,
      size: [108, 144, 192].contains(size) ? CGFloat(size) : 144)
    hideFull = !prefs.bool(forKey: "showFull")
    quiet = !prefs.bool(forKey: "sounds")
    let monitor = DispatchSource.makeMemoryPressureSource(
      eventMask: [.warning, .critical], queue: .main)
    monitor.setEventHandler { [weak self] in self?.view.atlas.clear() }
    monitor.resume()
    pressure = monitor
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
    loadArt(package: restored)
    let menu = NSMenu()
    menu.delegate = self
    item.menu = menu
    if testing {
      pet.autoClimb = false
      quiet = true
      hideFull = false
    }
    observeRideInterruptions()
    nextSave = now + 25
    refresh()
    pet.greet()
    draw()
    scheduleTicks()
    lastTime = now
    if testing {
      smokeTest()
    } else {
      showFreeNoticeIfNeeded()
      if let error = restoreError {
        let alert = NSAlert(error: error)
        alert.informativeText = "已切回内置宝宝。原角色的记忆和个人录音仍保留。"
        alert.runModal()
      }
    }
    started = true
    if let file = pendingImport {
      pendingImport = nil
      confirmImport(file)
    }
  }

  static let projectPage = URL(string: "https://github.com/gertrude-gtr/gugugaga-mac")!
  private static let noticeKey = "didSeeFreeEditionNotice"
  private var checkingVersion = false

  func showAbout() {
    guard !checkingVersion else { return }
    checkingVersion = true
    cancelPointerPlay()
    let app = Bundle.main.bundleURL
    DispatchQueue.global(qos: .userInitiated).async {
      let status = AppRelease.inspect(app)
      DispatchQueue.main.async { [weak self] in
        guard let self else { return }
        defer { self.checkingVersion = false }
        NSApp.activate(ignoringOtherApps: true)
        let response = self.versionAlert(status).runModal()
        if response == .alertSecondButtonReturn {
          NSWorkspace.shared.open(Self.projectPage)
        } else if response == .alertThirdButtonReturn {
          self.verificationDetails(status).runModal()
        }
      }
    }
  }

  func freeNotice() -> NSAlert {
    let alert = NSAlert()
    alert.messageText = "你好呀，我是咕咕嘎嘎！"
    alert.informativeText = """
      这个版本的桌宠可以免费下载，不需要激活码。

      如果有人向你收费出售这个版本，请先到项目主页核对。请勿倒卖或打包收费。

      github.com/gertrude-gtr/gugugaga-mac
      """
    alert.addButton(withTitle: "知道啦")
    alert.addButton(withTitle: "前往 GitHub")
    return alert
  }

  func showFreeNoticeIfNeeded(
    present: (NSAlert) -> NSApplication.ModalResponse = {
      NSApp.activate(ignoringOtherApps: true)
      return $0.runModal()
    }
  ) {
    guard !prefs.bool(forKey: Self.noticeKey) else { return }
    let result = present(freeNotice())
    prefs.set(true, forKey: Self.noticeKey)
    if result == .alertSecondButtonReturn {
      NSWorkspace.shared.open(Self.projectPage)
    }
  }
  private func loadArt(package: PetPackage?) {
    if let package {
      view.atlas = Atlas(package: package, pixelHeight: pixelHeight)
    } else {
      view.atlas = Atlas(
        Bundle.main.resourceURL!.appendingPathComponent(pet.kind.artFolder),
        pixelHeight: pixelHeight, kind: pet.kind)
    }
    item.button?.image = view.atlas.icon(width: 22)
    item.button?.toolTip = "咕咕嘎嘎 · " + (package?.originLabel ?? "内置") + " · " + pet.kind.name
    if hidden || covered { view.atlas.clear() }
  }

  func switchPet(to kind: PetKind, package: PetPackage? = nil) {
    guard kind.manifest?.id == package?.manifest.id, kind != pet.kind || package != nil else { return }
    cancelPointerPlay()
    allowAutoRide = false
    startMouse = nil
    sound?.stop()
    sound = nil
    save()
    let x = pet.point.x
    let height = pet.h
    view.releasePose()
    view.atlas.clear()
    pet = store.load(kind, bounds: screen.visibleFrame, size: height)
    pet.point.x = x
    pet.reset(screen.visibleFrame)
    loadArt(package: package)
    demo?.close()
    demo = nil
    lastSleepTick = 0
    followUntil = 0
    if !hidden { refresh() }
    if playing { pet.greet() }
    save()
    lastTime = now
    nextSave = now + 25
    draw()
    scheduleTicks()
  }

  private func characterMenu() -> NSMenuItem {
    let root = NSMenuItem(title: "切换桌宠", action: nil, keyEquivalent: "")
    let menu = NSMenu()
    for kind in PetKind.builtIns {
      menu.addItem(
        petChoice(kind.name, source: "内置", checked: pet.kind == kind) { [unowned self] in
          switchPet(to: kind)
        })
    }
    addPackages(to: menu)
    root.submenu = menu
    return root
  }

  func applicationDidChangeScreenParameters(_ notification: Notification) {
    guard started, let primary = NSScreen.main else { return }
    cancelPointerPlay()
    screen =
      NSScreen.screens.first(where: {
        $0.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber == screenId
      }) ?? primary
    pet.reset(screen.visibleFrame)
    updateScale()
    nextScan = 0
  }
  private func updateScale() {
    guard view.atlas.pixelHeight != pixelHeight else { return }
    view.atlas.resize(to: pixelHeight)
    view.releasePose()
  }
  func save() {
    guard started else { return }
    store.save(pet)
    prefs.set(Int(pet.h), forKey: "height")
    prefs.set(!hideFull, forKey: "showFull")
    prefs.set(!quiet, forKey: "sounds")
  }
  func applicationWillTerminate(_ n: Notification) {
    if testing {
      prefs.removePersistentDomain(forName: smokeSuite)
      try? FileManager.default.removeItem(at: library.directory)
    } else { save() }
  }
  func refresh() {
    let demoID = demo.flatMap { $0.isVisible && !$0.isMiniaturized ? $0.windowNumber : nil }
    let result = Desktop.scan(on: screen, testWindow: demoID)
    if screen.visibleFrame != pet.bounds && startMouse == nil { pet.reset(screen.visibleFrame) }
    if let prior = pet.route?.ledge, let front = result.windows.first,
      prior.id == front.id, prior.box != front.box
    {
      followUntil = now + 0.5
    }
    pet.updateWindows(result.windows)
    if result.fullscreen && !fullscreen { pet.suspendAttention() }
    fullscreen = result.fullscreen
    if fullscreen { cancelPointerPlay() }
    covered = hideFull && fullscreen && startMouse == nil
    nextScan = now + scanDelay
  }
  func draw(pointer: CGPoint? = nil) {
    if !playing { sound?.stop() }
    if hidden || covered {
      if panel.isVisible { panel.orderOut(nil) }
      return
    }
    view.paint(pet.look, bounds: pet.bounds, height: pet.h)
    if !panel.isVisible { panel.orderFrontRegardless() }
    updateHitTest(pointer ?? NSEvent.mouseLocation)
  }
  private func updateHitTest(_ pointer: CGPoint) {
    let ignores = pass || (startMouse == nil && !view.containsScreenPoint(pointer))
    if panel.ignoresMouseEvents != ignores { panel.ignoresMouseEvents = ignores }
  }
  func scheduleTicks() {
    if hidden {
      ticker?.invalidate()
      ticker = nil
      return
    }
    let interval: TimeInterval
    if covered {
      interval = 0.5
    } else {
      // An asleep pet still needs quick transparent pixel hit testing.
      let pointerRate = pass ? 0.0 : (pet.nearMouse ? 30.0 : 12.0)
      interval = 1.0 / max(pointerRate, paused ? 2 : pet.cadence)
    }
    if let ticker, ticker.isValid, abs(ticker.timeInterval - interval) < 0.0001 { return }
    ticker?.invalidate()
    let timer = Timer(timeInterval: interval, repeats: true) { [weak self] _ in self?.step() }
    timer.tolerance = interval * 0.08
    RunLoop.main.add(timer, forMode: .common)
    ticker = timer
  }
  func step() {
    defer { scheduleTicks() }
    let time = now
    if time - lastTime > 2 {
      pet.suspendAttention()
      pet.syncTime(to: Date())
    }
    let elapsed = min(max(0.067, (ticker?.timeInterval ?? 0) * 1.5), max(0, time - lastTime))
    lastTime = time
    let previousMode = pet.mode
    let wasCovered = covered
    if !hidden && time >= nextScan { refresh() }
    if time >= nextSave {
      save()
      nextSave = time + 25
    }
    if hidden || covered {
      draw()
      return
    }
    var p = NSEvent.mouseLocation
    if playing && (startMouse == nil || pet.mode == .carried) {
      var dt = wasCovered || previousMode != pet.mode ? 0 : elapsed
      if ride == nil {
        let allowFlop = !pass && !fullscreen && time >= armedUntil && NSEvent.pressedMouseButtons == 0
        pet.observePointer(p, elapsed: dt, allowFlop: allowFlop, trackActivity: !pass && !fullscreen)
      }
      if pet.cadence == 2 {
        lastSleepTick += dt
        if lastSleepTick < 0.49 {
          updateHitTest(p)
          return
        }
        dt = lastSleepTick
      }
      lastSleepTick = 0
      let mode = pet.mode
      let before = pet.t
      pet.tick(dt, waitingForClick: time < armedUntil)
      if pet.mode != mode {
        sound?.stop()
        if mode == .idle && pet.mode == .act(.steal) && allowAutoRide && !pet.busy {
          beginRide(at: p)
        }
      } else if !quiet, let line = pet.voiceLine(since: before) {
        speak(line)
      }
      if ride != nil { p = updateRide() }
    }
    draw(pointer: p)
  }
  func press(_ p: CGPoint) {
    guard playing && !pass else { return }
    ride = nil
    startMouse = p
    pressedProp = view.target(at: p)
    lastMouse = p
    lastDrag = now
    speed = 0
    var base = pet.point
    if pet.scene != nil {
      let a = pet.look
      base = CGPoint(x: a.x, y: a.y)
    }
    anchor = CGPoint(x: p.x - base.x, y: p.y - base.y)
  }
  func move(_ p: CGPoint) {
    guard let first = startMouse, pet.mode == .carried || hypot(p.x - first.x, p.y - first.y) > 4
    else { return }
    if let other = NSScreen.screens.first(where: { $0.frame.contains(p) }), other != screen {
      screen = other
      updateScale()
    }
    let time = now
    speed = (p.x - lastMouse.x) / max(0.01, time - lastDrag)
    lastMouse = p
    lastDrag = time
    if pet.mode != .carried { sound?.stop() }
    armedUntil = 0
    pet.carry(to: CGPoint(x: p.x - anchor.x, y: p.y - anchor.y), on: screen.visibleFrame)
    draw()
  }
  func release(_ p: CGPoint) {
    guard startMouse != nil else { return }
    defer {
      lastTime = now
      scheduleTicks()
    }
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
    } else if now < armedUntil && pet.mode == .idle && !fullscreen && view.containsScreenPoint(p) {
      armedUntil = 0
      pet.request(.steal)
      beginRide(at: p)
    } else {
      let comfort = pet.needsComfort
      pet.touch(head: anchor.y > pet.h * 0.73, target: pressedProp)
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
    cancelPointerPlay()
    sound?.stop()
    pet.syncTime(to: Date())
    startMouse = nil
    hidden = false
    paused = false
    nextScan = 0
    lastTime = now
    scheduleTicks()
  }
  func showDemo() {
    wake()
    let window = DemoWindow(area: screen.visibleFrame, h: pet.h, icon: view.atlas.icon(width: 54))
    demo?.close()
    demo = window
    // Don't sample a scaled presentation frame halfway through the system's
    // window-opening animation during the movement regression test.
    if testing { window.animationBehavior = .none }
    window.orderFrontRegardless()
    let ledge = Ledge(id: window.windowNumber, box: window.frame)
    if let plan = pet.bestRoute([ledge]) { pet.climb(plan) }
    nextScan = now + 0.36
    draw()
  }
  func usePersonalVoice(_ enabled: Bool) {
    sound?.stop()
    sound = nil
    prefs.set(enabled, forKey: voiceKey)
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
      if try VoicePicker(clip: clip).choose(for: pet.kind.name, destination: voiceURL) {
        usePersonalVoice(true)
      }
    } catch {
      NSAlert(error: error).runModal()
    }
  }
  func voiceMenu() -> NSMenuItem {
    let root = NSMenuItem(title: "音源", action: nil, keyEquivalent: "")
    let menu = NSMenu()
    menu.addItem(
      MenuCommand(pet.kind.manifest == nil ? "内置语气" : (view.atlas.package?.voice == nil ? "无声" : "角色包原声"), checked: !customVoice) { [unowned self] in
        usePersonalVoice(false)
      })
    if FileManager.default.fileExists(atPath: voiceURL.path) {
      menu.addItem(
        MenuCommand("本地录音", checked: customVoice) { [unowned self] in
          usePersonalVoice(true)
        })
    }
    menu.addItem(.separator())
    menu.addItem(MenuCommand("导入本地音源…") { [unowned self] in selectVoiceFile() })
    root.submenu = menu
    return root
  }
  func habitsMenu() -> NSMenuItem {
    let root = NSMenuItem(title: "她的小习惯", action: nil, keyEquivalent: "")
    let menu = NSMenu()
    let h = pet.memory.habits
    let lines = [
      "现在的性格 · " + h.character + ((h.alertness ?? 0) >= 2 ? "，会装睡" : ""),
      "常待的地方 · " + h.preferredSpot,
      "最受欢迎 · " + (h.favorite?.rawValue ?? "还在观察"),
      "你的作息 · " + pet.rhythmSummary,
    ]
    for line in lines { menu.addItem(withTitle: line, action: nil, keyEquivalent: "") }
    menu.addItem(.separator())
    menu.addItem(
      MenuCommand("重置性格与记忆…") { [unowned self] in
        let alert = NSAlert()
        alert.messageText = "重新认识\(pet.kind.name)？"
        alert.informativeText = "只重置当前这只的性格、心情、互动记录、作息和偏好。大小、音源和静音设置都会保留。此操作无法撤销。"
        alert.addButton(withTitle: "取消")
        alert.addButton(withTitle: "重置")
        if alert.runModal() == .alertSecondButtonReturn {
          pet.forgetInteractions()
          save()
        }
      })
    root.submenu = menu
    return root
  }
  func fill(_ m: NSMenu) {
    m.removeAllItems()
    let status = pet.feeling
    let info = NSMenuItem(title: pet.kind.name + "  ·  " + status, action: nil, keyEquivalent: "")
    m.addItem(info)
    m.addItem(characterMenu())
    let intensity = NSMenuItem(title: "调皮程度", action: nil, keyEquivalent: "")
    let levels = NSMenu()
    for level in MischiefLevel.allCases {
      let choice = MenuCommand(level.title, checked: pet.level == level) { [unowned self] in
        pet.level = level
        save()
      }
      choice.toolTip = level.hint
      levels.addItem(choice)
    }
    intensity.submenu = levels
    m.addItem(intensity)
    m.addItem(playMenu())
    m.addItem(settingsMenu())
    m.addItem(.separator())
    m.addItem(
      MenuCommand(paused ? "继续活动" : "暂停活动") { [unowned self] in
        cancelPointerPlay()
        paused.toggle()
        if !paused { pet.syncTime(to: Date()) }
        if paused {
          pet.suspendAttention()
          draw()
        }
        lastTime = now
        scheduleTicks()
      })
    m.addItem(
      MenuCommand(hidden ? "显示咕咕嘎嘎" : "暂时隐藏") { [unowned self] in
        cancelPointerPlay()
        hidden.toggle()
        if hidden {
          pet.suspendAttention()
          sound?.stop()
          sound = nil
          save()
          view.releasePose()
          view.atlas.clear()
        } else {
          pet.syncTime(to: Date())
          refresh()
        }
        lastTime = now
        nextScan = 0
        draw()
        scheduleTicks()
      })
    m.addItem(.separator())
    m.addItem(MenuCommand("退出咕咕嘎嘎") { NSApp.terminate(nil) })
  }

  private func showPrank(_ trick: Prank) {
    wake()
    pet.requestPrank()
    pet.playPrank(trick)
    draw()
    scheduleTicks()
  }

  private func playMenu() -> NSMenuItem {
    let root = NSMenuItem(title: "陪我玩", action: nil, keyEquivalent: "")
    let menu = NSMenu()
    let tricks = NSMenuItem(title: "恶作剧", action: nil, keyEquivalent: "")
    let submenu = NSMenu()
    menu.addItem(MenuCommand("随机来一个") { [unowned self] in
      if let next = pet.level.repertoire.filter({ pet.mode != .stunt($0) }).randomElement() {
        showPrank(next)
      }
    })
    for trick in Prank.allCases {
      let choice = MenuCommand(trick.rawValue, checked: pet.mode == .stunt(trick)) { [unowned self] in
        showPrank(trick)
      }
      let active = pet.playful && pet.level.rawValue >= trick.level.rawValue
      choice.toolTip = trick.level.title + " · " + (active ? "会主动玩" : "仅点播")
      submenu.addItem(choice)
    }
    tricks.submenu = submenu
    menu.addItem(tricks)
    let play = NSMenuItem(title: "表演一下", action: nil, keyEquivalent: "")
    let gags = NSMenu()
    let sneak = MenuCommand("偷偷搞事") { [unowned self] in
      wake()
      pet.startSneak()
      draw()
      scheduleTicks()
    }
    sneak.toolTip = "鼠标靠近她会装乖。移开等她偷看，再靠近就能抓包。不会移动真实鼠标。"
    gags.addItem(sneak)
    for gag in pet.kind.acts {
      gags.addItem(
        MenuCommand(gag.rawValue) { [unowned self] in
          wake()
          pet.request(gag)
          draw()
          scheduleTicks()
        })
    }
    if let m = pet.kind.manifest {
      let fallback = ["tap": "点一下", "doubleTap": "连点两下", "pat": "摸摸头", "tease": "逗一逗", "greet": "打招呼"]
      for key in PetManifest.actions {
        guard let clip = m.clips[key] else { continue }
        gags.addItem(MenuCommand(clip.title ?? fallback[key] ?? key) { [unowned self] in
          wake()
          pet.requestPrank()
          pet.playRoutine(key)
          draw()
          scheduleTicks()
        })
      }
    }
    play.submenu = gags
    menu.addItem(play)
    menu.addItem(.separator())
    menu.addItem(
      MenuCommand("爬到窗沿上") { [unowned self] in
        wake()
        refresh()
        if let plan = pet.bestRoute(pet.ledges) { pet.climb(plan) } else { showDemo() }
      })
    menu.addItem(MenuCommand("打开练习窗台") { [unowned self] in showDemo() })
    if pet.route != nil {
      menu.addItem(
        MenuCommand("跳下来") { [unowned self] in
          wake()
          pet.drop()
        })
    }
    root.submenu = menu
    return root
  }

  private func settingsMenu() -> NSMenuItem {
    let root = NSMenuItem(title: "设置", action: nil, keyEquivalent: "")
    let m = NSMenu()
    m.addItem(MenuCommand("自动恶作剧", checked: pet.playful) { [unowned self] in
      pet.playful.toggle()
      save()
    })
    m.addItem(habitsMenu())
    if pet.kind.manifest == nil { m.addItem(pointerMenu()) }
    m.addItem(.separator())
    let sizes = NSMenuItem(title: "桌宠大小", action: nil, keyEquivalent: "")
    let choices = NSMenu()
    for size in [108, 144, 192] {
      choices.addItem(
        MenuCommand("\(size) pt", checked: Int(pet.h) == size) { [unowned self] in
          cancelPointerPlay()
          pet.h = CGFloat(size)
          updateScale()
          pet.reset(screen.visibleFrame)
          draw()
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
        if quiet {
          sound?.stop()
          sound = nil
        } else {
          speak(.hello)
        }
      })
    m.addItem(voiceMenu())
    m.addItem(
      MenuCommand("全屏时隐藏", checked: hideFull) { [unowned self] in
        hideFull.toggle()
        nextScan = 0
        save()
      })
    m.addItem(
      MenuCommand("鼠标穿透", checked: pass) { [unowned self] in
        cancelPointerPlay()
        pass.toggle()
        pet.suspendAttention()
        updateHitTest(NSEvent.mouseLocation)
        scheduleTicks()
      })
    m.addItem(
      MenuCommand("回到鼠标所在屏幕") { [unowned self] in
        wake()
        pass = false
        screen =
          NSScreen.screens.first(where: { $0.frame.contains(NSEvent.mouseLocation) }) ?? NSScreen
          .main!
        pet.point.x = screen.visibleFrame.midX
        updateScale()
        pet.reset(screen.visibleFrame)
      })
    m.addItem(.separator())
    m.addItem(MenuCommand("关于咕咕嘎嘎…") { [unowned self] in showAbout() })
    root.submenu = m
    return root
  }
}
let app = NSApplication.shared
let companion = Companion()
app.setActivationPolicy(.accessory)
app.delegate = companion
app.run()
