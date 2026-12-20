# 参与咕咕嘎嘎

欢迎修复问题、改进交互、补充测试和文档。第一次贡献可以从一个有复现步骤的 Issue，或一份只改一个行为的 PR 开始。无需仓库写入权限。

可以免费下载，在本机改代码、配上自有素材做非商业二创。无须签署额外的商业授权协议。欢迎按下列条件提交改进。

## 提交前先看授权

- **程序代码**适用 [LICENSE](LICENSE) 列出的范围与 [PolyForm Noncommercial 1.0.0 正文](LICENSES/PolyForm-Noncommercial-1.0.0.txt)。提交代码即表示你有权按相同条款提供这些改动。保留第三方要求的署名和声明，列明来源及兼容的许可依据。
- **文档贡献**请确认你允许本项目为非商业协作而编辑、展示和随项目分发所提交的文字。不要粘贴没有转载许可的文章。
- **贡献者保留自己的权利**。提交 PR 不转让著作权，也不自动给予维护者额外的商业使用或再许可权。将来若需不同授权，应先与相关权利人另行约定。另见 [GitHub 服务条款 D.6](https://docs.github.com/en/site-policy/github-terms/github-terms-of-service#6-contributions-under-repository-license)。

### PetForge

角色包的打包器和应用共用 `skills/pet-forge/scripts/PetPackage.swift`。修改格式请运行 `./macOS/test.sh` 和 `./skills/pet-forge/scripts/test.sh`，并用 `--smoke-test --test-pet skills/pet-forge/examples/pip/Pip.pet` 检查构建后的应用。

修改 `skills/pet-forge/` 时请阅读[该目录的条款](skills/pet-forge/LICENSE)。提交 PetForge 文字、提示词或示例时，请确认有权允许他人按其中的非商用条件使用、修改与再分发。涉及图片仍需说明来源。试片 HTML 含有完整输入图，请保留在本地。可以提交不含私人文件名和原图的复现步骤。

## 新角色、图片和音频

先读[角色与素材声明](ASSETS.md)。**在公开 PR 或 Fork 上传素材之前**，先开 Issue 描述设计和来源，不要附上权利未厘清的样图或录音。可以先用自制占位图验证布局。

准备好下列信息，方便维护者判断是否能够接收。

1. 文件路径、作者或公开署名、原始来源、制作方式。用过生成式工具的，注明参考素材的来源和许可。
2. 许可名称或公开链接，是否允许改编、公开源文件、随安装包发布和第三方再分发，有哪些署名、地域或期限限制。
3. 如涉及可识别人物或声音，说明相应授权是否已核实。请勿公开未成年人身份信息、肖像授权书或其他私人证明。

草稿、私人试听和待核实的素材请放在仓库目录外。测试和视频预览按文件名前缀选取宝宝图集，同一个编号放多张图（如 `08-草稿.png` 与 `08-轻碰鼻尖.png`）可能误选草稿。构建脚本只复制列明的资源文件，新增或更名时请同步核对 `macOS/build.sh`。

不要把个人录音、桌面截图中的私人内容、签名证书、密钥或账户令牌提交到 Git。

## 开发与测试

1. Fork 仓库，从最新的 `main` 建功能分支。有写入权限的协作者也可在本仓库建分支。
2. 在装有 Xcode 的 Mac 上，从仓库根目录运行与修改有关的检查。完整测试与应用构建需要本地角色资源。只改文档时，检查链接和示例即可。

| 修改范围 | 建议检查 |
| --- | --- |
| PetForge 脚本、模板或示例 | `./skills/pet-forge/scripts/test.sh`，需要图形桌面验证时加 `--desktop` |
| 行为、动画、语音或记忆 | `./macOS/test.sh`，核对两只角色及旧存档 |
| 应用、菜单、资源或打包 | `./macOS/build.sh` 后运行 `./macOS/test-origin.sh`，检查资源、来源标记、文件比对和重新签名的副本 |
| 应用发布验证 | 构建后运行 `./macOS/test-release.sh`，使用临时密钥验证离线签名、解压及改动检测，不读取正式发布密钥 |
| 窗口、拖放或切换 | 构建后在图形桌面运行 `./咕咕嘎嘎.app/Contents/MacOS/Gugu --smoke-test` |
| 性能 | 只开一个实例，运行 `./macOS/measure.sh`，记录设备、尺寸和场景 |

3. 检查 `git diff --cached --stat` 和 `git diff --cached --check`。确认改动后提交到自己的分支，向 `main` 开 PR。说明改动原因、复现方式、实际测试结果和未验证项。
4. 由仓库管理员合并。涉及真实指针控制、文件读取、联网、构建或工作流时，说明触发条件、用户如何关闭、数据去向和退出行为。不要在存有发布凭据的环境中执行陌生 PR 的脚本。

## 构建来源

构建时，`macOS/origin.sh` 在应用的 `Contents/Resources/Legal/` 内生成两份 SHA-256 清单。`Sources.sha256` 记录编入桌宠的 Swift 文件，`Origin.sha256` 覆盖这份清单、应用信息、许可文件、内置图集和音频。程序的 `__TEXT,__gugu_origin` 区段保存来源和清单摘要。非商业修改版可正常重新构建。发布时请说明修改来源，避免被误认成上游版本。

如果怀疑有人直接复制了文件，可在可信的项目副本里运行 `./macOS/origin.sh match 参考版本.app 待核对文件`。请保留原始下载地址、时间、文件及对照版本。比对结果只是进一步核查的线索。

## 只分享程序代码

在包含本许可的提交上运行下方命令，可导出排除了角色图集、内置音频和 Git 历史的源码包。它适合审阅和移植。若要运行完整桌宠，请另外准备有权使用且符合程序布局的资源。

```sh
git archive --format=zip --prefix=gugugaga-code/ -o gugugaga-code.zip HEAD \
  LICENSE LICENSES/PolyForm-Noncommercial-1.0.0.txt ASSETS.md \
  'macOS/Sources/*.swift' 'macOS/Tests/*.swift' 'macOS/*.sh' macOS/Release \
  'macOS/Packaging/*.swift' 'macOS/Packaging/*.sh' macOS/Packaging/layout.py macOS/Packaging/requirements.txt \
  macOS/Info.plist macOS/造型预览.html skills/pet-forge/scripts/PetPackage.swift
```

分发代码时按许可正文附许可文本或官方网址，并保留 `LICENSE` 中的 `Required Notice` 和其他适用声明。GitHub 默认的 **Download ZIP** 包含仓库内的角色素材。
