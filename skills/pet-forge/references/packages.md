# PetForge .pet v1　·　Portable pets

## 导入与制作

使用咕咕嘎嘎 0.6.0 或以上版本，在「切换桌宠 → 导入角色包…」打开 [Pip.pet](../examples/pip/Pip.pet)。导入不需要 Xcode。制作时请在装有 Swift 工具链的 Mac 上从 PetForge 目录运行下面的命令。打包器不覆盖现有文件。

```sh
out="$(mktemp -d)"
./scripts/pack.sh examples/pip/manifest.json examples/pip/sneeze.png "$out/Pip.pet"
./scripts/pack.sh "$out/Pip.pet"
```

做自己的角色时，复制[噗芽清单](../examples/pip/manifest.json)，换成自己的 ID、名称、署名、授权说明和动作。使用等分透明 PNG。要添加可供分享的短音效，请在新文件路径后再传一个 PCM WAV 文件路径。不传就保持无声。包内会原样保存 PNG 和 WAV 字节，分享前请检查文件内容及元数据。

## 0.10.0 可选互动配置

在 v1 清单里添加与 `clips` 同级的 `behavior`。例如，使用[噗芽的动作名](../examples/pip/manifest.json)，可以让她得手时蹦出一朵花，被抓时捧脸偷笑，迎接你时憋住喷嚏。

```json
{
  "behavior": {
    "sneak": "doubleTap",
    "caught": "pat",
    "welcome": "tease"
  }
}
```

三个事件均可省略。默认分别使用 `tap`、`tease`、`greet`，找不到就用 `tap`。自动迎接静音，默认动作超过 8 秒会跳过迎接。显式指定的动作必须是包内已有的 `tap`、`doubleTap`、`pat`、`tease` 或 `greet`，总时长不超过 8 秒。未知事件、缺失动作及超长映射会被拒绝。

试探过程复用 `idle`、`walk`、`sit`、`sleep`、`tease`，缺失时显示 `idle`。时机、调皮档位与输入由宿主管理，配置不能执行脚本或控制系统鼠标。角色记忆不随包导出。请使用新版打包器，旧版可能会忽略或丢弃新字段。

## 0.9.0 起的来源验证

普通打包命令生成社区作品，不需要密钥或联网。项目发布的 [Pip.pet](../examples/pip/Pip.pet) 带有签名。两份包可以包含相同的角色和图集。只有通过验证的文件显示「官方签名」。签名覆盖 ID、作者、许可、动作、性格、图集及可选音频。旧客户端可读取 v1 包，但不会验签，重新导出也可能丢失签名。

校验现有包时运行 `./scripts/pack.sh examples/pip/Pip.pet`。带有无效签名的文件会被拒绝。编辑、重新排版或重新编码签名包都会改变签名覆盖的字节。做二创请从清单和图集开始，使用新 ID，按自己的权利范围声明素材许可。请保留应有的署名。

### 维护者签发

仅在受信任的发布 Mac 上审核代码、媒体来源、许可、动作和包内元数据后操作。私钥存放在登录钥匙串的「PetForge · 咕咕嘎嘎角色包发布密钥 v1」条目，未开启同步。普通打包和验签不读取私钥。签名工具如遇钥匙串提示，请先确认调用来源。请勿将密钥导出到仓库、角色包、日志或构建产物。

```sh
./scripts/sign.sh reviewed.pet release.pet
./scripts/pack.sh release.pet
```

工具不会覆盖已有文件。密钥丢失不影响已发布包的离线验证，但后续若更换密钥，需要更新客户端的受信任公钥并规划旧版兼容。不要在未审阅的分支或来自外部的构建脚本中运行发布工具。

### 文件约定

