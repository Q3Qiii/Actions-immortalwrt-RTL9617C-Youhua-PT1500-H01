#!/bin/bash
#
# 基于 P3TERX/Actions-OpenWrt 模板改造
# File name: diy-part2.sh
# Description: RTL9617C OpenWrt DIY script part 2（在 .config 加载之后运行，cwd = openwrt 根目录）
#
#   1) 时区 Asia/Shanghai (CST-8)
#   2) 校验 files/www/iptv.m3u8 是否被带入（只校验，不生成）
#
# 本仓库原则：**除下面这两项，其余全部保持 ponwrt 上游默认**。
#   - 不改默认 LAN 地址（上游 192.168.1.1）
#   - 不改主机名（上游 OpenWrt）
#   - 不改主题（ponwrt 用 ImmortalWrt 的 luci feeds，默认已是 argon）
#   - 不加固件版本后缀（保持上游 DISTRIB_DESCRIPTION 原样）
#
# 想改其中任何一项时，在对应位置显式加回改写逻辑即可。

set -euo pipefail

echo "=========================================="
echo "默认值定制：时区 (diy-part2.sh)"
echo "=========================================="

# ---------------------------------------------------------
# 1. 修改 config_generate 的默认值（首次开机生成的 /etc/config/system）
#   只动时区，LAN / 主机名等保持上游。
# ---------------------------------------------------------
CFG="package/base-files/files/bin/config_generate"

if [ -f "$CFG" ]; then
  # config_generate 使用 set system.@system[-1].timezone=... 的写法
  sed -i "s/set system.@system\[-1\].timezone='GMT0'/set system.@system[-1].timezone='CST-8'/" "$CFG"
  sed -i "s/set system.@system\[-1\].zonename='UTC'/set system.@system[-1].zonename='Asia\/Shanghai'/" "$CFG"
  # 兼容旧格式 option timezone
  sed -i "s/option timezone.*/option timezone 'CST-8'/" "$CFG"
  sed -i "s/option zonename.*/option zonename 'Asia\/Shanghai'/" "$CFG"

  # NTP 默认服务器改为三个国内地址。上游不同树初始值不同，两套都兼容：
  #   crysister 树：time.apple.com / time1.google.com / time.cloudflare.com / pool.ntp.org
  #   lyq1996  树：0.openwrt.pool.ntp.org / 1 / 2 / 3 .openwrt.pool.ntp.org
  sed -i \
    -e "s/add_list system.ntp.server='time.apple.com'/add_list system.ntp.server='ntp.aliyun.com'/" \
    -e "s/add_list system.ntp.server='time1.google.com'/add_list system.ntp.server='ntp.tencent.com'/" \
    -e "s/add_list system.ntp.server='time.cloudflare.com'/add_list system.ntp.server='cn.pool.ntp.org'/" \
    -e "s/add_list system.ntp.server='0.openwrt.pool.ntp.org'/add_list system.ntp.server='ntp.aliyun.com'/" \
    -e "s/add_list system.ntp.server='1.openwrt.pool.ntp.org'/add_list system.ntp.server='ntp.tencent.com'/" \
    -e "s/add_list system.ntp.server='2.openwrt.pool.ntp.org'/add_list system.ntp.server='cn.pool.ntp.org'/" \
    "$CFG"
  # 删除上游多余的初始 NTP 项
  sed -i \
    -e "/add_list system.ntp.server='pool.ntp.org'/d" \
    -e "/add_list system.ntp.server='3.openwrt.pool.ntp.org'/d" \
    "$CFG"

  # 校验：时区必须成功替换（关键）；NTP 替换失败只告警，避免上游改格式导致整条流水线中断
  if ! grep -q "timezone='CST-8'" "$CFG"; then
    echo "::error::config_generate 默认时区替换失败，请检查上游格式是否变化"
    exit 1
  fi
  if grep -q "ntp.server='ntp.aliyun.com'" "$CFG"; then
    echo "✅ config_generate 默认时区 -> CST-8 / Asia/Shanghai，NTP -> ntp.aliyun.com / ntp.tencent.com / cn.pool.ntp.org"
  else
    echo "::warning::config_generate NTP 未按预期替换（上游格式可能已变化），已跳过，不影响编译"
  fi
else
  echo "::warning::未找到 $CFG，跳过默认值修改"
fi

# ---------------------------------------------------------
# 2. 校验 IPTV 列表已随 files/ 带入
#    workflow 在上一步已执行 `mv files openwrt/files`，OpenWrt 构建系统会把
#    files/ 的内容原样覆盖进 rootfs。这里只做存在性与内容校验，出问题早报错。
#    → 最终固件里的路径：/www/iptv.m3u8
#    → 访问地址：http://192.168.1.1/iptv.m3u8
# ---------------------------------------------------------
IPTV="files/www/iptv.m3u8"

if [ -f "$IPTV" ]; then
  if head -n 1 "$IPTV" | grep -q '^#EXTM3U'; then
    echo "✅ IPTV 列表已带入: /www/iptv.m3u8 ($(grep -c '^#EXTINF' "$IPTV") 个频道, $(wc -c < "$IPTV") 字节)"
  else
    echo "::error::$IPTV 首行不是 #EXTM3U，文件可能损坏"
    exit 1
  fi
else
  echo "::warning::files/www/iptv.m3u8 不存在，固件将不含 IPTV 列表"
fi

echo "=========================================="
echo "diy-part2.sh 完成"
echo "=========================================="
