#!/usr/bin/env bash
set -euo pipefail

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$DIR"

APP_NAME="DontSleepMyMac"
APP_DIR="${APP_NAME}.app"
MACOS_DIR="${APP_DIR}/Contents/MacOS"
RESOURCES_DIR="${APP_DIR}/Contents/Resources"
VERSION="v1.2.1"
DMG_NAME="${APP_NAME}-${VERSION}-macOS-arm64.dmg"

echo "==> 正在编译 ${APP_NAME} (${VERSION})..."
mkdir -p "$MACOS_DIR" "$RESOURCES_DIR"

swiftc -O -whole-module-optimization \
    -target arm64-apple-macos11.0 \
    -framework Cocoa \
    -framework IOKit \
    -framework ServiceManagement \
    -framework Security \
    main.swift \
    ApplicationIntegrity.swift \
    AppDelegate.swift \
    ClamshellController.swift \
    StatusWindow.swift \
    StatusIconFactory.swift \
    BatteryManager.swift \
    DurationManager.swift \
    LaunchAtLoginManager.swift \
    PreferencesWindow.swift \
    -o "${MACOS_DIR}/${APP_NAME}"

# 移除可剥离符号；Objective-C/Swift 必需的运行时元数据仍会保留。
strip -x "${MACOS_DIR}/${APP_NAME}"
cp Info.plist "${APP_DIR}/Contents/Info.plist"
if [ -f "AppIcon.icns" ]; then
    cp AppIcon.icns "${RESOURCES_DIR}/AppIcon.icns"
fi

echo "==> 正在对 ${APP_NAME}.app 进行 ad-hoc 本地代码签名..."
codesign --force --options runtime --timestamp=none --sign - "${APP_DIR}"
codesign --verify --deep --strict "${APP_DIR}"
"${MACOS_DIR}/${APP_NAME}" --verify-integrity

echo "==> 编译完成: ${DIR}/${APP_DIR}"

echo "==> 正在生成 ${DMG_NAME} 磁盘镜像..."
rm -rf dmg_staging "${DMG_NAME}"
mkdir -p dmg_staging
cp -R "${APP_DIR}" dmg_staging/
ln -s /Applications dmg_staging/Applications

hdiutil create -volname "${APP_NAME}" -srcfolder dmg_staging -ov -format UDZO "${DMG_NAME}" > /dev/null
rm -rf dmg_staging

echo "==> DMG 打包完成: ${DIR}/${DMG_NAME}"
