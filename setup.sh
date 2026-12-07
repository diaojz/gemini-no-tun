#!/bin/bash
# gemini-no-tun 一键安装（macOS）
#   bash -c "$(curl -fsSL https://raw.githubusercontent.com/diaojz/gemini-no-tun/main/setup.sh)"
# 或在仓库目录里：bash setup.sh
# 做的事：① 安装守护进程（需管理员密码）② 给 Clash Verge Rev 全局扩展脚本加转发并重启 Verge ③ 自检
set -euo pipefail
REPO_TAR="https://github.com/diaojz/gemini-no-tun/archive/refs/heads/main.tar.gz"
VERGE_DIR="$HOME/Library/Application Support/io.github.clash-verge-rev.clash-verge-rev"
VERGE_SCRIPT="${VERGE_SCRIPT:-$VERGE_DIR/profiles/Script.js}"
say(){ printf '\n==> %s\n' "$1"; }
die(){ echo "❌ $1" >&2; exit 1; }
[ "$(uname)" = Darwin ] || die "仅支持 macOS"
[ "$(id -u)" != 0 ] || die "请用普通用户运行（不要 sudo），需要权限时脚本会自己要"

# 0. 拿到项目文件
DIR="$(cd "$(dirname "${BASH_SOURCE[0]:-.}")" 2>/dev/null && pwd || pwd)"
if [ ! -f "$DIR/guard.sh" ]; then
  DIR="$HOME/.gemini-no-tun"; say "下载项目到 $DIR"
  mkdir -p "$DIR"; curl -fsSL "$REPO_TAR" | tar xz -C "$DIR" --strip-components 1
fi

# 1. 检查 Clash 内核是否以 root 运行（绑定 127.77.0.1:443 需要）
say "检查 Clash 内核"
PID=$(pgrep -x verge-mihomo || pgrep -x mihomo || pgrep -f 'mihomo' | head -1 || true)
if [ -z "$PID" ]; then
  echo "⚠️  没找到运行中的 mihomo 内核。请先打开 Clash（mihomo 内核）再运行本脚本。"
elif [ "$(ps -o user= -p "$PID" | tr -d ' ')" != root ]; then
  echo "⚠️  mihomo 不是以 root 运行，绑定不了 443 端口。"
  echo "    Clash Verge Rev：设置 → 系统设置 → 打开「服务模式」（安装服务）后重新运行本脚本。"
else
  echo "✅ mihomo 以 root 运行"
fi

# 2. 安装守护进程（先建回环地址，Clash 才能在 127.77.0.1 上监听）
say "安装守护进程（需要管理员密码）"
STAGE=$(mktemp -d /tmp/gemini-no-tun.XXXXXX)   # root 进程可能读不了「文稿」等受保护目录
cp "$DIR"/guard.sh "$DIR"/install.sh "$DIR"/io.github.gemini-no-tun.plist "$STAGE"/
if sudo -n true 2>/dev/null || [ -t 0 ]; then
  sudo bash "$STAGE/install.sh"
else
  out=$(osascript -e "do shell script \"bash '$STAGE/install.sh'\" with administrator privileges") || die "未获得管理员权限"
  printf '%s\n' "$out" | tr '\r' '\n'
fi

# 3. Clash 转发配置
say "配置 Clash 转发"
if [ -f "$VERGE_SCRIPT" ]; then
  if grep -q '>>> gemini-no-tun' "$VERGE_SCRIPT"; then
    echo "✅ Verge 全局扩展脚本里已有 gemini-no-tun 片段，跳过"
  else
    BAK="$VERGE_SCRIPT.bak-gemini-no-tun-$(date +%Y%m%d%H%M%S)"; cp "$VERGE_SCRIPT" "$BAK"
    SNIP=$(mktemp); sed -n '/>>> gemini-no-tun/,/<<< gemini-no-tun/p' "$DIR/clash/verge-script.js" > "$SNIP"
    OUT=$(mktemp)
    # 在最后一个「return config」行之前插入片段
    if SNIP="$SNIP" perl -0777 -ne '
        BEGIN { local $/; open my $f, "<", $ENV{SNIP} or die; $s = <$f>; }
        my @m; while (/^[ \t]*return\s+config\s*;?[ \t]*$/mg) { push @m, $-[0]; }
        exit 3 unless @m; my $p = $m[-1];
        print substr($_, 0, $p), $s, substr($_, $p);
      ' "$VERGE_SCRIPT" > "$OUT"; then
      cat "$OUT" > "$VERGE_SCRIPT"; echo "✅ 已写入 Verge 全局扩展脚本（备份：${BAK}）"
    else
      echo "⚠️  没找到 main() 里的 return config，未修改。请按 README 手动粘贴 clash/verge-script.js"
    fi
    rm -f "$SNIP" "$OUT"
  fi
  if ! nc -z -G 1 127.77.0.1 443 2>/dev/null && pgrep -x clash-verge >/dev/null; then
    echo "重启 Clash Verge 让配置生效（几秒内网络会短暂中断）"
    osascript -e 'quit app "Clash Verge"' || true
    for _ in $(seq 20); do pgrep -x clash-verge >/dev/null || break; sleep 1; done
    open -a "Clash Verge"
  fi
else
  echo "⚠️  未检测到 Clash Verge Rev。其他 mihomo 客户端请把 clash/mihomo-tunnels.yaml 加进配置（proxy 改成你的代理组名）并重载。"
fi

# 4. 等转发口上线（守护进程随后 10 秒内写 hosts）并自检
say "等待转发口上线"
for _ in $(seq 40); do nc -z -G 1 127.77.0.1 443 2>/dev/null && break; sleep 1; done
for _ in $(seq 15); do grep -q '>>> gemini-no-tun' /etc/hosts && break; sleep 1; done
say "自检"
bash "$DIR/check.sh" && printf '\n🎉 完成。完全退出 Gemini（⌘Q）后重新打开即可。卸载：sudo bash %s/uninstall.sh\n' "$DIR"