签名工具使用 Apple CryptoKit 的 [Curve25519.Signing](https://developer.apple.com/documentation/cryptokit/curve25519/signing)。签名消息由 UTF-8 字符串 `gugugaga-mac/PetForge/v1/Ed25519`、一个零字节、完整的未签名 v1 JSON 字节依次组成。在 JSON 对象最后一个右花括号前追加 `,"signature":"<Base64>"`，存放 64 字节 Ed25519 签名。验证用应用中的项目公钥，还原原始字节，不依赖读取端的浮点数格式。包内不接受自带公钥作为信任依据。签名不会赋予额外的素材使用权。

## 最小可用清单 · Minimal manifest

下面的样例用于横排两格的图集。把作者和许可改为自己的真实信息。第二格与第一格应当使用同样的落地基准。只有 `idle` 和 `tap` 是必填动作。

```json
{
  "version": 1,
  "id": "studio.example-cat",
  "name": "小猫",
  "author": "Example Studio",
  "license": "Personal test only",
  "columns": 2,
  "rows": 1,
  "groundInset": 0,
  "mirror": true,
  "clips": {
    "idle": { "frames": [1], "ms": [1000] },
    "tap": { "title": "眨眨眼", "frames": [1, 2, 1], "ms": [60, 130, 220] }
  }
}
```

| 动作键 / Key | 触发 / Trigger | 缺省 / Fallback |
| --- | --- | --- |
| `idle` | 待机循环 · Rest | 必填 · Required |
| `tap` | 点身体或主动表演 · Body tap or spontaneous performance | 必填 · Required |
| `doubleTap`, `pat`, `tease`, `greet` | 连点、摸头、连续逗弄、见面 · Repeat tap, head pat, teasing, greeting | `tap` |
| `walk`, `climb`, `sit` | 走路、攀爬及翻身、坐窗沿 · Walk, climb and vault, perch | `idle` |
| `carry`, `fall`, `land`, `sleep` | 拖起、落下、落地、睡觉 · Drag, fall, land, sleep | `idle` |

- 文件是 UTF-8 JSON，包含 `manifest` 对象、Base64 编码的 `png`，以及可选的 Base64 `voice`。最多 8 MiB。应用使用固定的行为，不会执行包内代码或读取包指定的外部路径。
- ID 以小写英文字母开头，最多 64 个字符，使用小写字母、数字、短横线和点分段。每段非空，开头不能是短横线。更新沿用原 ID，创建新角色必须换 ID。名称、作者、许可分别最多 32、64、256 个 Unicode 标量。
- 静态 PNG 最多 300 万像素，长边不超过 8192 px。1 至 64 格，宽高能整除网格，每格两边各 16 到 1024 px，宽高比 0.25 至 2。引用的格子要有主体和透明区域。`groundInset` 是脚底到该格底边的像素数，范围从 0 到格高的三分之一。`mirror` 允许水平翻转行走和攀爬。
- 帧号从 1 开始，按从左到右、从上到下排列，可重复引用。`ms` 与 `frames` 一一对应，整数 20 至 10000 毫秒。每段最多 128 步、60 秒。配上 `title` 可以为点击、摸头、逗弄和见面动作命名。点击类动作与落地播一次，其他状态循环。
- 可选 `traits` 中填写 0 到 1 的 `affection`、`curiosity`、`caution`、`drowsiness`。只在初次认识和手动重置时应用。省略则沿用随机初始性格。
- 可选音频为一段 0.1 至 1.6 秒、8 至 48 kHz、单声道或双声道的 PCM WAV，上限 400 KiB。互动开始时播放，受全局声音开关控制，本地录音优先。应用导出时只带角色包原声。另选录音、记忆和偏好不随包走。

## English quick start

Version 0.10.0 supports an optional `behavior` map alongside `clips` in a v1 manifest. Map `sneak` (success), `caught` and `welcome` to existing interaction clips up to eight seconds long. Omitted events default to `tap`, `tease` and `greet` respectively, falling back to `tap`. The host silences return greetings and skips long greetings. Older tools may drop these fields. Learned habits stay on the Mac.

Version 0.9.0 verifies project signatures offline. The distributed Pip example is signed. Normal builds from `pack.sh` are community packages, including rebuilds using Pip's original inputs. Use a new ID for adaptations. An unsigned package cannot replace an installed signed pet. A signature authenticates the project release only. It grants no additional rights to the assets.

Import [Pip.pet](../examples/pip/Pip.pet) with **切换桌宠 → 导入角色包…** in app version 0.6.0 or newer. Review the author's declaration before confirming. The app saves a local copy. Reusing an ID updates the artwork and clips after confirmation while preserving local memory. Export an imported pet via **导出当前角色包…**. **移除角色包** removes the installed file and keeps personal recordings and memory.

Run the two commands at the top of this page from the skill folder on a Mac with Swift. Use a fresh output path. Replace the sample manifest and PNG with your own. An optional fourth argument embeds a shareable PCM WAV up to 400 KiB, mono or stereo, 8–48 kHz and 0.1–1.6 s. Source media bytes include any metadata. Check them before sharing.

The JSON envelope holds the manifest, Base64 PNG and optional Base64 voice, up to 8 MiB total. Use a unique lowercase ID up to 64 characters long, starting with a letter. Use letters, digits, hyphens and dot-separated segments. Set a real name, author and license. Optional initial traits are four numbers from 0 to 1 as shown in [Pip's manifest](../examples/pip/manifest.json).

Use 1–64 equally sized transparent tiles in a static PNG up to 3 megapixels and 8192 px on either axis. Tile sides must be 16–1024 px with a width-to-height ratio of 0.25–2. Set the bottom margin in pixels, at most one third of a tile's height. Frame indices start at 1 in reading order. Pair every index with a duration of 20–10000 ms. Each clip supports up to 128 steps and 60 seconds. Interaction and landing clips play once. Other states loop.
