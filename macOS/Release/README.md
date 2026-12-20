# 验证咕咕嘎嘎的 Mac 版本

**先检查下载的 DMG 或 ZIP。** 不明来源的应用可能自行伪造验证界面。请从可信的[项目仓库](https://github.com/gertrude-gtr/gugugaga-mac)取得验证工具与公钥，避免直接运行别人和下载包一起发来的脚本。另见[安装图解](../../docs/install.md)。

## 本地验证

在装有 Xcode 或对应命令行工具的 Mac 上，进入可信源码目录。将安装包与对应的 `.dmg.sig` 或 `.zip.sig` 放在同一个文件夹，按实际文件名选择对应命令。可以在打开前和复制后分别核对，无需启动应用或访问钥匙串。

```sh
./macOS/verify.sh ~/Downloads/gugugaga-0.9.2-mac-arm64.dmg
./macOS/verify.sh ~/Downloads/gugugaga-0.9.2-mac-arm64.zip
./macOS/verify.sh /Applications/咕咕嘎嘎.app
```

只有「官方签名已验证」返回成功。若安装包缺签名，先检查配对文件。若提示「未提供项目签名」，可能是自编译版，也可能是签名被移除。未通过验证时，请勿按官方版本使用。

- **安装包**　应用发布密钥为 DMG 和 ZIP 各自的完整字节分别生成 64 字节的 Ed25519 分离签名。重新压缩会改变 ZIP，需要重新验证。附带的代码压缩包没有应用签名。SHA256SUMS 可供核对文件传输，单独收到的清单不能证明来源。
- **解压后的应用**　项目签名覆盖主程序中系统签名之前的全部字节、签名偏移、程序长度、版本信息和内置资源的路径与内容。系统生成的签名尾部及 CodeResources 由 macOS 的静态校验另行检查。应用签名文件本身保存在 `Contents/Resources/Legal/AppRelease.sig`。当前格式针对单架构、无额外权限的临时 macOS 签名。改用 Developer ID 时须更新校验规则。
- **关于咕咕嘎嘎**　手动打开时使用相同的应用验证逻辑。只检查磁盘上当前副本，不检查下载的 DMG 或 ZIP、另行导入的角色包、录音、使用记录或远程版本。验证结果不代表 Apple 公证、恶意软件扫描、角色授权或最新版本，也无法阻止原封不动的转卖。

应用公钥 v1 使用 Base64 编码，原始字节为 `nsgw4zaR1pGzv/MnPrV6gglTPdhs7bJB0VceQeUFN1c=`。也可以使用可信的 [PEM 公钥](app-ed25519.pem)和 OpenSSL 3 独立验证应用安装包。

```sh
file="$HOME/Downloads/gugugaga-0.9.2-mac-arm64.dmg"
openssl pkeyutl -verify -pubin -inkey macOS/Release/app-ed25519.pem \
  -rawin -in "$file" -sigfile "$file.sig"
```

## GitHub 发布证明

仓库已开启[不可变发布](https://docs.github.com/en/code-security/concepts/supply-chain-security/immutable-releases)，设置只影响之后发布的版本。发布页会显示 **Immutable**。GitHub 产生的证明将发布标签、对应提交和所附文件关联起来。项目独立签名本身无法证明某个文件已经上传至 GitHub。

仅当版本已经正式发布，在官方仓库目录将下面的标签和文件路径换成真实值，用[新版 GitHub CLI](https://docs.github.com/en/code-security/how-tos/secure-your-supply-chain/secure-your-dependencies/verify-release-integrity)验证。以下命令需联网，不能用于 GitHub 自动生成的源码归档。

```sh
gh release verify "$tag"
gh release verify-asset "$tag" "$file"
gh release verify-asset "$tag" "$file.sig"
```

## 维护者的打包环境

只有制作 DMG 的维护者需要 Python 环境。用户安装、普通开发构建及验证签名均无需安装这些包。两个依赖只用来写入 Finder 布局和背景文件的位置。

```sh
python3 -m venv .build/packaging
export GUGU_DMG_PYTHON="$PWD/.build/packaging/bin/python3"
"$GUGU_DMG_PYTHON" -m pip install --only-binary=:all: -r macOS/Packaging/requirements.txt
```

运行 `./macOS/build.sh` 后，可用 `./macOS/Packaging/dmg.sh ./咕咕嘎嘎.app ./test.dmg` 测试布局。脚本挂载临时映像，写入应用、Applications 链接和 1× / 2× 背景，再以只读方式挂载最终映像，复制到临时目录并比对文件，结束时推出。它不会向系统的「应用程序」写入文件。维护者可用 `./macOS/Packaging/artwork.sh docs --guide` 重建安装示意图。

## 维护者的本地签名步骤

1. 普通开发只需运行 `./macOS/build.sh` 和 `./macOS/test-release.sh`。测试在副本上使用一次性密钥，不读取正式密钥。修改版本时同时更新 Info.plist 的版本和构建号。
2. 确认已审阅并提交全部改动，在可信分支运行 `./macOS/release.sh ../咕咕嘎嘎-0.9.2`。脚本从 **本地 HEAD 提交** 导出并构建，忽略未提交改动，不覆盖已有目录。签名工具只读取本机登录钥匙串中独立的应用发布密钥，核对公钥后签名。请勿在持有密钥的环境中运行不可信 PR，勿把私钥上传至仓库或放进应用。若密钥遗失，需明确发布新公钥与验证器，并保留旧版验证所需的公钥。
3. 脚本对应用写入签名后重新生成 macOS 临时签名，分别打包并签署 ZIP 和 DMG，复核两种安装副本。它只生成本地文件。确认 Commit.txt 指向准备发布的提交，检查 SHA256SUMS，再从 ZIP 解压运行 `./macOS/test-origin.sh /完整路径/咕咕嘎嘎.app` 和图形桌面测试。
4. 先核对[角色与素材授权](../../ASSETS.md)。创建 GitHub Release 草稿时让标签指向对应提交，附齐允许分发的文件和签名，核对后再正式发布。不可变发布生效后，修正附件需用新版本。发布后用上面的 GitHub 命令复核。
