#!/usr/bin/env bash
# Run on macOS with the ad hoc DMG produced by package-release.sh.
set -euo pipefail
cd "$(dirname "$0")/.."
[[ $# == 1 && -f "$1" ]] || { echo "Pass the test DMG path." >&2; exit 2; }
for script in scripts/{build-app,create-dmg,package-release,notarize-release,verify-notarized,test-signing}.sh scripts/setup-notary.command; do
    bash -n "$script"
done

# Exercise real macOS tools before setting up the isolated responses below.
hdiutil verify -quiet "$1"
if scripts/verify-notarized.sh "$1"; then
    echo "An ad hoc package passed distribution checks." >&2
    exit 1
fi

sandbox="$(mktemp -d "${TMPDIR:-/tmp}/daycove-signing.XXXXXX")"
trap 'rm -rf "$sandbox"' EXIT
mkdir "$sandbox/scripts" "$sandbox/bin"
cp scripts/notarize-release.sh "$sandbox/scripts/"
cd "$sandbox"
export PATH="$sandbox/bin:$PATH"
unset DAYCOVE_SIGNING_IDENTITY DAYCOVE_NOTARY_PROFILE
cat > bin/security <<'SH'
#!/bin/bash
echo "0 valid identities found"
SH
cat > bin/xcrun <<'SH'
#!/bin/bash
case "$1 $2" in
    "--find notarytool"|"--find stapler"|"notarytool history") exit 0 ;;
    "notarytool wait"|"notarytool info") echo "{\"status\":\"$RESULT\"}" ;;
    "notarytool log") echo "{\"status\":\"$LOG_STATUS\",\"jobId\":\"$JOB_ID\"}" ;;
    "stapler staple") touch staple-attempted; exit 1 ;;
    *) touch unexpected-command; exit 1 ;;
esac
SH
chmod +x bin/*
expect_blocked() {
    if scripts/notarize-release.sh "$@" > result.txt 2>&1; then
        echo "Unexpected success for $*" >&2
        exit 1
    fi
    [[ ! -e dist/notarized/1.2.3 && ! -e unexpected-command ]]
}
expect_blocked 1.2.3
grep -q 'Developer ID Application' result.txt
[[ ! -e .build/notary ]]
expect_blocked --resume 1.2.3

work=.build/notary/1.2.3
mkdir -p "$work"
name=Daycove-1.2.3.dmg
echo 'offline fixture' > "$work/$name"
(cd "$work" && shasum -a 256 "$name" > submitted.sha256)
echo '{"id":"abcdef01-2345-6789-abcd-ef0123456789"}' > "$work/submission.json"
export JOB_ID=ABCDEF01-2345-6789-ABCD-EF0123456789
export RESULT=Invalid LOG_STATUS=Accepted
expect_blocked --resume 1.2.3
export RESULT=Accepted LOG_STATUS=Invalid
expect_blocked --resume 1.2.3
export LOG_STATUS=Accepted
JOB_ID=wrong expect_blocked --resume 1.2.3
echo 'tampered' >> "$work/$name"
expect_blocked --resume 1.2.3
[[ ! -e staple-attempted ]]
echo 'offline fixture' > "$work/$name"
# The matching Accepted response may reach stapling, but a failed ticket
# download must leave neither a public package nor a stale staging folder.
expect_blocked --resume 1.2.3
[[ -e staple-attempted && -z "$(ls -A dist/notarized)" ]]
echo 'Signing safeguards passed. No software was submitted to Apple.'
