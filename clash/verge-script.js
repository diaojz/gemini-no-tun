// Clash Verge Rev「全局扩展脚本」片段：放进 main() 里 return config 的上一行（setup.sh 会自动做）。
// 对所有订阅生效，切订阅不丢。代理组自动取订阅最后一条 MATCH 规则用的组。
  // >>> gemini-no-tun
  {
    const matchRule = (config.rules || []).find((r) => r.startsWith("MATCH,"));
    const gProxy = matchRule ? matchRule.split(",")[1] : null; // 也可写死成你的代理组名，如 "节点选择"
    if (gProxy) {
      const gT = (port) => ({ network: ["tcp"], address: `127.77.0.1:${port}`, target: `www.googleapis.com:${port}`, proxy: gProxy });
      config.tunnels = [...(config.tunnels || []).filter((t) => !String(t.address || t).includes("127.77.0.1")), gT(443), gT(80)];
    }
  }
  // <<< gemini-no-tun
