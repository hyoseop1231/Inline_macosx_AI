#!/usr/bin/env bash
# InlineAI.app 번들 패키징 — SPM release 빌드 → .app 조립 → ad-hoc 서명 → 검증.
# 사용: ./scripts/make_app.sh [출력디렉토리=dist]
set -euo pipefail

cd "$(dirname "$0")/.."
OUT_DIR="${1:-dist}"
APP="$OUT_DIR/InlineAI.app"

echo "[1/5] release 빌드"
./scripts/swiftpm.sh build -c release >/dev/null
BIN=".build/release/InlineAI"
[[ -x "$BIN" ]] || { echo "오류: $BIN 없음"; exit 1; }

echo "[2/5] 번들 조립"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/InlineAI"
cp InlineAI/Resources/Info.plist "$APP/Contents/Info.plist"
/usr/libexec/PlistBuddy -c "Add :CFBundleExecutable string InlineAI" "$APP/Contents/Info.plist" 2>/dev/null \
  || /usr/libexec/PlistBuddy -c "Set :CFBundleExecutable InlineAI" "$APP/Contents/Info.plist"
/usr/libexec/PlistBuddy -c "Add :CFBundlePackageType string APPL" "$APP/Contents/Info.plist" 2>/dev/null || true

echo "[3/5] ad-hoc 서명"
codesign --force --deep --sign - "$APP"

echo "[4/5] 서명/구조 검증"
codesign --verify --strict "$APP"
plutil -lint "$APP/Contents/Info.plist" >/dev/null

echo "[5/5] 완료: $APP"
echo "설치: cp -R $APP /Applications/  (접근성 권한: 시스템 설정 > 개인정보 보호 및 보안 > 손쉬운 사용)"
