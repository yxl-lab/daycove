# 息屿的 Developer ID 签名和公证

[English](#english)

此页供发布者使用。使用息屿或从源码构建测试版无需开发者会员。查看具体版本的签名状态，请以对应的 [Release](https://github.com/yxl-lab/daycove/releases) 为准。

## 首次配置

1. 登录 [Apple 开发者账户](https://developer.apple.com/account/) 确认 Apple Developer Program 会员有效。若已有可用的 Developer ID Application 证书和对应私钥，直接转到第 3 步。
2. 在签名用的 Mac 上打开「钥匙串访问」，选择「证书助理 → 从证书颁发机构请求证书」。填写邮箱和常用名称，CA 邮箱留空，选择「存储到磁盘」。由账户持有人在[证书页面](https://developer.apple.com/account/resources/certificates/add)选择 **Developer ID Application**，上传刚生成的请求文件，下载证书并在同一台 Mac 上双击安装。详见 [Apple 请求文件指南](https://developer.apple.com/cn/help/account/certificates/create-a-certificate-signing-request/)和[证书指南](https://developer.apple.com/cn/help/account/certificates/create-developer-id-certificates/)。
3. 在 [Apple 账户](https://account.apple.com/) 的「登录和安全」中按[官方步骤](https://support.apple.com/zh-cn/102654)生成 App 专用密码。双击 [setup-notary.command](../scripts/setup-notary.command)，核对团队，在终端输入开发者邮箱。只在 Apple 工具的密码提示中输入专用密码。验证成功后，凭据保存在本机钥匙串的 `daycove-notary` 配置中。
4. 在仓库根目录运行 `./scripts/notarize-release.sh --check`。该命令检查签名身份和公证服务访问权限，不上传应用。

请把私钥、专用密码、验证码和证书备份留在自己控制的安全环境中。多张证书可用时，用 `security find-identity -v -p codesigning` 确认证书，再将 `DAYCOVE_SIGNING_IDENTITY` 设为所选证书的完整 SHA-1 指纹。使用已有公证配置时设置 `DAYCOVE_NOTARY_PROFILE` 即可。签名证书和公证配置应属于同一团队。

## 发布前后

以下版本号仅为示例。先从干净、已测试的提交构建，保留已发布版本。

```sh
./scripts/notarize-release.sh 1.0.2
./scripts/verify-notarized.sh dist/notarized/1.0.2/Daycove-1.0.2.dmg
```

- 脚本为通用版应用启用强化运行时，依次签署应用与 DMG，使用安全时间戳。向 Apple 提交最外层 DMG 一次，检查接受状态和日志，再附加票据。校验签名、Gatekeeper、映像中的两种架构和独立应用副本后才会生成正式文件与 SHA-256。
- 若已取得提交 ID 但等待或验证被中断，运行 `./scripts/notarize-release.sh --resume 1.0.2`。若没有 ID，先用 `xcrun notarytool history -p daycove-notary` 核对记录。确认未提交，或修复被拒原因后，将 `.build/notary/1.0.2/` 移到仓库外保存，再重新构建。检查该目录下的 `log.json`，包括 Apple 给出的警告。
- 仅上传 `dist/notarized/1.0.2/` 中的 DMG 和校验文件到相应提交的 GitHub Release。标签和 CI 的测试产物不会自动发布。可设置仓库变量 `DAYCOVE_EXPECTED_TEAM_ID` 以指定发布团队。发布后等 GitHub 的下载复检通过，再更新官网和双语 README。
- 从官网用浏览器下载，在没有安装过息屿的 Mac 或全新虚拟机上保留下载隔离属性，下载后断网，打开 DMG，拖入「应用程序」，推出映像并启动。允许正常的首次打开确认。若仍需「仍要打开」，暂停分发并检查原因。参考 [Apple 测试流程](https://developer.apple.com/forums/thread/130560)。

## English

This guide is for maintainers. The [release notes](https://github.com/yxl-lab/daycove/releases) describe each shipped version. Local development builds use ad hoc signing.

1. Confirm your [Apple Developer Program membership](https://developer.apple.com/account/). Use an existing Developer ID Application identity with its private key, or [create a CSR](https://developer.apple.com/help/account/certificates/create-a-certificate-signing-request/) in Keychain Access. The account holder can then [issue a Developer ID Application certificate](https://developer.apple.com/help/account/certificates/create-developer-id-certificates/). Install it on the Mac that created the request.
2. Run `xcrun notarytool store-credentials daycove-notary` interactively in Terminal. Use the matching [team ID](https://developer.apple.com/help/glossary/team-id/) and an [app-specific password](https://support.apple.com/en-us/102654) at the secure prompt. Keep credentials and private keys out of Git, chat and shell history. Set `DAYCOVE_NOTARY_PROFILE` to reuse a different Keychain profile. If multiple identities are available, set `DAYCOVE_SIGNING_IDENTITY` to the full SHA-1 fingerprint from `security find-identity -v -p codesigning`.
3. Run `./scripts/notarize-release.sh --check` to check access without uploading. From a clean, tested commit, run `./scripts/notarize-release.sh X.Y.Z` with an unused version. This signs the universal app and disk image, submits the outer DMG once, checks the result, staples the ticket, verifies the image and its contents, then generates a checksum. Review `.build/notary/X.Y.Z/log.json` for warnings. See [Apple’s workflow](https://developer.apple.com/documentation/security/customizing-the-notarization-workflow).
4. After an interruption with a saved submission ID, run `./scripts/notarize-release.sh --resume X.Y.Z`. Without an ID, check `xcrun notarytool history -p daycove-notary` before retrying. If nothing was submitted or a rejection has been addressed, archive the old work directory outside the checkout before rebuilding.
5. Attach only the DMG and checksum from `dist/notarized/X.Y.Z/` to a GitHub Release for the tested commit. Tags build test artifacts only. Set the optional repository variable `DAYCOVE_EXPECTED_TEAM_ID` to pin the publisher. Wait for the public download check before updating website links and both READMEs.
6. Run `./scripts/verify-notarized.sh /path/to/Daycove-X.Y.Z.dmg` online. Separately [test a browser download on a fresh Mac](https://developer.apple.com/forums/thread/130560). Keep quarantine intact, disconnect after downloading, install in Applications, eject the image and open the app. A normal confirmation is expected. Investigate any request for a security override before continuing distribution.
