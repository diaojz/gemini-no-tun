# gemini-no-tun

> Make the Gemini macOS desktop app work behind a Clash (mihomo) system proxy **without TUN mode**. Only the 3 Google auth domains are redirected; nothing else changes.

让 **Gemini Mac 桌面版（Gemini.app）不开 TUN 模式也能登录和聊天**。只接管 3 个 Google 登录域名，其他网络行为不变。

## 你是不是这个问题

- Clash 系统代理开着，Chrome 里 Gemini 网页版正常
- Gemini.app 登录时浏览器显示「Authorization flow complete」，App 却一直停在登录页；或登录后聊天总报「出了点问题」
- 打开 TUN 模式就好，关掉就坏

## 原因

Gemini.app 的聊天请求认系统代理，但**登录和刷新凭证**走的是 Google 自带的另一套网络栈，它不读系统代理和 `HTTPS_PROXY`，直接连 `www.googleapis.com`。直连不通，拿不到 token，就卡在登录页或者报错。TUN 能解决，是因为它在网卡层把所有流量都接管了。

## 思路

```
Gemini.app ──(hosts)──▶ 127.77.0.1:443 ──(Clash tunnels)──▶ 代理节点 ──▶ www.googleapis.com
```

1. 在回环网卡上加一个专用地址 `127.77.0.1`，不占用 `127.0.0.1:443`。
2. Clash（mihomo 内核）的 `tunnels` 在 `127.77.0.1:443/80` 监听，原样经代理转发到 `www.googleapis.com`。Google 前端按 SNI 分发，3 个域名共用这个入口，证书是 Google 的真证书，不涉及任何证书伪造。
3. `/etc/hosts` 把 `www.googleapis.com`、`oauth2.googleapis.com`、`accounts.google.com` 指向 `127.77.0.1`。
4. 一个 root 守护进程每 10 秒检查一次：**Clash 转发口在线才写入 hosts，不在线自动撤掉**。所以关掉 Clash 也不会把 Google 登录搞坏；SwitchHosts 等工具覆盖了 hosts，它也会自动补回。

## 前提

- macOS
- 代理用 **mihomo（Clash Meta）内核**，并且**内核以 root 运行**。Clash Verge Rev 需要在「设置 → 系统设置」里打开「服务模式」。macOS 不允许普通进程在 `127.77.0.1:443` 这样的指定地址上监听低端口。原版 Clash、Surge、Shadowrocket 不支持 `tunnels`，不适用。
- Google 账号在网页版能正常用 Gemini。账号地区不支持的话，这个工具也解决不了。

## 一键安装（推荐）

打开「终端」，粘贴下面这行后回车。中途会要你输入一次 Mac 开机密码：

```bash
bash -c "$(curl -fsSL https://raw.githubusercontent.com/diaojz/gemini-no-tun/main/setup.sh)"
```

脚本会依次做这些事：
1. 检查 Clash 内核是否以 root 运行
2. 安装守护进程，hosts 会先自动备份
3. 把转发配置写进 Clash Verge Rev 的全局扩展脚本（`Script.js` 会先自动备份），然后重启 Verge
4. 自检

看到 🎉 之后，**完全退出 Gemini（⌘Q）再重新打开**。

### 交给 AI 装

把本仓库链接发给 Claude Code、Codex、Cursor 这类能执行命令的 AI，说一句：

> 按这个仓库的 AGENTS.md 帮我装好，让 Gemini 桌面版不开 TUN 也能用

AI 会按 [AGENTS.md](AGENTS.md) 的步骤排查、安装和验证。你只需要在弹出密码框时输入一次密码。

## 手动安装

如果不用 Clash Verge Rev，或者想自己一步步来，按下面 3 步操作。

### 1. 下载

```bash
git clone https://github.com/diaojz/gemini-no-tun.git ~/gemini-no-tun
cd ~/gemini-no-tun
```

### 2. 安装守护进程

这一步要先做：它会创建回环地址，Clash 之后才能在这个地址上监听。

```bash
sudo bash install.sh
```

### 3. 给 Clash 加转发

**Clash Verge Rev**：打开「订阅」页，右键「全局扩展脚本」，选「编辑文件」。把 [`clash/verge-script.js`](clash/verge-script.js) 里 `>>> gemini-no-tun` 到 `<<< gemini-no-tun` 之间的内容，粘到 `main` 函数中 `return config` 的上一行，保存，然后重启 Verge。这样配置对所有订阅生效，换订阅也不会丢；代理组自动取订阅最后一条 `MATCH` 规则所用的组。

**其他 mihomo 客户端**：把 [`clash/mihomo-tunnels.yaml`](clash/mihomo-tunnels.yaml) 加到配置的顶层，`proxy` 改成你实际的代理组名，然后重载配置。

最后运行 `bash check.sh`，全部显示 ✅ 后用 ⌘Q 退出 Gemini 再重新打开。

## 卸载

```bash
sudo bash uninstall.sh      # 一键安装的项目目录在 ~/.gemini-no-tun
```

然后删掉 Clash 配置里的 `gemini-no-tun` 片段，或者用 `Script.js.bak-gemini-no-tun-<时间>` 还原，再重启 Clash。hosts 在安装时已备份到 `/etc/hosts.bak-gemini-no-tun-<时间>`。

## 会动到哪些地方

| 位置 | 改动 |
|---|---|
| `/etc/hosts` | 末尾一个带 `# >>> gemini-no-tun >>>` 标记的 3 行块，原有内容不动 |
| `lo0` 回环网卡 | 加一个地址 `127.77.0.1` |
| `/Library/LaunchDaemons/io.github.gemini-no-tun.plist` | 守护进程 |
| `/Library/Application Support/gemini-no-tun/guard.sh` | 守护脚本（约 25 行，建议先读一遍） |
| Clash 配置 | `tunnels` 两条（Verge 全局扩展脚本里一个带标记的片段，改前自动备份） |

**不影响**：其他网站、局域网、其他 Google 域名的走向，以及走系统代理的 App。

## 排障

- 转发口不在线：确认 Clash 在运行、已开服务模式（root）、tunnels 已生效；改完配置后重启 Verge。
- 刚装完，或重启电脑后不通：守护进程 10 秒内会补好 hosts；如果 Verge 启动比回环地址早，转发口会起不来，重启一次 Verge 即可。
- 全部 ✅ 但 Gemini 还是不行：确认已经 ⌘Q 完全退出 Gemini 并重开；再用网页版确认这个账号本身能用 Gemini。
- 日志：`/var/log/gemini-no-tun.log`

## License

MIT
