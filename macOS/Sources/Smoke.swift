import AppKit

extension Companion {
  func smokeTest() {
    showDemo()
    ticker?.invalidate()
    afterUpdate { [self] in
      guard let demo else { fail("No window") }
      refresh()
      guard pet.ledges.first?.id == demo.windowNumber, let plan = pet.bestRoute(pet.ledges) else {
        fail("Cannot attach to exercise window: \(demo.frame) vs \(pet.bounds)")
      }
      pet.climb(plan)
      for _ in 0..<1800 where pet.mode != .sit {
        pet.tick(1.0 / 60)
        draw()
      }
      guard pet.mode == .sit && panel.isVisible else { fail("Not seated") }
      let y = pet.point.y
      let top = demo.frame.maxY
      demo.setFrameOrigin(CGPoint(x: demo.frame.minX + 12, y: demo.frame.minY - 16))
      afterUpdate { [self] in
        refresh()
        // Verify the actual AppKit displacement, even when the OS adjusts the requested frame.
        let change = demo.frame.maxY - top
        guard change < -8, pet.mode == .sit, abs(pet.point.y - y - change) < 1.1 else {
          fail(
            "Follow: \(pet.mode) pet=\(pet.point.y - y) window=\(change) top=\(top) ledge=\(plan.ledge.box.maxY)"
          )
        }
        print("PASS · window moved \(change) pt, pet followed \(pet.point.y - y) pt")
        demo.orderOut(nil)
        afterUpdate { [self] in
          refresh()
          guard pet.mode == .fall else { fail("Expected fall, got \(pet.mode)") }
          var testedShoe = false
          for _ in 0..<640 where pet.mode != .idle {
            pet.tick(1.0 / 60)
            draw()
            if !testedShoe, pet.t > 1.4, let shoe = pet.look.shoe {
              checkComposition()
              guard view.containsScreenPoint(shoe.center) else { fail("Shoe does not register") }
              let gap = CGPoint(x: (pet.point.x + 3 * shoe.center.x) / 4, y: shoe.center.y)
              guard !view.containsScreenPoint(gap) else { fail("Gap swallows clicks") }
              press(shoe.center)
              release(shoe.center)
              guard pet.look.pose == .wipe else { fail("Shoe click does not comfort") }
              testedShoe = true
            }
          }
          guard testedShoe && pet.mode == .idle else { fail("Not on ground") }
          guard view.containsScreenPoint(CGPoint(x: pet.point.x, y: pet.point.y + pet.h * 0.54))
          else {
            fail("Centre not clickable")
          }
          guard !view.containsScreenPoint(CGPoint(x: panel.frame.minX + 1, y: panel.frame.minY + 1))
          else { fail("Corner hit") }
          for gag in PetKind.baby.acts {
            pet.perform(gag)
            var checked = false
            for _ in 0..<300 where pet.mode != .idle {
              pet.tick(1.0 / 30)
              draw()
              if !checked && (gag == .pig ? pet.t > 2.86 : pet.t > 0.51) {
                checkComposition()
                checked = true
              }
            }
            guard pet.mode == .idle else { fail("stuck in \(gag)") }
          }
          print(
            "PASS · AppKit, shoe, click-through, comfort, windows, \(PetKind.baby.acts.count) gags")
          checkMenus()
          NSApp.terminate(nil)
        }
      }
    }
  }
  // Compare the composited layer pixels against the same artwork rendered by
  // the offline video path. Both buffers contain only our own pet.
  private func checkComposition() {
    let frame = panel.frame
    let width = Int(frame.width)
    let height = Int(frame.height)
    func pixels(_ draw: (CGContext) -> Void) -> [UInt8] {
      let ctx = CGContext(
        data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 4 * width,
        space: CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
      draw(ctx)
      return Array(
        UnsafeBufferPointer(
          start: ctx.data!.assumingMemoryBound(to: UInt8.self),
          count: width * height * 4))
    }
    var look = pet.look
    look.x = look.x.rounded()
    look.y = look.y.rounded()
    let actual = pixels { view.layer!.render(in: $0) }
    let expected = pixels { ctx in
      ctx.translateBy(x: -frame.minX, y: -frame.minY)
      view.atlas.paint(look, in: ctx)
    }
    var area = 0
    var error = 0
    for index in stride(from: 0, to: expected.count, by: 4) {
      if expected[index + 3] > 50 { area += 1 }
      if abs(Int(expected[index + 3]) - Int(actual[index + 3])) > 80
        || abs(Int(expected[index]) - Int(actual[index])) > 80
      {
        error += 1
      }
    }
    guard area > 200 && error * 12 < area else {
      fail("Layer composition for \(look.pose): \(error) mismatched pixels, area \(area)")
    }
  }
  private func checkMenus() {
    var notices = 0
    func dismiss(_ intro: NSAlert) -> NSApplication.ModalResponse {
      guard intro.informativeText.contains("免费下载"),
        intro.informativeText.contains(Self.projectPage.host! + Self.projectPage.path),
        intro.buttons.map(\.title) == ["知道啦", "前往 GitHub"]
      else { fail("Free edition notice") }
      notices += 1
      return .alertFirstButtonReturn
    }
    showFreeNoticeIfNeeded(present: dismiss)
    showFreeNoticeIfNeeded(present: dismiss)
    guard notices == 1 else { fail("Notice should appear once") }
    let actual = AppRelease.inspect(Bundle.main.bundleURL)
    let signed = FileManager.default.fileExists(atPath:
      Bundle.main.bundleURL.appendingPathComponent(AppRelease.receipt).path)
    guard actual == (signed ? .verified : .unsigned) else { fail("App release signature") }
    for status in [AppRelease.Status.verified, .unsigned, .invalid] {
      let alert = versionAlert(status)
      alert.layout()
      guard alert.messageText.contains(Bundle.main.infoDictionary!["CFBundleShortVersionString"] as! String),
        let stack = alert.accessoryView as? NSStackView, stack.frame.height > 28,
        let heading = stack.arrangedSubviews.first as? NSStackView,
        (heading.arrangedSubviews.last as? NSTextField)?.stringValue == status.rawValue,
        alert.informativeText.contains("免费"),
        alert.buttons.map(\.title) == ["好", "前往 GitHub", "验证详情…"],
        verificationDetails(status).messageText == status.rawValue,
        verificationDetails(status).informativeText.contains(AppRelease.publisher)
      else { fail("About panel or verification details") }
    }
    print("PASS · free notice once, About, release states and details · \(actual.rawValue)")
    func select(_ title: String, in submenu: String? = nil) {
      let menu = NSMenu()
      fill(menu)
      guard let settings = menu.item(withTitle: "设置")?.submenu,
        let play = menu.item(withTitle: "陪我玩")?.submenu,
        let levels = menu.item(withTitle: "调皮程度")?.submenu,
        settings.item(withTitle: "关于咕咕嘎嘎…") != nil,
        levels.items.map(\.title) == MischiefLevel.allCases.map(\.title),
        levels.items.filter({ $0.state == .on }).map(\.title) == [pet.level.title],
        settings.item(withTitle: "她的小习惯")?.submenu?.items.contains(where: {
          $0.title == "你的作息 · " + pet.rhythmSummary
        }) == true,
        menu.items.filter({ $0 is MenuCommand || $0.hasSubmenu }).count == 7
      else { fail("Compact menu, levels or habit summary") }
      let choices = submenu.flatMap { name in
        [menu,play,settings].compactMap { $0.item(withTitle:name)?.submenu }.first
      } ?? menu
      guard let command = choices.item(withTitle: title) as? MenuCommand else { fail(title) }
      command.runCommand()
    }
    func checkPranks() {
      let panelBefore = panel
      let start = pet.point
      for trick in Prank.allCases {
        select(trick.rawValue, in: "恶作剧")
        pet.tick(trick == .rocket ? 1.65 : 3.0)
        draw()
        checkComposition()
        guard pet.mode == .stunt(trick), panel === panelBefore, ride == nil else {
          fail("Unexpected window or real cursor in prank")
        }
        let a = pet.look
        let props = a.props.filter { $0.target != nil }
        let blank = CGPoint(x: a.x, y: pet.bounds.minY + 1.85 * pet.h)
        guard !view.containsScreenPoint(blank) else { fail("Transparent area blocks desktop") }
        if trick == .rocket {
          guard let puff = a.props.first, !view.containsScreenPoint(puff.center) else {
            fail("Exhaust should be click-through")
          }
        } else if trick.targets > 0 {
          guard props.count == trick.targets else { fail("Wrong prop count") }
          for prop in props {
            let p = prop.center
            guard view.containsScreenPoint(p), view.target(at: p) == prop.target else {
              fail("Missing prop hit for \(pet.kind.name)")
            }
            press(p)
            release(p)
            // The folder can cover an opaque part of the pet.
            guard view.target(at:p) == nil, trick == .folder || !view.containsScreenPoint(p)
            else { fail("Dismissed prop still clickable") }
            if trick == .twins { break }
          }
        }
        if trick.targets > 0 && trick != .twins {
          guard pet.scene?.cleared == true else { fail("Lost prop click") }
        } else {
          let body = CGPoint(x: a.x, y: a.y + a.size * 0.44)
          guard view.containsScreenPoint(body) else { fail("Cannot catch pet") }
          press(body)
          release(body)
          guard pet.scene?.caught != nil else { fail("Missed real pet") }
        }
        pet.tick(2.4)
        draw()
        guard pet.mode == .idle, pet.look.props.isEmpty else { fail("Prank cleanup") }
        checkComposition()
      }
      pet.point = start
      pet.reset(pet.bounds)
      draw()
      print("PASS · \(pet.kind.name) menu, prank layers, click-through, catch and cleanup")
    }
    for size in [192, 108, 144] {
      select("\(size) pt", in: "桌宠大小")
      guard pet.h == CGFloat(size), view.atlas.pixelHeight == pixelHeight,
        view.containsScreenPoint(CGPoint(x: pet.point.x, y: pet.point.y + pet.h * 0.54))
      else { fail("Hit region after resize") }
      checkComposition()
    }
    select("暂停活动")
    let time = pet.clock
    step()
    guard paused && time == pet.clock else { fail("Pause") }
    select("继续活动")
    select("鼠标穿透", in: "设置")
    guard pass && panel.ignoresMouseEvents else { fail("Pass-through") }
    select("鼠标穿透", in: "设置")
    select("暂时隐藏")
    guard hidden && !panel.isVisible && ticker == nil && view.atlas.cachedBytes == 0 else {
      fail("Hidden timer or sprites")
    }
    select("显示咕咕嘎嘎")
    guard playing && panel.isVisible && ticker?.isValid == true else { fail("Resume") }
    select("自动恶作剧", in: "设置")
    guard !pet.playful else { fail("Calm setting") }
    for level in [MischiefLevel.wild,.gentle,.playful] {
      select(level.title, in:"调皮程度")
      guard pet.level == level && !pet.playful else { fail("Level toggled automatic pranks") }
      select("随机来一个", in:"陪我玩")
      guard let trick = pet.scene?.trick, level.repertoire.contains(trick) else { fail("Out-of-tier random choice") }
    }
    select("自动恶作剧", in: "设置")
    select("偷偷搞事", in: "表演一下")
    pet.observePointer(CGPoint(x: pet.point.x - 3 * pet.h, y: pet.point.y), elapsed: 0.05)
    pet.tick(0.05)
    pet.observePointer(CGPoint(x: pet.point.x, y: pet.point.y + 0.6 * pet.h), elapsed: 0.05)
    pet.tick(0.05)
    draw()
    checkComposition()
    guard pet.plan?.phase == .innocent && ride == nil && !pet.realPointerAct else {
      fail("Sneak reaction or pointer isolation")
    }
    pet.touch(head: false)
    guard pet.mode == .act(.busted) && pet.plan == nil else { fail("Sneak catch") }
    print("PASS · sneak menu, startled pose and catching without pointer control")
    select(Gag.steal.rawValue, in: "表演一下")
    for _ in 0..<170 { pet.tick(1 / 60) }
    draw()
    let tap = CGPoint(x: pet.point.x, y: pet.point.y + pet.h * 0.56)
    guard view.containsScreenPoint(tap) else { fail("Hiding pose cannot be tapped") }
    press(tap)
    release(tap)
    guard pet.mode == .act(.busted) && pet.look.pose == .caught else { fail("Missed catch") }
    checkComposition()
    print("PASS · 7 menu entries, 3 levels, opt-out, random choice and catching the cursor thief")
    checkPranks()
    guard !allowAutoRide && ride == nil else { fail("Pointer play must be opt-in") }
    select("抢一次（15 秒内点她）", in: "真抢鼠标")
    guard armedUntil > now && pet.mode == .idle else { fail("Not armed for one click") }
    let point = CGPoint(x: pet.point.x, y: pet.point.y + pet.h * 0.65)
    press(point)
    release(point)
    guard ride != nil && pet.realPointerAct && armedUntil == 0 else { fail("No real pointer act") }
    for _ in 0..<98 { pet.tick(1 / 60) }
    draw()
    checkComposition()
    // Smoke tests always exercise a dry run; no system cursor calls.
    _ = updateRide()
    guard ride == nil else { fail("Test must never move the cursor") }
    select("允许她主动抢（本次运行）", in: "真抢鼠标")
    guard allowAutoRide else { fail("Auto ride switch") }
    select("允许她主动抢（本次运行）", in: "真抢鼠标")
    select(Gag.steal.rawValue, in: "表演一下")
    guard !pet.realPointerAct && !allowAutoRide else { fail("Normal trick must remain a prop") }
    select("抢一次（15 秒内点她）", in: "真抢鼠标")
    select("暂停活动")
    guard armedUntil == 0 && ride == nil else { fail("Pause did not cancel pointer play") }
    select("继续活动")
    print("PASS · single click, dry-run pointer act, cancel, opt-in and regular trick")
    select(Gag.phone.rawValue, in: "表演一下")
    guard pet.mode == .act(.phone) && pet.memory.habits.bias(for: .phone) > 0 else {
      fail("Requested gag feedback")
    }
    print("PASS · sizes, pause, pass-through, hide, resume and preferences")
    select(MischiefLevel.wild.title, in: "调皮程度")
    select("允许她主动抢（本次运行）", in: "真抢鼠标")
    select("抢一次（15 秒内点她）", in: "真抢鼠标")
    let released = { [weak oldAtlas = view.atlas, weak oldPet = pet] in
      oldAtlas == nil && oldPet == nil
    }
    let oldPanel = panel
    let oldBias = pet.memory.habits.bias(for: .phone)
    select("内置 · 嘎嘎企鹅", in: "切换桌宠")
    guard pet.kind == .penguin && pet.level == .playful && released(),
      panel === oldPanel, ride == nil && armedUntil == 0 && !allowAutoRide,
      pet.memory.habits.bias(for: .phone) == 0,
      pet.mode == .act(.flap)
    else { fail("Character switch retained old resources or crossed settings") }
    for gag in pet.kind.acts {
      select(gag.rawValue, in: "表演一下")
      let count = gag == .tumble ? 84 : 30
      for _ in 0..<count {
        pet.tick(1 / 30)
        draw()
      }
      checkComposition()
    }
    select("摔个屁股墩", in: "表演一下")
    for _ in 0..<180 where !(pet.needsComfort && pet.t > 1.2) { pet.tick(1 / 60) }
    draw()
    guard let lost = pet.look.shoe, view.containsScreenPoint(lost.center) else {
      fail("Penguin flipper")
    }
    press(lost.center)
    release(lost.center)
    guard pet.look.pose == .wipe else { fail("Flipper tap failed to comfort") }
    select("戴耳机摸鱼", in: "表演一下")
    for _ in 0..<151 { pet.tick(1 / 30) }
    draw()
    guard pet.look.pose == .loaf else { fail("Resting penguin") }
    checkComposition()
    print("PASS · plush penguin, flipper click, headphones and resting pose")
    checkPranks()
    let bias = pet.memory.habits.bias(for: .snack)
    guard bias > 0 else { fail("Missing penguin feedback") }
    select("暂停活动")
    select("内置 · 咕咕宝宝", in: "切换桌宠")
    guard paused, pet.kind == .baby, pet.level == .wild, pet.memory.habits.bias(for: .phone) == oldBias,
      pet.memory.habits.bias(for: .snack) == 0
    else { fail("Baby memory not restored") }
    select("继续活动")
    select("暂时隐藏")
    select("内置 · 嘎嘎企鹅", in: "切换桌宠")
    guard hidden, !panel.isVisible, ticker == nil, view.atlas.cachedBytes == 0,
      pet.memory.habits.bias(for: .snack) == bias
    else { fail("Hidden switch or penguin feedback") }
    select("显示咕咕嘎嘎")
    guard panel.isVisible, pet.kind == .penguin else { fail("Penguin resume") }
    checkComposition()
    print(
      "PASS · one panel, old atlas released, separate memories, switch while armed/paused/hidden")

    if let index = CommandLine.arguments.firstIndex(of: "--test-pet"),
       CommandLine.arguments.indices.contains(index + 1) {
      let file = URL(fileURLWithPath: CommandLine.arguments[index + 1])
      do {
        let pack = try PetPackage(contentsOf: file)
        try install(pack, replacing: false)
        let name = pack.originLabel + " · " + pack.manifest.name
        guard panel === oldPanel, pet.kind.manifest?.id == pack.manifest.id,
          library.restored()?.manifest.id == pack.manifest.id,
          let action = pack.manifest.clips["tap"]?.title
        else { fail("Imported pet not active") }
        let menu = NSMenu()
        fill(menu)
        let imports = menu.item(withTitle: "切换桌宠")?.submenu
        guard menu.item(withTitle: "设置")?.submenu?.item(withTitle: "真抢鼠标") == nil,
          imports?.item(withTitle: name)?.state == .on,
          imports?.item(withTitle: "导入角色包…") != nil,
          imports?.item(withTitle: "导出当前角色包…") != nil
        else { fail("Package menu") }
        select(action, in: "表演一下")
        var frames = Set<Int>()
        for _ in 0..<180 where pet.mode != .idle {
          frames.insert(pet.look.tile!)
          draw()
          checkComposition()
          pet.tick(1.0 / 60)
        }
        guard pet.mode == .idle, frames.count == 12 else { fail("Incomplete Pip animation") }
        draw()
        let center = CGPoint(x: pet.point.x, y: pet.point.y + pet.h * 0.35)
        guard view.containsScreenPoint(center) else { fail("Imported hit test") }
        press(center)
        release(center)
        guard pet.mode == .routine("tap") else { fail("Tap on imported pet") }
        checkPranks()
        select("192 pt", in: "桌宠大小")
        checkComposition()
        select("暂时隐藏")
        guard view.atlas.cachedBytes == 0 else { fail("Package cache on hide") }
        select("显示咕咕嘎嘎")
        let oldGone = { [weak atlas = view.atlas] in atlas == nil }
        select("内置 · 咕咕宝宝", in: "切换桌宠")
        guard oldGone() && pet.kind == .baby else { fail("Package retained") }
        select(name, in: "切换桌宠")
        try install(pack, replacing: true)
        try uninstall(pack.manifest.id)
        guard pet.kind == .baby && library.names.isEmpty && library.restored() == nil
        else { fail("Package uninstall") }
        print("PASS · \(name) · import, native 12-frame playback, menu, hit test, resize, release, reload, update, uninstall")
      } catch { fail("Package test failed: \(error)") }
    }
  }
  private func afterUpdate(_ block: @escaping () -> Void) {
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.28, execute: block)
  }
  private func fail(_ reason: String) -> Never {
    FileHandle.standardError.write(Data(("Smoke failure: " + reason + "\n").utf8))
    exit(2)
  }
}
