<p align="center"><img src="icon.png" width="90" alt="戴小猪帽的企鹅"></p>

# 把咕咕嘎嘎装到 Mac 上

适用于 **Apple 芯片的 Mac，macOS 13 或更高版本**。在苹果菜单  选「关于本机」，如果芯片一栏是 Apple M 系列，就可以用下面的 arm64 安装包。Intel Mac 请勿下载这个版本。

## 1　选对文件

**[下载 0.9.2 安装包（DMG，约 61 MB）](https://github.com/gertrude-gtr/gugugaga-mac/releases/download/v0.9.2/gugugaga-0.9.2-mac-arm64.dmg)**，同时保存 [DMG 签名](https://github.com/gertrude-gtr/gugugaga-mac/releases/download/v0.9.2/gugugaga-0.9.2-mac-arm64.dmg.sig) 以便验证。也可以选择[备用 ZIP](https://github.com/gertrude-gtr/gugugaga-mac/releases/download/v0.9.2/gugugaga-0.9.2-mac-arm64.zip) 和 [ZIP 签名](https://github.com/gertrude-gtr/gugugaga-mac/releases/download/v0.9.2/gugugaga-0.9.2-mac-arm64.zip.sig)。[版本发布页](https://github.com/gertrude-gtr/gugugaga-mac/releases/tag/v0.9.2)列出了全部附件和校验值。

| 在附件里看到的文件 | 用途 |
| --- | --- |
| `gugugaga-0.9.2-mac-arm64.dmg` | 推荐。双击后会看到拖拽安装窗口 |
| `gugugaga-0.9.2-mac-arm64.zip` | 备用。解压后直接把应用拖进「应用程序」 |
| `.dmg.sig` 或 `.zip.sig` | 与相应安装包同目录存放，用于[独立验签](../macOS/Release/README.md) |
| `Pip.pet` | 安装桌宠后可导入的噗芽角色包 |
| `Source code` 或 `gugugaga-code.zip` | 供开发者阅读的源码 |

安装时 DMG 和 ZIP 二选一即可。这个版本免费，不需要激活码。首次运行前，请从可信渠道确认来源并核对文件。验证失败时请停止安装。

## 2　把左边的图标拖到右边

双击 DMG。在打开的窗口里按住戴小猪帽的企鹅，拖到右边的 **Applications（应用程序）** 文件夹上，再松手。

<p align="center"><img src="drag.png" width="640" alt="拖拽安装示意图，左侧是咕咕嘎嘎.app，右侧是应用程序文件夹"></p>

复制完成后，在访达侧边栏推出「咕咕嘎嘎」磁盘。按 **⇧⌘A** 打开「应用程序」，双击刚复制进去的「咕咕嘎嘎」。升级前先从菜单栏退出旧版，确认目标是原来的桌宠后再选择替换。

## 3　第一次打开

应用使用项目独立签名，尚未经过 Apple 公证。Mac 可能提示无法验证开发者。**仅在已经确认来源可信、文件未被改动时**，可在尝试打开后前往「系统设置 → 隐私与安全性」查看该应用的「仍要打开」选项。受管理的 Mac 可能没有此选项。

如果系统提示「将损坏你的电脑」或文件已损坏，请停止操作。不要关闭系统安全功能。详见 [Apple 关于安全打开应用的说明](https://support.apple.com/zh-cn/102445)。

## 4　找到她，先玩一下

看屏幕下沿和右上角菜单栏。桌宠没有程序坞图标，默认静音。右键点她，或点菜单栏里的小图标。

- **陪我玩 → 打开练习窗台**。等她坐稳，再拖一下窗口。
- **切换桌宠**。换成企鹅，双击她试试肚皮滑行。
- **调皮程度 → 乖巧陪伴**。想专心工作时，也可以直接点「暂停活动」。
- **设置 → 关于咕咕嘎嘎…**。检查版本和本机应用签名。自己从源码编译会显示「未提供项目签名」。

找不到她时，从菜单栏选择「显示咕咕嘎嘎」或「设置 → 回到鼠标所在屏幕」。需要卸载时，先选「退出咕咕嘎嘎」，再从「应用程序」移走桌宠。单独保存的记忆、导入角色和录音会保留。

[回到首页](../README.md) · [查看全部玩法](../使用说明.md) · [制作自己的桌宠](../skills/pet-forge/README.md)
