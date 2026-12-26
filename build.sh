#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
out="${1:-$PWD/dist}"
mkdir -p "$out"
if [[ -e "$out/MailStart.app" || -L "$out/MailStart.app" ]]; then
    echo '目标已有 MailStart.app，请指定新的输出目录。' >&2
    exit 1
fi
temp="$(mktemp -d "$out/.mailstart.XXXXXXXX")"
trap 'rm -rf "$temp"' EXIT
app="$temp/MailStart.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" "$temp/MailStart.iconset"
cp Info.plist "$app/Contents/"
xcrun swift Icon.swift "$temp/MailStart.iconset"
iconutil -c icns "$temp/MailStart.iconset" -o "$app/Contents/Resources/MailStart.icns"
xcrun swiftc -parse-as-library -target arm64-apple-macos14.0 -O Address.swift Records.swift MailStart.swift -o "$app/Contents/MacOS/MailStart"
codesign --sign - --force --timestamp=none "$app"
codesign --verify --strict "$app"
mv -n "$app" "$out/"
test ! -e "$app"
echo "$out/MailStart.app"
