import AppKit

extension Companion {
  func pointerMenu() -> NSMenuItem {
    let root = NSMenuItem(title: "真抢鼠标", action: nil, keyEquivalent: "")
    let menu = NSMenu()
    menu.autoenablesItems = false
    let armed = now < armedUntil
    let once = MenuCommand(armed ? "取消这一次" : "抢一次（15 秒内点她）") { [unowned self] in
      if armed {
        cancelPointerPlay()
        return
      }
      guard playing && !pass && !fullscreen && startMouse == nil else { return }
      sound?.stop()
      pet.reset(screen.visibleFrame)
      armedUntil = now + 15
      lastTime = now
      draw()
      scheduleTicks()
    }
    once.isEnabled = armed || (playing && !pass && !fullscreen)
    menu.addItem(once)
    menu.addItem(
      MenuCommand("允许她主动抢（本次运行）", checked: allowAutoRide) { [unowned self] in
        cancelPointerPlay()
        allowAutoRide.toggle()
      })
    menu.addItem(.separator())
    let hint: String
    if pass {
      hint = "先关闭鼠标穿透"
    } else if fullscreen {
      hint = "全屏时不抢指针"
    } else if !playing {
      hint = "先让她恢复活动"
    } else {
      hint = "只抢停在她身上的指针，动鼠标就松手"
    }
    menu.addItem(withTitle: hint, action: nil, keyEquivalent: "").isEnabled = false
    root.submenu = menu
    return root
  }

  func observeRideInterruptions() {
    let center = NSWorkspace.shared.notificationCenter
    for name in [
      NSWorkspace.activeSpaceDidChangeNotification, NSWorkspace.willSleepNotification,
      NSWorkspace.screensDidSleepNotification, NSWorkspace.sessionDidResignActiveNotification,
      NSWorkspace.didActivateApplicationNotification,
    ] {
      center.addObserver(
        self, selector: #selector(interruptPointerPlay(_:)), name: name, object: nil)
    }
    NotificationCenter.default.addObserver(
      self, selector: #selector(interruptPointerPlay(_:)),
      name: NSMenu.didBeginTrackingNotification, object: nil)
  }

  @objc private func interruptPointerPlay(_ note: Notification) {
    ride = nil
    if note.name != NSMenu.didBeginTrackingNotification { armedUntil = 0 }
  }

  func cancelPointerPlay() {
    ride = nil
    armedUntil = 0
  }

  func beginRide(at point: CGPoint) {
    guard playing && !fullscreen && !pass && startMouse == nil,
      panel.isVisible && panel.isOnActiveSpace, pet.mode == .act(.steal) && pet.t == 0,
      RunLoop.current.currentMode != .eventTracking || NSApp.currentEvent?.type == .leftMouseUp,
      view.containsScreenPoint(point), screen.visibleFrame.contains(point),
      testing || NSEvent.pressedMouseButtons == 0
    else { return }
    pet.useRealPointer()
    ride = PointerRide(
      point: point, area: screen.visibleFrame, time: now,
      input: testing ? 0 : PointerRide.inputStamp())
  }

  func updateRide() -> CGPoint {
    let point = NSEvent.mouseLocation
    guard !testing, playing && !fullscreen && !pass && startMouse == nil,
      pet.realPointerAct, panel.isVisible && panel.isOnActiveSpace,
      RunLoop.current.currentMode != .eventTracking, let primary = NSScreen.screens.first,
      var current = ride
    else {
      ride = nil
      return point
    }
    let next = current.step(
      time: now, beat: pet.t, pointer: point,
      hand: pet.handPosition, input: PointerRide.inputStamp(),
      buttons: NSEvent.pressedMouseButtons)
    switch next {
    case .wait:
      ride = current
    case .move(let target):
      // A movement between sampling and drawing takes precedence over the animation.
      if NSEvent.mouseLocation == point && NSEvent.pressedMouseButtons == 0
        && PointerRide.move(to: target, primaryTop: primary.frame.maxY)
      {
        ride = current
        return target
      }
      ride = nil
      pet.losePointer()
    case .stop:
      ride = nil
      pet.losePointer()
    case .finish:
      ride = nil
    }
    return point
  }
}
