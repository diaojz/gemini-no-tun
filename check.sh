#!/bin/bash
# 自检：bash check.sh（无需 sudo）。全部通过时退出码 0。
fail=0; ok(){ echo "✅ $1"; }; bad(){ echo "❌ $1"; fail=1; }
launchctl print system/io.github.gemini-no-tun >/dev/null 2>&1 && ok "守护进程在运行" || bad "守护进程未加载 → sudo bash install.sh"
ifconfig lo0 | grep -q "inet 127.77.0.1 " && ok "回环地址 127.77.0.1 存在" || bad "回环地址不存在 → 看 /var/log/gemini-no-tun.log"
nc -z -G 1 127.77.0.1 443 2>/dev/null && ok "Clash 转发口 127.77.0.1:443 在线" || bad "Clash 转发口不在线 → Clash 是否运行、是否服务模式（root）、tunnels 是否生效"
grep -q '>>> gemini-no-tun' /etc/hosts && ok "hosts 已写入 3 个域名" || bad "hosts 未写入（转发口在线后 10 秒内自动写入）"
code=$(env -u HTTPS_PROXY -u https_proxy -u ALL_PROXY -u all_proxy -u HTTP_PROXY -u http_proxy curl -s -o /dev/null -w '%{http_code}' --max-time 8 https://oauth2.googleapis.com/token || true)
[ -n "$code" ] && [ "$code" != 000 ] && ok "不走代理直连 oauth2.googleapis.com 有响应（HTTP ${code}，404 也算正常）" || bad "直连 oauth2.googleapis.com 无响应 → 检查代理节点"
exit $fail
