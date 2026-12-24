# PetForge　·　图片到桌宠

[English](README.en.md)　·　v0.2　·　[示例分镜](examples/pip/README.md)　·　[非商用许可](LICENSE)

<img src="examples/pip/pip.gif" width="180" alt="噗芽打了个喷嚏，头顶开出一朵小花">

噗芽头顶只有两片叶子。她打了个喷嚏，叶子中间冒出一朵花。她抬头看了半秒，才捧着脸笑起来。

PetForge 帮你从参考图里找到这样的动作。它包含一个 Codex 技能、一套角色制作工具和一只可以在 Mac 桌面试播的示例。你可以只用提示词画分镜，也可以跳过生成，拿自己的透明 PNG 直接试片。

## 导入完整角色

已有咕咕嘎嘎 0.6.0 时，下载 [Pip.pet](examples/pip/Pip.pet)，右键桌宠，选择「切换桌宠 → 导入角色包…」。无需安装编译工具。点身体打喷嚏，摸头捧脸笑。想制作自己的包，查看[角色包格式与打包命令](references/packages.md)。

0.9.0 起会离线核验噗芽的项目签名。普通打包器生成「社区」作品，二创请换用新 ID。无需账号或发布密钥。

0.10.0 还可以在清单中加上 [`behavior` 配置](references/packages.md)，为得手、被抓和迎接分别选一段现有动作。原有角色包可直接使用默认动作。

## 先让噗芽跑一次

在装有 Xcode 或命令行工具的 Mac 上，从仓库根目录执行。已经在技能目录就跳过第一行。示例在本地运行，无需联网、模型密钥或安装咕咕嘎嘎。

```sh
cd skills/pet-forge
xcrun swift scripts/inspect.swift 4 3 --desktop --timing examples/pip/timing.json examples/pip/sneeze.png
```

**单击重播，拖动移动，右键或按住 Control 单击退出。** 动作播完会回到第一帧等待。终端同时输出 JSON。只想看图可以直接打开[动图](examples/pip/pip.gif)。

## 换成自己的图片

1. 在 Codex 中打开仓库根目录，附上你有权使用的参考图。仓库通过 [Codex 技能目录](https://developers.openai.com/codex/skills/)中的相对链接引用本目录。如果客户端未列出技能，可以直接要求它读取 `skills/pet-forge/SKILL.md`。单独复制技能时保留整个目录。
2. 试着对 Codex 说下面这段话。先检查角色卡中哪些细节来自原图，哪些是推测。认可造型后再扩展动作。
3. 有图像生成工具时可结合[五组提示词](references/prompts.md)制作定妆图、关键姿势和补帧。也可以自己绘制。[噗芽的制作记录](examples/pip/README.md)展示了同一个动作从参考图到播放时间表的过程。

> 使用 $pet-forge 分析这张猫的照片。她平时高冷，一看到鼠标就藏不住。保留缺了一角的左耳和白爪子，先给我角色卡和三个互动想法，选一个做两三秒的分镜。

## 看清每一帧

从技能目录执行。用你自己的列数、行数和静态 PNG 替换示例。可同时传入多张相同网格的图集，逐帧对照。单图用 `1 1`。

```sh
out="$(mktemp -d)"
xcrun swift scripts/inspect.swift 4 3 --timing examples/pip/timing.json \
  --html "$out/proof.html" examples/pip/sneeze.png > "$out/report.json"
open "$out/proof.html"
```

- 时间表是按阅读顺序排列的毫秒整数数组，每格 20 至 10000 ms。省略 `--timing` 时，每格默认 100 ms。试片支持切换深浅背景、三档画格高度、慢放、方向键和缩略图选帧。
- 输入为等分的静态 PNG，单图最多 3200 万像素。报告按 alpha 大于 54 的像素计算可见范围，标出空帧、贴边和完全不透明的格子。检查结果需要结合动作看，例如故意离地的脚。
- 本地 HTML 嵌入完整 PNG。请把私人试片留在仓库外。命令不会覆盖已有 HTML。用 `--strict` 可让任一标记产生退出码 1，参数或文件错误为 2。
- 这个工具不负责从照片自动抠图或生成图片。生成环节取决于所用图像工具。原生预览只播一张图集。想新增现有动作类型之外的物理行为时，再阅读[工程接入指南](references/macos.md)。

[技能规则](SKILL.md)　·　[角色制作卡](assets/角色制作卡.md)　·　[授权范围](LICENSE)
