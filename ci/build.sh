#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0-only
set -euo pipefail

root=$(cd "$(dirname "$0")/.." && pwd)
kernel="$root/bsp/kernel5.4/kernel5.4"
gpu="$root/bsp/modules/gpu/natt/mali"
out="$root/out"
dist="$root/dist"
release=$(<"$root/ci/stock-release")
jobs=$(nproc)
lto_jobs=$(nproc)

export ARCH=arm64 LLVM=1 LLVM_IAS=1
export CROSS_COMPILE=aarch64-linux-gnu- CROSS_COMPILE_COMPAT=arm-linux-gnueabi-
export CLANG_TRIPLE=aarch64-linux-gnu- ZTE_BOARD_NAME=camelia
export KBUILD_BUILD_USER=byf3332 KBUILD_BUILD_HOST=github-actions
export KBUILD_BUILD_VERSION=1
export KBUILD_BUILD_TIMESTAMP="$(git -C "$root" log -1 --format=%cD)"
clang --version
mkdir -p "$out" "$dist/modules"
cp "$root/ci/P720S20-nosig.config" "$out/.config"
# The vendor tarball was exported without .git. Supply the original release suffix.
printf '%s\n' "${release#5.4.254}" > "$kernel/.scmversion"

kmake() {
    make -C "$kernel" O="$out" -j"$jobs" HOSTCC=gcc HOSTCXX=g++ "$@"
}

kmake olddefconfig
for symbol in MODULES MODVERSIONS LTO_CLANG CFI_CLANG ARCH_SPRD; do
    grep -qx "CONFIG_$symbol=y" "$out/.config" || { echo "Missing CONFIG_$symbol"; exit 1; }
done
grep -Fxq '# CONFIG_MODULE_SIG is not set' "$out/.config"
kmake Image.gz modules
test "$(<"$out/include/config/kernel.release")" = "$release"
test -s "$out/Module.symvers"

# Use the same configuration and version table for the external Valhall driver.
kmake M="$gpu" src="$gpu" CONFIG_MALI_MIDGARD=m CONFIG_MALI_PLATFORM_NAME=qogirn6pro \
    CONFIG_MALI_DEBUG=n CONFIG_MALI_FENCE_DEBUG=n BUILD=no modules
module="$gpu/mali_kbase.ko"
test -s "$module"
modinfo "$module" > "$dist/mali-info.txt"
grep -F 'r40p0-01eac0' "$dist/mali-info.txt"
grep -F '11.36' "$dist/mali-info.txt"
test "$(modinfo -F vermagic "$module" | cut -d ' ' -f1)" = "$release"

# Select just the vendor board by its original subdirectory Makefile.
kmake dtbs
boot="$out/arch/arm64/boot"
board="$boot/dts/sprd/camelia"
for image in "$boot/Image" "$boot/Image.gz" "$board/ums9620.dtb" "$board/ums9620-2h10-overlay.dtbo"; do
    test -s "$image"
    cp "$image" "$dist/"
done
cp "$out/.config" "$dist/kernel.config"
cp "$out/Module.symvers" "$out/System.map" "$out/modules.order" "$out/modules.builtin" "$dist/"
while IFS= read -r ko; do
    test -s "$out/$ko"
    install -D -m 644 "$out/$ko" "$dist/modules/$ko"
done < "$out/modules.order"
cp "$module" "$dist/modules/mali_kbase.ko"
find "$dist/modules" -name '*.ko' -print0 | xargs -0 -r llvm-strip --strip-debug

# Old vendor binaries and the rebuilt driver have different compatibility tests.
awk 'NR==FNR { crc[$2]=tolower($1); next }
    { actual=($2 in crc ? crc[$2] : "missing")
      if (actual!=tolower($1)) print $2, $1, actual }' \
    "$out/Module.symvers" "$root/ci/mali-stock-crcs.tsv" > "$dist/mali-crc-diff.txt"
total=$(wc -l < "$root/ci/mali-stock-crcs.tsv")
bad=$(wc -l < "$dist/mali-crc-diff.txt")
{
    echo "### $release"
    echo "Built $(find "$dist/modules" -name '*.ko' | wc -l) modules including Mali-G57."
    echo "Stock mali_kbase.ko imports with different or missing CRCs: $bad / $total."
} | tee -a "${GITHUB_STEP_SUMMARY:-/dev/null}"
(
    cd "$dist"
    find . -type f ! -name SHA256SUMS -print0 | sort -z | xargs -0 sha256sum > SHA256SUMS
    sha256sum --check --quiet SHA256SUMS
)
