#!/usr/bin/env bash
# =============================================================================
# 按 SoC 把 Airoha NPU / PPE 卸载补丁注入 PonWrt 源码树
#
# 规则：
#   an7581 -> 931 + 932 + 933
#   an7583 -> 932（931/933 的核心逻辑仅对 AN7581 生效，且其通用改动未在
#             AN7583 上验证，见 patches/README.md）
#
# 补丁来源：zsyn666/ponwrt-ung00a @ 956edfb（派生自 pbs05/ponwrt）
#
# 用法：
#   bash scripts/apply-npu-patches.sh <soc> <ponwrt目录> [补丁目录] [报告文件]
#
# 行为：
#   1. 校验 patches/sha256sums，防止补丁被改坏
#   2. 目标目录已有同名补丁时：内容相同 -> 跳过；内容不同 -> 报错
#   3. 复制所选补丁到 target/linux/airoha/patches-6.18/
# =============================================================================
set -euo pipefail

SOC="${1:-}"
PONWRT_DIR="${2:-ponwrt}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PATCH_DIR="${3:-$SCRIPT_DIR/../patches}"
REPORT="${4:-}"

if [ -z "$SOC" ] || [ ! -d "$PONWRT_DIR" ]; then
  echo "用法: $0 <an7581|an7583> <ponwrt目录> [补丁目录] [报告文件]" >&2
  exit 1
fi

case "$SOC" in
  an7581)
    SELECTED=(
      "931-net-airoha-fix-wan-ipv6-pppoe-flow-offload.patch"
      "932-net-airoha-ppe-support-bridge-fdb-port-offload.patch"
      "933-net-airoha-program-an7581-ipv6-route-source-mac.patch"
    )
    ;;
  an7583)
    SELECTED=(
      "932-net-airoha-ppe-support-bridge-fdb-port-offload.patch"
    )
    ;;
  *)
    echo "错误：不支持的 SoC: $SOC（只支持 an7581 / an7583）" >&2
    exit 1
    ;;
esac

DEST="$PONWRT_DIR/target/linux/airoha/patches-6.18"

if [ ! -d "$DEST" ]; then
  echo "错误：目标补丁目录不存在: $DEST（PonWrt 源码结构变了？）" >&2
  exit 1
fi
if [ ! -d "$PATCH_DIR" ]; then
  echo "错误：补丁来源目录不存在: $PATCH_DIR" >&2
  exit 1
fi

# 1) 校验补丁文件完整性（若存在 sha256sums）
if [ -f "$PATCH_DIR/sha256sums" ]; then
  ( cd "$PATCH_DIR" && sha256sum -c sha256sums )
fi

# 2) 逐个检查目标是否已有同名补丁
for f in "${SELECTED[@]}"; do
  src="$PATCH_DIR/$f"
  dst="$DEST/$f"
  if [ ! -f "$src" ]; then
    echo "错误：缺少补丁文件 $src" >&2
    exit 1
  fi
  if [ -f "$dst" ]; then
    if cmp -s "$src" "$dst"; then
      echo "已存在且内容一致，跳过: $f"
      continue
    fi
    echo "错误：目标目录已有同名但内容不同的补丁: $dst" >&2
    echo "      上游可能已合并/改写该补丁，请先核对再更新本仓库的 patches/。" >&2
    exit 1
  fi
done

# 3) 复制
mkdir -p "$DEST"
APPLIED=()
for f in "${SELECTED[@]}"; do
  dst="$DEST/$f"
  if [ ! -f "$dst" ]; then
    cp -f "$PATCH_DIR/$f" "$dst"
    chmod 0644 "$dst"
  fi
  APPLIED+=("$f")
done

echo "已注入的补丁（SoC=$SOC）："
printf '  - %s\n' "${APPLIED[@]}"
echo "目标目录: $DEST"
ls -l "$DEST"/93[1-3]-*.patch 2>/dev/null || true

if [ -n "$REPORT" ]; then
  {
    echo "SoC: $SOC"
    echo "Target dir: $DEST"
    echo "Patches:"
    printf '  - %s\n' "${APPLIED[@]}"
  } > "$REPORT"
fi
