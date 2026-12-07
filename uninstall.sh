#!/bin/bash
# 用法：sudo bash uninstall.sh   （Clash 里的 tunnels 配置另行删除，见 README）
set -uo pipefail
[ "$(id -u)" = 0 ] || { echo "请用 sudo 运行：sudo bash uninstall.sh"; exit 1; }
L=io.github.gemini-no-tun
launchctl bootout "system/$L" 2>/dev/null
rm -f "/Library/LaunchDaemons/$L.plist"
rm -f "/Library/Application Support/gemini-no-tun/guard.sh"; rmdir "/Library/Application Support/gemini-no-tun" 2>/dev/null
tmp=$(mktemp); sed '/^# >>> gemini-no-tun >>>$/,/^# <<< gemini-no-tun <<<$/d' /etc/hosts > "$tmp"; cat "$tmp" > /etc/hosts; rm -f "$tmp"
ifconfig lo0 -alias 127.77.0.1 2>/dev/null
dscacheutil -flushcache; killall -HUP mDNSResponder 2>/dev/null
echo "✅ 已卸载（hosts 块、回环地址、守护进程均已移除）"
