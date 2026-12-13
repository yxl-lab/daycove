#!/bin/bash
# Run in Terminal on the signing Mac. Only Apple's tool prompts for a password.
set -euo pipefail
cd "$(dirname "$0")/.."
profile="${DAYCOVE_NOTARY_PROFILE:-daycove-notary}"
identities="$(/usr/bin/security find-identity -v -p codesigning |
    /usr/bin/awk '/"Developer ID Application: / {print}')"

if [[ -z "$identities" ]]; then
    cat <<'HELP'
本机还没有可用的 Developer ID Application 证书与私钥。
先登录 https://developer.apple.com/account/ 确认开发者会员有效。
在「钥匙串访问」中生成证书请求文件，由账户持有人在以下页面申请 Developer ID Application。
https://developer.apple.com/account/resources/certificates/add
在生成请求的 Mac 上双击安装证书，然后重新打开本脚本。详细步骤见 Docs/Signing.md。
HELP
    exit 1
fi

if [[ -n "${DAYCOVE_SIGNING_IDENTITY:-}" ]]; then
    identities="$(/usr/bin/awk -v id="$DAYCOVE_SIGNING_IDENTITY" 'toupper($2)==toupper(id)' <<<"$identities")"
fi
if [[ -z "$identities" || "$identities" == *$'\n'* ]]; then
    echo '请用 DAYCOVE_SIGNING_IDENTITY 指定一个有效的 Developer ID Application 证书指纹。' >&2
    exit 1
fi
team="$(/usr/bin/sed -En 's/.*\(([A-Z0-9]{10})\)"[[:space:]]*$/\1/p' <<<"$identities")"
[[ -n "$team" ]] || { echo '无法识别 Team ID，请参阅 Docs/Signing.md。' >&2; exit 1; }
if /usr/bin/xcrun notarytool history -p "$profile" --output-format json >/dev/null 2>&1; then
    echo "已有可用的公证配置 $profile。"
    exit 0
fi

echo "签名团队 $team。即将在本机钥匙串中创建或更新公证配置 $profile。"
echo '请在 https://account.apple.com 的「登录和安全」中创建 App 专用密码。'
echo '下一步由 Apple 工具安全地询问专用密码。请勿输入账户登录密码，也不要将密码发到聊天中。'
read -r -p '输入 Apple 账户邮箱后回车，直接回车可退出  ' account
[[ -n "$account" ]] || exit 0
/usr/bin/xcrun notarytool store-credentials "$profile" --apple-id "$account" --team-id "$team"
echo '公证凭据已通过 Apple 验证并保存。未提交应用。'
