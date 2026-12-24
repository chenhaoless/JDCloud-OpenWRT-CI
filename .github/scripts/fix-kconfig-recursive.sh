#!/bin/bash
# SPDX-License-Identifier: MIT
# Copyright (C) 2026 VIKINGYFY
#
# 临时修复两处上游包引起的 Kconfig "recursive dependency detected" 报错。
# 上游修复后可删除本脚本及 Build.yml 中对应步骤。

set -euo pipefail

# 1) feeds/video: qt5base
#    Config.in 里 BUILD_qt5base-gui_DRM 和 OpenGL choice 都 depends on
#    PACKAGE_qt5base-gui，而 qt5base 各子包的 DEPENDS 又反过来引用这些 config
#    符号（如 +BUILD_qt5base-gui_OPENGL_OPENGLES2:libmesa、
#    +BUILD_qt5base-gui_DRM:libdrm），package-metadata.pl 会把被选包未加 '+'
#    的依赖带着该条件重发到本包 config 块中，形成闭环：
#      choice -> qt5base-gui -> BUILD_..._OPENGLES2 -> choice
#      linuxfb -> BUILD_qt5base-gui_DRM -> qt5base-gui -> linuxfb（+qt5base-gui）
#    去掉这两处对 PACKAGE_qt5base-gui 的 depends 即可断环；本构建通过
#    CONFIG_FEED_video=n 禁用了该 feed，不影响固件内容。
QT5BASE_CFG="feeds/video/frameworks/qt5/qt5base/Config.in"
if [ -f "$QT5BASE_CFG" ]; then
	if grep -q '^[[:space:]]*depends on PACKAGE_qt5base-gui[[:space:]]*$' "$QT5BASE_CFG"; then
		sed -i '/^[[:space:]]*depends on PACKAGE_qt5base-gui[[:space:]]*$/d' "$QT5BASE_CFG"
		echo "qt5base: removed dependencies on PACKAGE_qt5base-gui"
	else
		echo "qt5base: PACKAGE_qt5base-gui dependencies already absent, skip"
	fi
fi

# 2) OpenWrt-nikki: mihomo-alpha / mihomo-meta
#    两个变体包互相声明 CONFLICTS，生成的配置里互相 depends on
#    m || (PACKAGE_... != y)，Kconfig 判定为递归依赖。
#    只保留默认变体 mihomo-meta 一侧的 CONFLICTS 即可（单向互斥同样生效），
#    删除 mihomo-alpha 的 CONFLICTS:=mihomo-meta。
MIHOMO_ALPHA_MK="package/OpenWrt-nikki/mihomo-alpha/Makefile"
if [ -f "$MIHOMO_ALPHA_MK" ]; then
	if grep -q '^[[:space:]]*CONFLICTS:=mihomo-meta[[:space:]]*$' "$MIHOMO_ALPHA_MK"; then
		sed -i '/^[[:space:]]*CONFLICTS:=mihomo-meta[[:space:]]*$/d' "$MIHOMO_ALPHA_MK"
		echo "mihomo-alpha: removed mutual CONFLICTS:=mihomo-meta"
	else
		echo "mihomo-alpha: CONFLICTS already absent, skip"
	fi
fi
