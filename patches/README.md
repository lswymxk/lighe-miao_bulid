# NPU / PPE 卸载补丁（按 SoC 注入）

这三个补丁来自 [zsyn666/ponwrt-ung00a](https://github.com/zsyn666/ponwrt-ung00a)（commit `956edfb`，
基于 pbs05/ponwrt），用于修复 AN7581 上 WAN IPv6 PPPoE 硬件流卸载、网桥出口卸载和
IPv6 路由源 MAC 槽位的问题。原样保存，未做修改；`sha256sums` 记录校验和。

## 注入规则

| SoC | 注入的补丁 |
| --- | --- |
| **an7581** | `931` + `932` + `933` |
| **an7583** | 仅 `932` |

规则由 [`scripts/apply-npu-patches.sh`](../scripts/apply-npu-patches.sh) 在 CI 中执行，
目标目录是 `ponwrt/target/linux/airoha/patches-6.18/`。

## 为什么这样分

- **931**（IPv6 PPPoE 硬件流卸载修复）里，NPU 统计豁免等逻辑用 `airoha_is_7581()` 守卫，
  只对 AN7581 生效；而其中 MTU/帧长 +16、保留 PPPoE ID、禁止非桥报文落入 L2 子流等
  通用改动**没有 SoC 守卫**，会在 AN7583 上实际生效但未经实机验证，所以 AN7583 不打。
- **933**（IPv6 路由源 MAC 槽位）的核心逻辑全部在 `airoha_is_7581(eth)` 里，对 AN7583
  不执行；它对 931 的改动有依赖关系，所以只和 931 一起在 AN7581 上使用。
- **932**（网桥从属端口卸载）用 `br_fdb_find_port()` 解析真实出口，没有任何 SoC 判断，
  与 7581/7583 无关，因此两个 SoC 都打。
- 932 依赖内核开启 `CONFIG_BRIDGE`（补丁内有 `#if IS_ENABLED(CONFIG_BRIDGE)`）。

## 注意

- OpenWrt 按文件名顺序应用补丁，930 → 931 → 932 → 933，顺序正确。
- 上游 pbs05/ponwrt 如果将来合并了这些补丁，`apply-npu-patches.sh` 会检测到目标目录
  已有同名文件：内容相同则跳过，内容不同则报错停止，不会静默覆盖。
- 这些是第三方社区补丁，首次构建需确认补丁能干净应用；若内核升级导致 hunk 冲突，
  构建会失败，需要重新生成补丁。
- 在 `workflow` 里可以通过 `apply_npu_patches` 开关关闭注入（默认开启），用于 A/B 对照。
