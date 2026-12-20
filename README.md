# JDCloud OpenWRT CI

基于 [VIKINGYFY/OpenWRT-CI)(https://github.com/VIKINGYFY/OpenWRT-CI) 精简而来的云编译工程，**只编译两款设备**：

| 设备型号 | 商品名 | 平台 | 源码中的设备名 |
| --- | --- | --- | --- |
| JDCloud RE-CS-07 | 京东云无线宝 太乙er1 | qualcommax / ipq60xx | `jdcloud_re-cs-07` |
| JDCloud RE-SS-01 | 京东云无线宝 AX1800 Pro | qualcommax / ipq60xx | `jdcloud_re-ss-01` |

默认源码：[VIKINGYFY/immortalwrt](https://github.com/VIKINGYFY/immortalwrt)（`owrt` 分支），即上游工程使用的源码。

---

## 特性

- **矩阵构建**：两款设备共三份固件（RE-CS-07 无 WiFi、RE-SS-01 WiFi、RE-SS-01 无 WiFi）各跑一个独立 job，互不影响。
- **构建缓存**：ccache + 交叉编译工具链，按「源码 + 设备」分别缓存，二次编译快很多。
- **三种触发**：手动运行、每天 05:13（UTC+8）定时、修改 `Config/`、`Scripts/` 后推送。
- **合并发布**：一次运行把两款设备的固件汇总到同一个 Release（若只有一款成功，就只发布成功的那款）。
- **仅测试模式**：`TEST=true` 时只产出 `.config`，不编译，用来验证配置改动。
- **可单编**：手动运行时可只选 RE-CS-07、RE-SS-01（WiFi）或 RE-SS-01-NOWIFI（无 WiFi）。

## 快速开始

1. 新建一个 GitHub 仓库，把本项目全部文件按原目录结构提交上去（`.github/`、`Config/`、`Scripts/` 必须保留）。
2. 仓库 **Settings → Actions → General → Workflow permissions** 选择 **Read and write permissions**（发布 Release 需要）。
3. 打开 **Actions → Build → Run workflow**，`DEVICE` 选 `ALL`，点击运行。
4. 首次编译约 2～3 小时（要编工具链）；之后命中缓存一般 40～80 分钟。

> 首次提交本身也会触发一次编译（`push` 触发），如果不想自动跑，把 `Build.yml` 里的 `push:` 段删掉即可。

## 修改默认参数

| 想改什么 | 改哪里 | 默认值 |
| --- | --- | --- |
| 管理地址 / 主机名 / WiFi 名称密码 / 默认主题 | `.github/workflows/Build.yml` 顶部 `env:` | `192.168.10.1` / `JDCloud` / `JDCloud` / `12345678` / `vantage` |
| 插件、内核模块、编译选项 | `Config/GENERAL.txt` | 见文件内注释 |
| 只对某款设备/版本生效的选项 | `Config/JDCloud-RE-CS-07.txt`、`Config/JDCloud-RE-SS-01.txt`、`Config/JDCloud-RE-SS-01-NoWiFi.txt` | 平台与设备选择、RE-SS-01 无 WiFi 关闭 ath11k 驱动 |
| 第三方插件源 / 打补丁 | `Scripts/Packages.sh`、`Scripts/Handles.sh`、`Scripts/Settings.sh` | 沿用上游 |
| 私有配置（不入库） | 新建 `Config/PRIVATE.txt`，内容会追加到 `.config` | 不存在则跳过 |
| 源码与分支 | `Build.yml` 中 `env.WRT_SOURCE`、`env.WRT_BRANCH` | `VIKINGYFY/immortalwrt` / `owrt` |
| 定时时间 | `Build.yml` 的 `schedule.cron`（UTC 时间） | `13 21 * * *` = 05:13 |

手动运行时还有一个 `PACKAGE` 输入框，可以临时追加配置行，例如：

```text
CONFIG_PACKAGE_luci-app-openclash=y
CONFIG_PACKAGE_luci-app-mosdns=y
```

## 目录结构

```text
.
├── .github/
│   ├── workflows/
│   │   ├── Build.yml            # 主流水线：解析设备 → 矩阵编译 → 汇总发布
│   │   └── Clean.yml            # 定时清理旧 Release / Tag / 运行记录
│   └── scripts/
│       ├── prepare-build-host.sh    # Go / LLVM BPF 工具链准备
│       ├── prepare-i2c-tools.sh     # i2c-tools 依赖修补
│       ├── prepare-rust.sh          # Rust 工具链复用
│       └── rust-prebuilt.mk
├── Config/
│   ├── GENERAL.txt              # 两款设备共用的插件与内核选项
│   ├── JDCloud-RE-CS-07.txt     # RE-CS-07 设备选择（无线关闭）
│   ├── JDCloud-RE-SS-01.txt     # RE-SS-01 设备选择（带 WiFi）
│   └── JDCloud-RE-SS-01-NoWiFi.txt # RE-SS-01 设备选择（无 WiFi，关闭 ath11k 驱动）
└── Scripts/
    ├── Packages.sh              # 拉取第三方插件源
    ├── Handles.sh               # 插件打补丁
    └── Settings.sh              # 默认 IP / 主机名 / WiFi / 主题等定制
```

## 产物说明

每个 Release 里包含两款设备共三份固件的文件（文件名本身带设备名/版本，不会混淆）：

| 文件 | 用途 |
| --- | --- |
| `*-squashfs-factory.bin` | U-Boot 恢复模式刷入，首次刷机用这个 |
| `*-squashfs-sysupgrade.bin` | 已经是 OpenWrt 时，LuCI 后台升级用 |
| `*-nowifi.bin` | RE-SS-01 无 WiFi 版本固件（文件名带 `-nowifi` 后缀，未打包 ath11k 无线驱动与固件） |
| `*.manifest` | 该固件包含的软件包清单 |
| `SHA256SUMS-<设备>.txt` | 校验值 |
| `BUILD-INFO-<设备>.txt` | 源码、分支、提交、平台、内核、编译时间 |
| `Config-*.txt` | 本次实际生效的完整 `.config` |

刷机大致流程（**以你手上 U-Boot 页面的说明为准**）：

1. 断电，按住 reset 键上电，进入 U-Boot 恢复页面（常见为 `192.168.1.1`）。
2. 网线接 LAN 口，电脑设为同网段静态 IP。
3. 上传 `*-squashfs-factory.bin`，等待写盘完成并自动重启。
4. 浏览器打开 `192.168.10.1`（本项目默认地址），首次登录自行设置密码。

## 需要知道的几点

1. **RE-CS-07 目前是无线的版本**：上游 `ipq6010-re-cs-07.dts` 尚未包含无线节点，设备配方本身也会剔除 `ath11k` 系列驱动，所以本项目对 RE-CS-07 走「无 WiFi」流程（会打 nowifi DTS 补丁）。等上游补上无线支持后，把 `Config/JDCloud-RE-CS-07.txt` 里的 `=n` 改成 `=y`、并把 `Build.yml` 矩阵里该设备的 `"wifi":"WIFI-NO"` 改成 `"WIFI-YES"` 即可。
2. **RE-SS-01 同时提供 WiFi 与无 WiFi 两个版本**：默认 `ALL` 会一次编译两款设备共三份固件；WiFi 版使用 `Config/JDCloud-RE-SS-01.txt`，无线驱动由设备配方自动带入；无 WiFi 版使用 `Config/JDCloud-RE-SS-01-NoWiFi.txt`，关闭 `ath11k` 系列驱动与固件并走 nowifi DTS 补丁，产物文件名带 `-nowifi` 后缀。
3. 手动运行 `DEVICE` 可选 `RE-CS-07`、`RE-SS-01`（WiFi）或 `RE-SS-01-NOWIFI`（无 WiFi）；选 `ALL` 则三份全编。如果不想每次自动编译无 WiFi 版，把 `Build.yml` 中 `ALL` 对应矩阵里的 `RE-SS-01-NOWIFI` 项删掉即可。

## 常见问题

**Q：编译到一半提示空间不足？**
A：流水线已把编译目录软链到 `/mnt/build_wrt`（GitHub 上空间更大的一侧），并清理了 dotnet / android / CodeQL 等预装内容；如果仍不够，删掉 `GENERAL.txt` 里不用的插件。

**Q：缓存没生效？**
A：Fork 出来的仓库第一次必然全量编译；GitHub 的缓存总量上限是 10GB，超额后旧缓存会被自动淘汰。

**Q：Release 里只有一款设备的固件？**
A：说明另一款编译失败，看 Actions 日志里对应 job 的报错。常见原因是上游改了设备名或插件源分支。

**Q：`make defconfig` 之后发现某个插件没进配置？**
A：多半是插件名写错或该包已被上游移除，`defconfig` 会静默丢弃不存在的符号，用 `TEST=true` 跑一次拿到 `.config` 对照即可。

**Q：想加第三款设备？**
A：在 `Config/` 里仿照现有文件新建一份（设备名以源码 `target/linux/qualcommax/image/ipq60xx.mk` 里的为准），再到 `Build.yml` 的 `prepare` 步骤里加一个 `case` 分支即可。

**Q：会不会很费 Actions 额度？**
A：一次「两款全编」大约消耗 300 分钟额度。**公开仓库的 Actions 不计费**；如果是私有仓库，建议删掉 `Build.yml` 里的 `schedule:` 段，只在需要时手动触发。

**Q：`push` 触发没反应？**
A：`push` 触发只监听 `main` 分支，且只在 `Config/`、`Scripts/`、`.github/scripts/`、`Build.yml` 变动时生效；分支叫 `master` 的话把 `branches` 改成 `master`。

## 与上游工程的差异

- 只保留两款设备的 `Config`，去掉了 MTK / IPQ807X / X86 / Rockchip 等平台。
- `luci-app-openclash`（含 Meta 内核）只在 **RE-CS-07** 上启用，写在该设备的 `Config/JDCloud-RE-CS-07.txt` 里，RE-SS-01 的固件不含此插件；这样两款设备的镜像差异是显式、可追溯的。
- 去掉了 `luci-app-homeproxy`，以及只服务它的 `sing-box` 和 `kmod-nft-queue`；`curl`、`kmod-tun` 这类通用组件仍被其它功能使用，予以保留。
- 去掉了 `luci-app-gecoosac`、`luci-app-natmapt`、`luci-app-samba4` 三个插件，连同只属于它们的依赖（`gecoosac`、`natmapt`、`samba4-server`）一起关闭，同时不再拉取 `muink/openwrt-natmapt`、`muink/luci-app-natmapt` 两个源。
- 额外集成了 [adminchenyu/eMMC-Health](https://github.com/adminchenyu/eMMC-Health)（包名 `luci-app-emmc-health`）。上游 `DEPENDS` 里写着 `+luci-js-deps`，但 immortalwrt 的 luci feed 没有这个包，留着会让整个插件被 defconfig 静默丢弃，因此 `Handles.sh` 里会把它从依赖中移除（该视图只用到 `view` / `fs` 两个核心模块）。
- 用单个 `Build.yml`（`prepare` → 矩阵 `build` → `release`）替代上游的 `WRT-CORE.yml` + `QCA-ALL.yml` 两层调用，逻辑更直白，手动运行可挑设备。
- 修掉 Vantage 仪表盘（`admin/dashboard`）「下行/下载」恒为 0 B/s 的问题，RE-CS-07（ipq60xx）上必现：`luci-app-vantage` 的 `model.js` 在 DSA 端口带 `hw-tc-offload` 时会把上行链路的计数器换成 conduit（CPU 口 `eth0`），而 PPE/NSS 硬件转发让 `eth0` 的 rx 只统计慢速路径（本机实测 3 小时只有 4 KB），端口自己的 `wan` 计数却正常。`Handles.sh` 编译前会调用 `Scripts/PatchVantageDsaConduit.py`，改为优先读 WAN 端口自身的计数器，只有端口计数器为 0 时才回退到 conduit；已装机的设备改 `/www/luci-static/resources/vantage/model.js` 后 Ctrl+F5 即可。
- 去掉了编译耗时报告（`build-reports`）相关脚本与产物。
- `Clean.yml` 保留最近 2 个 Release 和最近 3 天运行记录，避免仓库被历史固件占满。
- 构建、缓存、发布的核心步骤与脚本沿用上游，便于对照排查。

## 致谢与许可

- 工程结构与编译脚本来源于 [VIKINGYFY/OpenWRT-CI](https://github.com/VIKINGYFY/OpenWRT-CI)（作者 VIKINGYFY），MIT 许可。
- 固件源码：[VIKINGYFY/immortalwrt](https://github.com/VIKINGYFY/immortalwrt)、[immortalwrt](https://github.com/immortalwrt/immortalwrt)。

本项目同样以 MIT 许可发布，详见 [LICENSE](LICENSE)。
