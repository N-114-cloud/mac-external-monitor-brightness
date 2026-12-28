#!/bin/zsh
set -eu
umask 077
cd -- "${0:A:h}"
app="$HOME/Applications/双屏亮度.app"
if [[ -e "$app" || -L "$app" ]]; then
  echo '已存在同名应用，未覆盖。请核对原有安装。' >&2
  exit 1
fi
/usr/bin/codesign --verify --deep --strict build/release/双屏亮度.app
mkdir -p "$HOME/Applications"
mkdir "$app"
/usr/bin/ditto build/release/双屏亮度.app "$app"
/usr/bin/codesign --verify --deep --strict "$app"
echo '已安装到个人应用程序目录。双击打开，或运行 python3 login.py enable 启用登录启动。'
