# Actions-immortalwrt-RTL9617C-Youhua-PT1500-H01

用 GitHub Actions 在线编译 **友华 PT1500-H01（2.5G）** 的 ImmortalWrt 固件。本仓库只是 Actions 配置仓库，固件源码来自 [crysister/rtl9617c-immortalwrt](https://github.com/crysister/rtl9617c-immortalwrt)（`master` 分支，Linux 6.18，Realtek RTL9617C 原生支持）。

## 当前固件内容

定位于 **PT1500-H01**（`youhua_pt1500_h01_2p5g`，无 Wi-Fi、无电话口）。

### 核心插件（crysister）

| 软件包 | 作用 |
|---|---|
| `rtl9617c-pon-control` | PON 控制套件（OAM/OMCI、身份认证、状态、LED） |
| `rtl9617c-pe-offload` + `luci-app-rtl9617c-pe` | PE0/PE1 双核协处理器卸载驱动与看板 |
| `luci-app-rtl9617c-pon` | ONU 管理界面：光功率 DDMI、LOID/SN、CPU 频率与动态调频、TRNG 等 |
| `luci-app-rtl9617c-qos-v2` | QoS v2：首包 DPI、8-VoQ 硬件队列、POL2 限速与审计 |
| `luci-app-rtl9617c-iptv-v2` | IPTV v2 融合中心；自动带入 `rtl9617c-iptv-msd`、`rtl9617c-iptv-m2u-joiner`、`rtp2httpd`、`msd_lite`、`udpxy`、`omcproxy` |

### 状态概览（温度 / 客户端统计）与中文

- `luci-app-rtl9617c-status-temp` + `luci-i18n-rtl9617c-status-temp-zh-cn`：在 LuCI「状态 → 概览」显示 SoC/CPU 实时温度（来自 [crysister/rtl9617c-toys](https://github.com/crysister/rtl9617c-toys) feed）
- `luci-app-rtl9617c-client-stats` + `luci-i18n-rtl9617c-client-stats-zh-cn`：在「状态 → 概览」的 DHCP 租约表追加 **IPv6 地址 / 上行速率 / 下行速率 / 累计流量** 四列。数据取自硬件 host-police 计数器（`/sys/kernel/debug/rtl9617c_te/hostpol`），由进程内 ucode RPC 读取，**L3 硬件加速（PE offload）开启时统计依然准确**；运行时包装 `view.status.include.40_dhcp`，不修改 `feeds/luci` 源码（同样来自 `rtl9617c-toys` feed）
- 中文界面：`CONFIG_LUCI_LANG_zh_Hans=y`，包含基础、防火墙、软件包管理及各 RTL9617C 插件的中文语言包
- 主题：仅使用 LuCI 默认 Bootstrap，不安装 Argon 或其他额外主题

### 默认配置

| 项目 | 值 |
|---|---|
| 时区 | `Asia/Shanghai`（`CST-8`） |
| NTP | `ntp.aliyun.com`、`ntp.tencent.com`、`cn.pool.ntp.org` |
| CPU 默认策略 | 上游默认：`userspace` 定频 **1000 MHz**（可在「系统 → CPU 频率」切换动态调频或调整频点） |
| LAN / 主机名 | 保持上游默认（`192.168.1.1`） |
| 音频口 / Wi-Fi | PT1500-H01 无，未包含相关驱动 |
| IPTV 直播列表 | 未打包 `files/www/iptv.m3u8`（IPTV v2 插件已包含，列表可自行配置） |

## 在线编译

1. 打开仓库 **Actions** 页面 → 左侧 **RTL9617C OpenWrt Builder**
2. 点 **Run workflow**，默认参数已按本仓库配置好：

| 输入 | 默认值 | 说明 |
|---|---|---|
| `source` | `crysister/rtl9617c-immortalwrt` | 源码仓库 |
| `branch` | `auto` | 自动匹配 `master` |
| `soc` | `rtl9617c` | 平台 |
| `profile` | `youhua_pt1500_h01_2p5g` | PT1500-H01 |
| `profile_custom` | 留空 | 自定义机型才填 |
| `config_file` | `auto` | 使用 `configs/rtl9617c.config` |
| `upload_release` | `true` | 发布 Release；只想下 Artifacts 选 `false` |
| `reuse_toolchain` | `true` | 命中缓存则跳过工具链编译 |

3. 构建完成：
   - Artifacts / Release 里下载 `immortalwrt-rtl9617c-generic-youhua_pt1500_h01_2p5g-squashfs-sysupgrade.itb`
   - 需要恢复/内存启动时用 `...-initramfs-recovery.itb`

### 更新与缓存

- **每次构建都会重新拉取** `crysister/rtl9617c-immortalwrt` 最新 `master`，并重新 `feeds update -a` 获取 `rtl9617c-packages`、`rtl9617c-toys` 最新提交；平时不运行任何自动检查或定时构建。
- 首次构建没有工具链缓存，需要完整编译工具链（约 30–60 分钟）。
- 之后若 `reuse_toolchain=true` 且工具链指纹未变，会自动复用缓存，仅增量编译固件；若上游改了 GCC/binutils/musl 等工具链，或缓存过期/被驱逐，则会重新编译工具链。
- 可选：先手动跑 **Toolchain Builder** 只编译工具链并写入缓存。

### 后续加插件

- **feed 中已有插件**：在 `configs/rtl9617c.config` 增加 `CONFIG_PACKAGE_xxx=y`（需要中文再加 `luci-i18n-xxx-zh-cn=y`），提交后重新 Run workflow；需要时同步加入 `.github/required-packages.txt` 校验清单。
- **feed 中没有的插件**：在 `diy-part1.sh` 里 clone 到 `package/custom` 或追加 feed，再重新构建。
- 依赖的内核模块 / LuCI 依赖由包自身 `DEPENDS` 自动带入。

## 目录说明

| 路径 | 作用 |
|---|---|
| `.github/workflows/openwrt-builder.yml` | 固件构建：拉源码 → diy 脚本 → feeds/submodule → 配置 → 校验关键包 → 缓存 → 编译 → 上传产物 |
| `.github/workflows/toolchain-builder.yml` | 只编译工具链并写入缓存 |
| `.github/actions/build-env/action.yml` | 构建环境（apt 依赖、clang/lld/llvm、Rust musl 目标、时区等） |
| `.github/scripts/toolchain-fingerprint.sh` | 工具链缓存指纹计算 |
| `.github/required-packages.txt` | `defconfig` 后必选包与禁装包校验 |
| `configs/rtl9617c.config` | 当前精简固件包列表（PON / PE / QoS v2 / IPTV v2 / 温度 / 客户端统计 / 中文） |
| `configs/release.config` | 不追加额外包（依赖由核心包自动带入） |
| `diy-part1.sh` | 追加 `rtl9617c-toys` feed |
| `diy-part2.sh` | 设置默认时区 `Asia/Shanghai` 与三个国内 NTP |
| `.config` | 与 `configs/rtl9617c.config` 同步的兜底配置 |

## 编译依赖说明

- `rtl9617c-pon-control`：Rust `aarch64-unknown-linux-musl`（build-env 已配置）
- `rtl9617c-pe-offload`：`clang` / `lld` / `llvm` 实时编译 Taroko PE 裸机固件
- 工具链缓存 key：`toolchain-v3-<fingerprint>`；下载缓存：`dl-<hash>`

## 关联仓库

- [crysister/rtl9617c-immortalwrt](https://github.com/crysister/rtl9617c-immortalwrt) —— 固件主源码（ImmortalWrt，Linux 6.18）
- [crysister/rtl9617c-packages](https://github.com/crysister/rtl9617c-packages) —— 核心插件 feed（PON/PE/QoS/IPTV 等）
- [crysister/rtl9617c-toys](https://github.com/crysister/rtl9617c-toys) —— 轻量挂件 feed（状态温度、客户端流量统计等）
- [lyq1996/rtl9617c-uboot](https://github.com/lyq1996/rtl9617c-uboot)、[lyq1996/rtl9617c-migration-tools](https://github.com/lyq1996/rtl9617c-migration-tools)、[lyq1996/rtl9617c-factory](https://github.com/lyq1996/rtl9617c-factory) —— 刷机 U-Boot、迁移工具与 factory 镜像工具（本仓库不构建它们）

## 致谢

- [crysister](https://github.com/crysister) —— RTL9617C ImmortalWrt 主树与全栈插件
- [lyq1996](https://github.com/lyq1996) —— RTL9617C 底层驱动与刷机工具
- [P3TERX/Actions-OpenWrt](https://github.com/P3TERX/Actions-OpenWrt) —— GitHub Actions workflow 模板

## License

[MIT](./LICENSE)
