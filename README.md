# 咕咕嘎嘎

一只会爬窗沿、偷光标、拿猪猪拖鞋接电话的 macOS 桌宠。用 Swift 和 AppKit 实现，心情和偏好保存在本机。

## 启动

在装有 Xcode 的 Mac 上打开仓库根目录，运行以下命令。最低系统版本为 macOS 13。

```sh
./macOS/build.sh
open ./咕咕嘎嘎.app
```

构建脚本按本机架构编译，在根目录生成本地签名的应用和 ZIP 包。应用启动后，从菜单栏的小猪鼻子选择「打开练习窗台」，就能看她爬上去。更多互动见[使用说明](使用说明.md)。

## 预览和测试

- 在浏览器打开本地的 [macOS/造型预览.html](macOS/造型预览.html)，点击角色播放三段短剧。页面从相邻的「造型素材」目录加载图片。
- 运行 `./macOS/test.sh` 检查动作、情绪和窗口位置。
- 构建后运行 `./咕咕嘎嘎.app/Contents/MacOS/Gugu --smoke-test`，在图形桌面中验证透明区域点击、爬窗、跟随和掉落。测试结束后自动退出。
- 运行 `./macOS/preview.sh` 在根目录生成无声演示视频「动作预览.mp4」。

## 源码

在 [macOS/Sources](macOS/Sources) 中，`Pet.swift` 处理行为和动作时序，`Art.swift` 从[造型素材](造型素材)裁出姿势，`Desktop.swift` 处理窗口和屏幕，`main.swift` 负责应用、菜单和交互。测试和视频渲染逻辑在 [macOS/Tests](macOS/Tests)。
