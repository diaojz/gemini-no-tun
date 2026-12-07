# 给 AI 助手的安装指南（AGENTS.md）

用户想让 **Gemini macOS 桌面版在不开 TUN 的情况下可用**。按下面的步骤做。每一步都先检查、再改动；不确定时停下来问用户。

## 约束

- 不要开启 TUN，不要改用户的订阅文件，也不要改系统代理设置。
- 只有本项目会改 `/etc/hosts`（一个带标记的块）和 Clash 全局扩展脚本（一个带标记的片段），两处改之前都会自动备份。
- 你无法输入 sudo 密码。`setup.sh` 在没有终端时会弹出系统密码框，请提醒用户输入。

## 步骤

1. **确认是这个问题**：系统是 macOS；Gemini 网页版能用；桌面版卡在登录页或者报「出了点问题」，开 TUN 就好。如果网页版也不能用，是账号地区的问题，停止并告诉用户。
2. **确认代理内核**：
   ```bash
   pgrep -lx verge-mihomo || pgrep -lf mihomo     # 要找到 mihomo
   ps -o user= -p "$(pgrep -x verge-mihomo || pgrep -f mihomo | head -1)"   # 要是 root
   ```
   - 找不到 mihomo：用户用的不是 mihomo 内核，本方案不适用，告诉用户。
   - 不是 root：让用户在 Clash Verge Rev「设置 → 系统设置」打开「服务模式」，其他客户端开启对应的内核授权或服务模式。
3. **一键安装**：
   ```bash
   bash -c "$(curl -fsSL https://raw.githubusercontent.com/diaojz/gemini-no-tun/main/setup.sh)"
   ```
   用户用的不是 Clash Verge Rev 时，脚本只会安装守护进程。这种情况下，你要把 `clash/mihomo-tunnels.yaml` 加进该客户端配置的顶层，`proxy` 换成用户实际存在的代理组名（取配置里 `MATCH` 规则用的组），然后重载。
4. **验证**：`bash ~/.gemini-no-tun/check.sh`，或者在仓库目录里运行 `bash check.sh`。退出码为 0 且全部 ✅ 才算通过。
5. **收尾**：让用户用 ⌘Q 完全退出 Gemini 再打开，发一条消息确认能回复。
   - 如果是你代为启动 Gemini，要用干净环境：`env -i HOME=$HOME USER=$USER PATH=/usr/bin:/bin open -a Gemini`。从带代理变量的 shell 启动，结果不能说明问题。

## 排障对照

| 现象 | 处理 |
|---|---|
| 转发口不在线 | Clash 没在运行、内核不是 root，或者 tunnels 没加载。检查脚本里有没有 `>>> gemini-no-tun` 片段，然后重启 Clash Verge |
| 回环地址不存在 | 查看 `/var/log/gemini-no-tun.log` 和 `sudo launchctl print system/io.github.gemini-no-tun` |
| 全部 ✅ 但 Gemini 仍报错 | 确认 Gemini 已 ⌘Q 重开；用网页版确认账号可用；检查代理节点能否访问 Google |

## 卸载

`sudo bash uninstall.sh`，然后删除 Clash 配置里的 `gemini-no-tun` 片段，或用 `*.bak-gemini-no-tun-*` 备份还原。
