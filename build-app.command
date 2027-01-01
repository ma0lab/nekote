#!/bin/bash
# Nekote.app を作って、「アプリケーション」フォルダに入れる。
# Finder でダブルクリックするか、ターミナルから ./build-app.command で動かす。
# 入れる場所は、環境変数 NEKOTE_APP_FOLDER で変えられる。
set -euo pipefail

cd "$(dirname "$0")"

id="$(/usr/libexec/PlistBuddy -c "Print CFBundleIdentifier" Resources/Info.plist)"
app="${NEKOTE_APP_FOLDER:-/Applications}/Nekote.app"

fail() {
    echo
    echo "✗ $1"
    exit 1
}

check_installed() {
    [ -e "$app" ] || return 0
    local other
    other="$(/usr/libexec/PlistBuddy -c "Print CFBundleIdentifier" "$app/Contents/Info.plist" 2>/dev/null || true)"
    [ "$other" = "$id" ] || fail "同じ名前の別のアプリがあるので、入れ替えません: $app"
    if lsof -t "$app/Contents/MacOS/Nekote" >/dev/null 2>&1; then
        fail "Nekote が動いています。メニューバーの猫の耳から終了して、もう一度動かしてください。"
    fi
}

xcrun --find swift >/dev/null 2>&1 || fail "Swift が見つかりません。App Store から Xcode を入れてください。"
check_installed

# 入れる場所と同じフォルダの中で作り、名前を変えるだけで入れ替える。
folder="$(dirname "$app")"
work="$(mktemp -d "$folder/.nekote.XXXXXX")" || fail "入れる場所に書けません: $folder"
cleanup() {
    # 入れ替えの途中で止まったら、前のアプリを戻す。戻せなければ、消さずに残す。
    if [ ! -e "$app" ] && [ -e "$work/old.app" ]; then
        mv "$work/old.app" "$app" || return
    fi
    rm -rf "$work"
}
trap cleanup EXIT

echo "Nekote をビルドしています…"
swift build -c release --product Nekote || fail "ビルドできませんでした。入っているアプリは、そのままです。"

new="$work/Nekote.app"
mkdir -p "$new/Contents/MacOS" "$new/Contents/Resources"
cp "$(swift build -c release --show-bin-path)/Nekote" "$new/Contents/MacOS/Nekote"
cp Resources/Info.plist "$new/Contents/Info.plist"
cp Resources/AppIcon.icns "$new/Contents/Resources/AppIcon.icns"
plutil -lint -s "$new/Contents/Info.plist"

# 同じ証明書で署名すると、作り直しても、アクセシビリティの許可が外れない。無ければ、簡易な署名にする。
identity="$(security find-identity -v -p codesigning | awk '/"(Developer ID Application|Apple Development):/ { print $2; exit }')"
codesign --force --options runtime --timestamp=none --sign "${identity:--}" "$new" || fail "署名できませんでした。入っているアプリは、そのままです。"
codesign --verify --strict "$new"

# ビルドしている間に開かれていないか、もう一度確かめてから入れ替える。
check_installed
if [ -e "$app" ]; then
    mv "$app" "$work/old.app"
fi
mv "$new" "$app" || fail "入れられませんでした: $app"

echo
echo "✓ できました: $app"
