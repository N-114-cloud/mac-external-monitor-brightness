#!/bin/zsh
set -eu
umask 077
cd -- "${0:A:h}"
app="build/release/双屏亮度.app"
helper="$app/Contents/Helpers/LightPanel.app"
mkdir -p "$app/Contents/"{MacOS,Resources} "$helper/Contents/MacOS" build/Light.iconset
clang -fobjc-arc -O2 -Wall -Werror Tests/make-icon.m -framework AppKit -o build/icon
build/icon
/usr/bin/iconutil -c icns build/Light.iconset -o "$app/Contents/Resources/Light.icns"
plutil -lint Info.plist
cp Info.plist "$app/Contents/"
cp LICENSE "$app/Contents/Resources/LICENSE"
cp Info.plist "$helper/Contents/"
plutil -replace CFBundleIdentifier -string local.n114cloud.DisplayBrightness.Panel "$helper/Contents/Info.plist"
plutil -replace CFBundleExecutable -string LightPanel "$helper/Contents/Info.plist"
plutil -remove CFBundleIconFile "$helper/Contents/Info.plist"
clang -fobjc-arc -O2 -Wall -Werror -ISources Sources/{Controls,Reading,Live,Panel,DDC}.m -framework AppKit -framework IOKit -framework QuartzCore -o "$helper/Contents/MacOS/LightPanel"
clang -fobjc-arc -O2 -Wall -Werror Sources/App.m -framework AppKit -o "$app/Contents/MacOS/DisplayBrightness"
codesign --force -s - --identifier local.n114cloud.DisplayBrightness.Panel "$helper"
codesign --force -s - --identifier local.n114cloud.DisplayBrightness "$app"
codesign --verify --deep --strict "$app"
