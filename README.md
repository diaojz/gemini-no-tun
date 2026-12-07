# gemini-no-tun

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
- 代理用 **mihomo（Clash Meta）内核**：Clash Verge Rev、Mihomo Party、ClashX Meta 都可以。原版 Clash、Surge、Shadowrocket 不支持 `tunnels`，不适用。
- Google 账号所在地区支持 Gemini（这一点和网络无关）

## 安装（3 步，约 3 分钟）

### 1. 下载

```bash
git clone https://github.com/<用户名>/gemini-no-tun.git ~/gemini-no-tun
cd ~/gemini-no-tun
```

### 2. 给 Clash 加转发

**Clash Verge Rev**：打开「订阅」页，右键「全局扩展脚本」（Script），选择「编辑文件」。把 [`clash/verge-script.js`](clash/verge-script.js) 的内容粘到 `main` 函数里 `return config` 的上一行，保存，再点一下当前订阅让它重新生效。改完后的样子大致如下：

```js
function main(config, profileName) {
  // >>> gemini-no-tun
  ...粘贴的内容...
  // <<< gemini-no-tun
  return config;
}
```

这样写对所有订阅都生效，换订阅也不会丢。代理组会自动取订阅最后一条 `MATCH` 规则所用的组。

**其他 mihomo 客户端**：把 [`clash/mihomo-tunnels.yaml`](clash/mihomo-tunnels.yaml) 加到配置的顶层，`proxy` 改成你实际的代理组名。

检查：`nc -z 127.77.0.1 443 && echo 在线`。第 3 步装完之前地址还不存在，这里报不在线是正常的。

### 3. 安装守护进程

```bash
sudo bash install.sh
bash check.sh      # 全部 ✅ 即可
```

然后**完全退出 Gemini.app（⌘Q）再重新打开**，登录或发一条消息试试。

## 卸载

```bash
sudo bash uninstall.sh
```

再删掉 Clash 里 `gemini-no-tun` 那段配置。安装时 hosts 自动备份到 `/etc/hosts.bak-gemini-no-tun-<时间>`。

## 会动到哪些地方

| 位置 | 改动 |
|---|---|
| `/etc/hosts` | 末尾一个带 `# >>> gemini-no-tun >>>` 标记的 3 行块，原有内容不动 |
| `lo0` 回环网卡 | 加一个地址 `127.77.0.1` |
| `/Library/LaunchDaemons/io.github.gemini-no-tun.plist` | 守护进程 |
| `/Library/Application Support/gemini-no-tun/guard.sh` | 守护脚本（约 25 行，建议先读一遍） |
| Clash 配置 | `tunnels` 两条 |

**不影响**：其他网站、局域网、其他 Google 域名的走向，以及走系统代理的 App。

## 排障

- `check.sh` 显示转发口不在线：Clash 没在运行，或者 tunnels 没生效。在 Verge 的「订阅」页重新点一下当前订阅。
- 全部 ✅ 但 Gemini 还是不行：确认已经 ⌘Q 完全退出 Gemini 并重开；再用网页版确认这个账号本身能用 Gemini。
- 日志：`/var/log/gemini-no-tun.log`

## License

MIT
