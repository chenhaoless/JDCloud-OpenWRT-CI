#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
"""Vantage 仪表盘：上行链路改读 DSA 端口自身的计数器。

luci-app-vantage 的 model.js 在 DSA 端口带 hw-tc-offload 时，会把上行链路
的计数器换成 conduit（CPU 口，如 eth0）。ipq60xx 由 PPE/NSS 做硬件转发，
CPU 口的 rx 只统计慢速路径（本机实测 3 小时只有 4 KB），于是仪表盘
"上行链路"的下载（以及吞吐量图里的"下载"）恒为 0 B/s，而同一块端口在
"端口"卡片里计数正常。

改法：只有当端口自身的计数器为 0（确实不计数）时才回退到 conduit，
其余情况一律用 WAN 端口自己的统计。
"""
import sys

OLD = "if (!under && d && d.devtype === 'dsa' && d['hw-tc-offload'] && d.conduit && devs[d.conduit])"
NEW = ("if (!under && d && d.devtype === 'dsa' && d['hw-tc-offload'] && d.conduit && devs[d.conduit]"
       " && !num(obj(d.statistics).rx_bytes) && !num(obj(d.statistics).tx_bytes))")


def main(path):
    with open(path, encoding='utf-8') as f:
        src = f.read()

    if NEW in src:
        print('vantage: DSA conduit fix already applied')
        return 0
    if OLD not in src:
        print('vantage: model.js pattern not found; dashboard download may stay 0 on ipq60xx',
              file=sys.stderr)
        return 1

    with open(path, 'w', encoding='utf-8', newline='') as f:
        f.write(src.replace(OLD, NEW))
    print('vantage: DSA conduit fix applied')
    return 0


if __name__ == '__main__':
    if len(sys.argv) != 2:
        print('usage: PatchVantageDsaConduit.py <model.js>', file=sys.stderr)
        sys.exit(2)
    sys.exit(main(sys.argv[1]))
