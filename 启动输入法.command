#!/bin/zsh
set -e

defaults write app.thaiflow.mac showMenuBarIcon -bool false

app_path="$HOME/Library/Input Methods/ThaiFlow.app"

if [[ ! -d "$app_path" ]]; then
  print "正在自动部署到系统输入法目录..."
  "${0:A:h}/scripts/install.command"
  exit 0
fi

open "$app_path" --args --preferences

print "=========================================="
print "ThaiFlow 已在后台启动，偏好设置窗口已开启。"
print "ThaiFlow 已接入原生输入法，可在右上角系统输入法菜单中选用。"
print "=========================================="
