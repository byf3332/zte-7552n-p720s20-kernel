#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0-only
set -euo pipefail

root=$(cd "$(dirname "$0")/.." && pwd)
kernel="$root/bsp/kernel5.4/kernel5.4"
fm="$root/bsp/modules/wcn/fm/driver"
out="$root/out"
release=$(<"$root/ci/stock-release")
jobs=$(nproc)

export ARCH=arm64 LLVM=1 LLVM_IAS=1
export CROSS_COMPILE=aarch64-linux-gnu- CROSS_COMPILE_COMPAT=arm-linux-gnueabi-
export CLANG_TRIPLE=aarch64-linux-gnu- ZTE_BOARD_NAME=camelia
export KBUILD_BUILD_USER=byf3332 KBUILD_BUILD_HOST=github-actions
export KBUILD_BUILD_VERSION=1
export KBUILD_BUILD_TIMESTAMP="$(git -C "$root" log -1 --format=%cD)"
clang --version
printf '%s\n' "${release#5.4.254}" > "$kernel/.scmversion"

kmake() {
    make -C "$kernel" O="$out" -j"$jobs" HOSTCC=gcc HOSTCXX=g++ "$@"
}

test -s "$out/.config"
test -s "$out/Module.symvers"
kmake olddefconfig
grep -Fxq 'CONFIG_MODVERSIONS=y' "$out/.config"
grep -Fxq 'CONFIG_UNISOC_WCN_BSP=m' "$out/.config"
kmake modules_prepare
test "$(<"$out/include/config/kernel.release")" = "$release"

kmake M="$fm" src="$fm" BSP_BOARD_UNISOC_WCN_SOCKET=sdio modules
ko="$fm/sprd_fm.ko"
test -s "$ko"
llvm-strip --strip-debug "$ko"
modinfo "$ko"
test "$(modinfo -F name "$ko")" = sprd_fm
test "$(modinfo -F vermagic "$ko" | cut -d ' ' -f1)" = "$release"
modinfo -F depends "$ko" | tr ',' '\n' | grep -Fxq wcn_bsp
modprobe --show-modversions "$ko" > "$out/fm.versions"
awk 'NR==FNR { crc[$2]=tolower($1); next }
     { if (tolower($1)!=crc[$2]) { print "CRC mismatch:", $2; bad=1 }
       if ($2=="module_layout") layout=1 }
     END { exit (bad || !layout) }' "$out/Module.symvers" "$out/fm.versions"
sha256sum "$ko" | tee -a "$GITHUB_STEP_SUMMARY"
