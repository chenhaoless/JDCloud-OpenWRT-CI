#!/bin/bash
# SPDX-License-Identifier: MIT
# Copyright (C) 2026 VIKINGYFY

FEEDS_PATH="./feeds"
PACKAGE_PATH="./package"

#修补命令统一入口：FIX <名称> <守卫目录> <命令...>
#守卫目录不存在时直接跳过，保证在 bash -e 下不中断
FIX() {
	local NAME=$1
	local GUARD=$2
	shift 2

	[ -d "$GUARD" ] || [ -f "$GUARD" ] || return 0

	echo " "
	if "$@"; then
		echo "$NAME has been fixed!"
	else
		echo "$NAME fix failed; continuing!"
	fi
}

#关闭GnuTLS的TPM2自动探测，避免引入未声明的TSS2依赖
GNUTLS_FILE="$FEEDS_PATH/packages/libs/gnutls/Makefile"
FIX "gnutls" "$GNUTLS_FILE" sed -i '/package.mk/a CONFIGURE_ARGS += --without-tpm2' "$GNUTLS_FILE"

#修改argon主题字体和颜色
ARGON_FILE="$PACKAGE_PATH/luci-theme-argon/luci-app-argon-config/root/etc/config/argon"
FIX "theme-argon" "$ARGON_FILE" sed -i "s/primary '.*'/primary '#31a1a1'/g; s/'0.2'/'0.5'/g; s/'none'/'bing'/g; s/'600'/'normal'/g" "$ARGON_FILE"

#修改aurora菜单式样
AURORA_PATH="$PACKAGE_PATH/luci-app-aurora-config/root/usr/share/aurora"
FIX "theme-aurora" "$AURORA_PATH" find "$AURORA_PATH" -type f -name '*.template' -exec sed -i \
	"s/nav_type '.*'/nav_type 'dropdown'/g; s/struct_radius_base '.*'/struct_radius_base '0.125rem'/g" {} +

#eMMC-Health：上游 DEPENDS 写了 +luci-js-deps，但 immortalwrt 的 luci feed 里没有这个包，
#留着会让 defconfig 静默丢弃整个插件；该视图只 require view / fs 两个核心模块，不需要它
EMMC_MAKEFILE="$PACKAGE_PATH/eMMC-Health/Makefile"
if [ ! -f "$EMMC_MAKEFILE" ]; then
	echo "emmc-health: 未找到 $EMMC_MAKEFILE，克隆可能失败" >&2
	exit 1
fi
sed -i '/^[[:space:]]*DEPENDS:/s/ +luci-js-deps//' "$EMMC_MAKEFILE"
if grep -q 'luci-js-deps' "$EMMC_MAKEFILE"; then
	echo "emmc-health: luci-js-deps 依赖未被移除" >&2
	exit 1
fi
echo "emmc-health: 已移除本 feed 不存在的 luci-js-deps 依赖"

#OpenClash：内置 Meta 内核的构建规则用 shell 变量拼架构名，在这棵 immortalwrt 树上
#$$ 被多展开了一层，$C 被吃掉，URL 变成 clash-ORE_ARCH.tar.gz → 404 导致编译失败。
#本工程只有 aarch64 设备，直接把架构写死成 linux-arm64，彻底绕开变量展开问题。
OPENCLASH_MAKEFILE="$PACKAGE_PATH/luci-app-openclash/Makefile"
if [ -f "$OPENCLASH_MAKEFILE" ]; then
	sed -i 's|clash-\$\$CORE_ARCH\.tar\.gz|clash-linux-arm64.tar.gz|; s|-z "\$\$CORE_ARCH"|-z "linux-arm64"|' "$OPENCLASH_MAKEFILE"
	sed -i 's|-z "\$CORE_ARCH"|-z "linux-arm64"|; s|clash-\$CORE_ARCH\.tar\.gz|clash-linux-arm64.tar.gz|' "$OPENCLASH_MAKEFILE"
	if grep -q '^CONFIG_LUCI_APP_OPENCLASH_INCLUDE_CORE=y' "$GITHUB_WORKSPACE/Config/JDCloud-RE-CS-07.txt"; then
		if ! grep -q 'clash-linux-arm64\.tar\.gz' "$OPENCLASH_MAKEFILE"; then
			echo "openclash: 内核下载地址替换失败，上游 Makefile 可能已改写法" >&2
			grep -n 'CORE_ARCH' "$OPENCLASH_MAKEFILE" >&2 || true
			exit 1
		fi
		echo "openclash: 内核下载地址已固定为 linux-arm64"
	fi
fi

#Vantage 仪表盘“下行/下载”恒为 0（ipq60xx DSA + PPE 硬件转发）：
#model.js 在 DSA 端口带 hw-tc-offload 时改用 conduit（CPU 口 eth0）的计数器，
#但 PPE 把转发全放在硬件里，eth0 的 rx 只统计慢速路径（实测 3 小时仅 4 KB），
#于是上行链路的下行速率永远是 0 B/s。改为优先用 WAN 端口自身的计数器，
#只有端口计数器确实为 0 时才回退到 conduit。
VANTAGE_MODEL="$PACKAGE_PATH/luci-theme-vantage/luci-app-vantage/htdocs/luci-static/resources/vantage/model.js"
VANTAGE_ROOT="${GITHUB_WORKSPACE:-$(cd "$(dirname "$0")/.." && pwd)}"
VANTAGE_PY=$(command -v python3 || command -v python)
FIX "vantage-dsa-conduit" "$VANTAGE_MODEL" "$VANTAGE_PY" "$VANTAGE_ROOT/Scripts/PatchVantageDsaConduit.py" "$VANTAGE_MODEL"
