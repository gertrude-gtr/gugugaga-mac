# 噗芽 · Pip

<img src="reference.png" alt="有一对小叶子的噗芽站在原地 / Pip at rest" width="180">　<img src="pip.gif" alt="一个喷嚏让头顶开了花 / Pip sneezes a flower into bloom" width="180">

**她想忍住喷嚏，结果把头顶的芽打成了一朵花。** 先看右侧动图，注意花开后她停了多久才笑。

从[定妆图](reference.png)找三个信号。深青梨形轮廓让身体能明显压扁回弹。橙色小脚能标出落地一刻。两片不对称的叶子会跟着脑袋晃，适合在喷嚏之后开花。图里看不出她是否害羞，抬眼确认和捧脸笑是为这个故事加的。

| 场景 | 动作 | 实现情况 |
| --- | --- | --- |
| 安静时 | 叶尖低一下，眼皮再合上，停几秒又醒 | 分镜想法 |
| 被点到 | 吸气、打喷嚏、开花，抬头愣半秒后捧脸笑 | 已绘制，可在桌面单击重播 |
| 调皮时 | 偷偷把叶尖探到窗沿上，发现被看见就缩回去 | 分镜想法，需接入窗口检测 |

[下载 Pip.pet](Pip.pet)　·　[动作清单 / Manifest](manifest.json)　·　[打包步骤 / Packaging](../../references/packages.md)

在 0.6.0 中导入角色包可触发喷嚏、捧脸、蹦跳和憋喷嚏。下方独立预览只演示喷嚏。The importable pack adds interactions. The standalone preview below plays the sneeze alone.

## 从静态图到 12 帧

![喷嚏的 4 列 3 行分镜 / 4 by 3 sprite sheet](sneeze.png)

| 帧 / Frame | 逐格毫秒 / ms | 身体与表情 · Acting |
| --- | --- | --- |
| 01–03 | 690 / 120 / 280 | 静止、眯眼、抬头吸气 · Hold, squint, inhale |
| 04–06 | 110 / 80 / 100 | 压低、喷嚏起跳、花朵张开 · Crouch, sneeze, bloom in midair |
| 07–09 | 100 / 100 / 140 | 压扁落地、回弹、愣住 · Squash, rebound, freeze |
| 10–12 | 500 / 440 / 140 | 抬眼、捧脸笑、花收拢 · Look up, smile, fold back into a bud |

这套示例用 Swift 和 Core Graphics 分姿势绘制。原图和动作图沿用同一套曲线与配色，没有使用外部角色或录音。可用[提示词库](../../references/prompts.md)尝试用自己的图得到同类分镜，输出会有差异。

- [时间表](timing.json)共 2800 ms。把第 10 格从 500 改到 100，观察她还能不能看清头顶的花。改动只影响读取该时间表的新试片，GIF 保持原样。
- 画格大小 240 × 240，中心线 x = 120。落地帧底部留白都是 19 px，第 5、6 格分别为 22、30 px。这个变化保留了腾空。若把所有姿势都贴底，跳跃就消失了。
- 动图有浅底和投影。透明桌面预览读取 PNG，显示高度 192 pt，点击可从头重播。没有音效、真实光标控制、记忆或应用菜单。

## Try it · 试一试

在技能目录运行。Run from the PetForge folder on macOS with Swift. Click to replay, drag to move, right-click to quit.

```sh
xcrun swift scripts/inspect.swift 4 3 --desktop --timing examples/pip/timing.json examples/pip/sneeze.png
```

Pip tries to suppress a sneeze and accidentally grows a flower. The pear-shaped silhouette suggests a squash and rebound. Orange toes mark contact. Two leaves make the bloom readable at small sizes. The shy pause and cheek hug are acting choices. Sleepy leaves and peeking over a window are ideas for later. Only the sneeze is animated here.

The [reference](reference.png) and sprite poses were drawn with Swift and Core Graphics specifically for this example. The 2.8 s [timing file](timing.json) holds the upward glance for 500 ms. Try 100 ms instead and replay. On a 240 × 240 grid, the bottom margin is 19 px except for frames 5 and 6 at 22 and 30 px. Aligning every frame to the floor would erase the jump. The GIF adds a background and shadow. The native proof uses the transparent sheet and runs separately from the full app.

## 重绘示例 · Rebuild the art

在技能目录运行[绘图脚本](../../scripts/draw-pip.swift)。它只往空目录输出定妆图、图集和 GIF。Run from the skill folder to regenerate the artwork in an empty directory. The script reads the same timing file as the desktop player.

```sh
out="$(mktemp -d)"
xcrun swift scripts/draw-pip.swift "$out"
open "$out/pip.gif"
```

[PetForge](../../README.md) · [Terms / 授权说明](../../LICENSE)
