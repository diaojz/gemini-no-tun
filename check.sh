#!/bin/bash
# 自检：bash check.sh（无需 sudo）
ok(){ echo "✅ $1"; }; bad(){ echo "❌ $1"; }
launchctl print system/io.github.gemini-no-tun >/dev/null 2>&1 && ok "守护进程在运行" || bad "守护进程未加载（sudo bash install.sh）"
ifconfig lo0 | grep -q "inet 127.77.0.1 " && ok "回环地址 127.77.0.1 存在" || bad "回环地址不存在"
nc -z -G 1 127.77.0.1 443 2>/dev/null && ok "Clash 转发口 127.77.0.1:443 在线" || bad "Clash 转发口不在线（检查 tunnels 配置、Clash 是否在运行）"
grep -q '>>> gemini-no-tun' /etc/hosts && ok "hosts 块已写入" || bad "hosts 块未写入"
code=$(env -u HTTPS_PROXY -u https_proxy -u ALL_PROXY -u all_proxy curl -s -o /dev/null -w '%{http_code}' --max-time 8 https://oauth2.googleapis.com/token)
[ "$code" != 000 ] && ok "不走代理直连 oauth2.googleapis.com 有响应（HTTP $code）" || bad "直连 oauth2.googleapis.com 无响应"
