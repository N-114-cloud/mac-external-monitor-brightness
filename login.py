"""Manage only this build's optional per-user login item."""
import argparse
import os
from pathlib import Path
import plistlib
import subprocess

LABEL = "local.n114cloud.DisplayBrightness"
APP = Path.home() / "Applications" / "双屏亮度.app"
AGENT = Path.home() / "Library" / "LaunchAgents" / (LABEL + ".plist")
DOMAIN = "gui/" + str(os.getuid())
SERVICE = DOMAIN + "/" + LABEL
CONFIG = dict(Label=LABEL, RunAtLoad=True, LimitLoadToSessionType="Aqua",
              ProcessType="Interactive",
              ProgramArguments=[str(APP / "Contents/MacOS/DisplayBrightness"), "--login"])


def launch(*args):
    subprocess.run(["/bin/launchctl", *args], check=True)


def main(action):
    os.umask(0o077)
    if AGENT.is_symlink() or (AGENT.exists() and (
            not AGENT.is_file() or plistlib.loads(AGENT.read_bytes()) != CONFIG)):
        raise SystemExit("登录项存在冲突，已停止。")
    loaded = subprocess.run(["/bin/launchctl", "print", SERVICE],
                            stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL).returncode == 0
    if loaded and not AGENT.exists():
        raise SystemExit("同名服务已注册，但找不到匹配的登录项。")
    if action == "status":
        if loaded:
            launch("print", SERVICE)
        else:
            print("已配置，当前未加载" if AGENT.exists() else "未配置登录启动")
        return
    if action == "disable":
        if loaded:
            launch("bootout", SERVICE)
        if AGENT.exists():
            AGENT.unlink()
        print("已移除登录启动。")
        return

    if (APP.is_symlink() or not os.access(CONFIG["ProgramArguments"][0], os.X_OK)
            or plistlib.loads((APP / "Contents/Info.plist").read_bytes()).get(
                "CFBundleIdentifier") != LABEL):
        raise SystemExit("请先安装本仓库版本的双屏亮度。")
    subprocess.run(["/usr/bin/codesign", "--verify", "--deep", "--strict", APP], check=True)
    created = not AGENT.exists()
    if created:
        AGENT.parent.mkdir(parents=True, exist_ok=True)
        with AGENT.open("xb") as f:
            plistlib.dump(CONFIG, f)
    try:
        launch("enable", SERVICE)
        if loaded:
            launch("kickstart", SERVICE)
        else:
            launch("bootstrap", DOMAIN, str(AGENT))
    except subprocess.CalledProcessError:
        if created:
            AGENT.unlink()
        raise
    print("已启用登录启动。请在菜单栏查看太阳图标。")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("action", choices=("enable", "disable", "status"))
    main(parser.parse_args().action)
