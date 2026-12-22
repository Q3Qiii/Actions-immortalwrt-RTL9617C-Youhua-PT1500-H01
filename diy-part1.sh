#!/bin/bash
#
# 基于 P3TERX/Actions-OpenWrt 模板改造
# File name: diy-part1.sh
# Description: RTL9617C OpenWrt DIY script part 1（在 feeds update 之前运行，cwd = openwrt 根目录）
#
# 本仓库（Actions-immortalwrt-RTL9617C-Youhua-PT1500-H01）用途：
#   把 crysister/rtl9617c-immortalwrt（master）编成 PT1500-H01 固件，内置：
#     - crysister 核心：PON / PE / QoS-v2 / IPTV-v2（来自 feeds/rtl9617c）
#     - luci-app-rtl9617c-status-temp（来自 feeds/rtl9617c_toys）
#     - 中文 LuCI + 原生 uhttpd
#
#   固件明确不含：frpc / zerotier / homeproxy / passwall2 / openclash /
#   mosdns / lucky / gecoosac / upnp / argon 主题。
#   对应配置见 configs/taurus.config 第 6 节（is not set）。
#

set -o pipefail

echo "=========================================="
echo "拉取可选插件 (diy-part1.sh - RTL9617C)"
echo "=========================================="

# 修复 crysister/rtl9617c-immortalwrt 上游 image/Makefile 中的包名拼写错误：
# net/conntrack-tools 只产出 conntrack / conntrackd，没有名为 conntrack-tools 的包，
# 在 PER_DEVICE_ROOTFS=y 下会导致最后 apk 组装 rootfs 报 "conntrack-tools (no such package)"。
# 上游已把 target 目录改名为 taurus（Realtek Taurus 家族），兼容旧名回退
IMG_MK="target/linux/taurus/image/Makefile"
[ -f "$IMG_MK" ] || IMG_MK="target/linux/rtl9617c/image/Makefile"
if [ -f "$IMG_MK" ] && grep -qw 'conntrack-tools' "$IMG_MK"; then
  sed -i 's/\bconntrack-tools\b/conntrack/g' "$IMG_MK"
  echo "✅ 已修正 $IMG_MK 中的 conntrack-tools -> conntrack"
fi

PKG_DIR="package/custom"
mkdir -p "$PKG_DIR"

# ---------------------------------------------------------
# 追加 rtl9617c-toys feed
# 用途：luci-app-rtl9617c-status-temp（概览页 CPU 温度）的唯一来源
# ---------------------------------------------------------
if ! grep -q '^src-git[[:space:]]\+rtl9617c_toys[[:space:]]' feeds.conf.default; then
  echo 'src-git rtl9617c_toys https://github.com/crysister/rtl9617c-toys.git;main' >> feeds.conf.default
  echo "✅ 已追加 rtl9617c_toys feed"
fi

# ---------------------------------------------------------
# 外部插件拉取工具（预留）
# 以后需要从 GitHub 拉某个插件进固件时复用此函数，例如：
#   clone https://github.com/owner/repo "$PKG_DIR/luci-app-xxx" master
# 拉完后记得在 configs/taurus.config 里把对应 CONFIG_PACKAGE_*=y 打开。
# ---------------------------------------------------------
clone() {  # clone <url> <dir> [branch]
  local url="$1" dir="$2" br="$3"
  [ -d "$dir" ] && { echo "已存在，跳过: $dir"; return 0; }
  echo "--- git clone $url -> $dir ---"
  if [ -n "$br" ]; then
    git clone --depth 1 -b "$br" "$url" "$dir" 2>&1 | tail -3
  else
    git clone --depth 1 "$url" "$dir" 2>&1 | tail -3
  fi
  if [ -d "$dir" ]; then
    echo "✅ 克隆成功: $dir"
    return 0
  fi
  echo "::error::克隆失败: $url"
  return 1
}

# ---------------------------------------------------------
# 兜底：直接克隆 luci-app-rtl9617c-client-stats
# 原因：上游 rtl9617c_toys 的 feeds 索引可能漏收该包（2026-12-18 的 run#50211418416
#   中 toys.index 只有 pon-bridge / status-temp），包没进 package/feeds 后
#   CONFIG_PACKAGE_luci-app-rtl9617c-client-stats 会被 defconfig 直接丢弃。
#   这里把包直接放进 package/custom，绕开 feed 索引，包名与校验清单保持一致。
# 注：若上游 feed 将来正常收录同名包，package/custom 优先，构建只会给出
#   duplicate package 提示，不影响产物。
# ---------------------------------------------------------
CS_PKG="luci-app-rtl9617c-client-stats"
if [ ! -d "$PKG_DIR/$CS_PKG" ]; then
  CS_SRC="$PKG_DIR/.${CS_PKG}-src"
  rm -rf "$CS_SRC"
  if clone https://github.com/crysister/rtl9617c-toys.git "$CS_SRC" main; then
    if [ -d "$CS_SRC/$CS_PKG" ]; then
      cp -r "$CS_SRC/$CS_PKG" "$PKG_DIR/"
      echo "✅ 已从 rtl9617c-toys 复制 $CS_PKG 到 $PKG_DIR"
      # 上游该 Makefile 缺少 "call BuildPackage" 字样（只有 include luci.mk），
      # 而 OpenWrt include/scan.mk 是靠 `grep 'call (BuildPackage|...)'` 文本匹配
      # 来索引包的，缺这一行会导致整包（含 i18n 包）不被 scan/feeds 收录。
      # status-temp 能进索引，正是因为它末尾有 "# call BuildPackage ..." 注释。
      CS_MK="$PKG_DIR/$CS_PKG/Makefile"
      if [ -f "$CS_MK" ] && ! grep -q 'call BuildPackage' "$CS_MK"; then
        printf '\n# call BuildPackage - OpenWrt buildroot signature\n' >> "$CS_MK"
        echo "✅ 已补齐 $CS_PKG/Makefile 的 BuildPackage 标记（scan.mk 依赖此行索引）"
      fi
    else
      echo "::error::$CS_SRC 中找不到 $CS_PKG"
    fi
    rm -rf "$CS_SRC"
  fi
fi

echo "=========================================="
echo "diy-part1.sh 完成"
echo "=========================================="
