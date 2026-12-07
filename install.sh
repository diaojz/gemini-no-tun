#!/bin/bash
# 用法：sudo bash install.sh
set -euo pipefail
[ "$(id -u)" = 0 ] || { echo "请用 sudo 运行：sudo bash install.sh"; exit 1; }
[ "$(uname)" = Darwin ] || { echo "仅支持 macOS"; exit 1; }
cd "$(dirname "$0")"
L=io.github.gemini-no-tun
D="/Library/Application Support/gemini-no-tun"
cp /etc/hosts "/etc/hosts.bak-gemini-no-tun-$(date +%Y%m%d%H%M%S)"
mkdir -p "$D"; install -o root -g wheel -m 755 guard.sh "$D/guard.sh"
install -o root -g wheel -m 644 "$L.plist" "/Library/LaunchDaemons/$L.plist"
launchctl bootout "system/$L" 2>/dev/null || true
launchctl bootstrap system "/Library/LaunchDaemons/$L.plist"
sleep 2
ifconfig lo0 | grep -q "inet 127.77.0.1 " && echo "✅ 守护进程已安装，回环地址 127.77.0.1 已就绪" || echo "❌ 回环地址未创建，看 /var/log/gemini-no-tun.log"
if nc -z -G 1 127.77.0.1 443 2>/dev/null; then
  echo "✅ Clash 转发口在线，hosts 已接管"
else
  echo "⚠️  Clash 转发口还没在线：按 README 第 2 步把 tunnels 加进 Clash 并重载配置，10 秒内自动生效"
fi
