#!/bin/bash
# gemini-no-tun 守护：确保回环别名；Clash 转发口在线时写入 hosts 块，不在线时撤掉。
# 由 LaunchDaemon io.github.gemini-no-tun 以 root 每 10 秒 / hosts 变化时运行。
IP=127.77.0.1
HOSTS=/etc/hosts
BEGIN="# >>> gemini-no-tun >>>"
END="# <<< gemini-no-tun <<<"
DOMAINS="www.googleapis.com oauth2.googleapis.com accounts.google.com"

/sbin/ifconfig lo0 | grep -q "inet $IP " || /sbin/ifconfig lo0 alias "$IP" netmask 255.255.255.255

has_block() { grep -qF "$BEGIN" "$HOSTS"; }
strip_block() { sed "/^$BEGIN\$/,/^$END\$/d" "$HOSTS"; }
flush() { /usr/bin/dscacheutil -flushcache; /usr/bin/killall -HUP mDNSResponder 2>/dev/null; }

if /usr/bin/nc -z -G 1 "$IP" 443 >/dev/null 2>&1; then
  if ! has_block; then
    tmp=$(mktemp)
    { strip_block; echo "$BEGIN"; for d in $DOMAINS; do printf '%s\t%s\n' "$IP" "$d"; done; echo "$END"; } > "$tmp"
    cat "$tmp" > "$HOSTS"; rm -f "$tmp"; flush
  fi
else
  if has_block; then
    tmp=$(mktemp); strip_block > "$tmp"; cat "$tmp" > "$HOSTS"; rm -f "$tmp"; flush
  fi
fi
exit 0
