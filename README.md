# ZTE 7552N · P720S20

[![Kernel and GPU](https://github.com/byf3332/zte-7552n-p720s20-kernel/actions/workflows/kernel.yml/badge.svg)](https://github.com/byf3332/zte-7552n-p720s20-kernel/actions/workflows/kernel.yml)

Android 13 原厂源码对应 ARM64 Linux 5.4.254，编译基线取自 `5.4.254-android12-9-gd5a8ab235157`。源码入口为 [bsp/kernel5.4/kernel5.4](bsp/kernel5.4/kernel5.4/)，[原始内核许可证](bsp/kernel5.4/kernel5.4/COPYING)及各目录的许可声明随源码保留。

## 在 GitHub Actions 上编译

打开 [Kernel and Mali](https://github.com/byf3332/zte-7552n-p720s20-kernel/actions/workflows/kernel.yml)，选择 **Run workflow**。推送到 `main` 也会触发构建。请使用 Linux 检出源码，以保留大小写不同的路径和符号链接。

构建使用 AOSP Clang 12.0.5（r416183b）和 [P720S20-nosig.config](ci/P720S20-nosig.config)。该配置从实机 `/proc/config.gz` 导出，关闭模块签名验证，保留 `CONFIG_MODVERSIONS`、Clang LTO 与 CFI。版本后缀由 [stock-release](ci/stock-release) 提供。原包缺少顶层 Kconfig 引用的相机配置，仓库在 [对应路径](bsp/modules/common/camera/Kconfig) 提供了空配置入口。

构建成功后，在运行页面的 **Artifacts** 下载产物。

| 文件 | 用途 |
| --- | --- |
| `Image`、`Image.gz` | ARM64 内核映像，另需结合设备引导镜像使用 |
| `ums9620.dtb`、`ums9620-2h10-overlay.dtbo` | camelia 板型的基础设备树和覆盖层 |
| `modules/` | 内核树内模块和单独编译的 `mali_kbase.ko` |
| `kernel.config`、`Module.symvers`、`System.map` | 最终配置、导出符号版本和内核符号表 |
| `mali-info.txt`、`mali-crc-diff.txt` | 新驱动信息与原厂 GPU 模块引用的 333 个符号校验差异。差异表的三列依次是符号名、原厂 CRC、新内核 CRC，空表表示全部匹配 |
| `SHA256SUMS` | 构建产物校验清单 |

## 源码来源

- ZTE Open Source 发布的 `ZTE 7552N_Android(13)_kernel(5.4.254).tar.gz`，SHA-256 为 `5eca3e16fda9f165142d17c45ef277e0b0b5df50d4c5670c091cf58fd610b660`。按原始路径保留 71,810 个普通文件和 37 个符号链接，三个空目录以 `.gitkeep` 占位。原包位于 `certs/` 的签名材料已公开，工作流使用关闭签名的配置。
- [Mali-G57 驱动](bsp/modules/gpu/natt/mali)取自 [realme 的 Android T 内核模块](https://github.com/realme-kernel-opensource/realme_C51_C53_Narzo-N53-AndroidT-kernel-source/tree/4381465ccaf87fcf3215b9cd42f4a685df40e5e0/kernel_modules/kernel5.4/gpu/natt/mali)，提交 `4381465ccaf87fcf3215b9cd42f4a685df40e5e0`，DDK `r40p0-01eac0`，UK 接口 `11.36`。编译时选择 `qogirn6pro` 平台并使用本次内核产生的符号表。参考 [changxing60-linux 的 5.4 构建方式](https://github.com/6Leokk/changxing60-linux/blob/mainline-5.4/tools/build-mali-54.sh)。
