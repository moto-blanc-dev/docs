# Motorola Razr Fold (`blanc`) 文档与刷入指南

本仓库是 **Motorola Razr Fold** (`blanc` / `blanc_cn` / `XT2651-4`) 第三方系统的文档中心，维护 **PixelOS 17.2 (Android 17 QPR2)** 的硬件支持状态、刷入指南（含完整 AVB / `avb_custom_key` 说明）、双 Manifest 从零编译指南与辅助脚本。

## 设备硬件规格

| 项目 | 规格 |
| --- | --- |
| **机型 / 代号** | Motorola Razr Fold (`blanc` / `blanc_cn` / `XT2651-4`) |
| **SoC / 平台** | Qualcomm Snapdragon 8 Gen 5 (`SM8845` / `canoe`, Oryon 64-bit only) |
| **屏幕** | 外屏 `1080 × 2520` + 内折叠屏 `2232 × 2484` @ 420 dpi (HDR / WCG) |
| **分区架构** | Virtual A/B (`super` 分区 `40,466,644,992` 字节，`mot_dp_group` `40,462,450,688` 字节，独立 `recovery_a/b`) |
| **原厂底包基线** | 原厂 Android 16 (`W3WBC36V.36-61-ST4.8`, VSR `202504`)，保留原厂 `vendor`/`odm`/`vendor_dlkm`/`init_boot`/`vendor_boot` |

## 实机功能验证状态 (PixelOS 17.2)

| 功能模块 | 状态 | 备注 |
| --- | --- | --- |
| **内外折叠双屏 / 颜色管理** | ✅ 正常 | 外屏 + 内屏自动切换、HDR/WCG 色调校准、双屏开机动画、OOBE 手势正常 |
| **自编 GKI 6.12 内核** | ✅ 正常 | `6.12.38-android16-5-gb059e02d4f1b-4k` (`KMI_GENERATION=5`)，660/660 原厂模块 0 失配 |
| **PixelOS Recovery 触控** | ✅ 正常 | Goodix THP (`odm_tsc` + 6 个触控 `.ko`) 冷启动自动生效，内/外屏可用 |
| **完整 AVB + 自定义密钥回锁 (`YELLOW`)** | ✅ 实机通过 | 支持 `avb_custom_key` + `flags=0` 全分区 `dm-verity` Enforcing + `fastboot oem lock` 零售机重锁 (`flashing_locked:SDP`) |
| **后置多摄 / 前置相机** | ✅ 正常 | 7 颗相机（含 0.5x/1x/2x/3x 逻辑多摄）切换正常 |
| **指纹 / 音频 / 震动** | ✅ 正常 | 实机验证工作正常 |
| **Wi-Fi / 蓝牙 / NFC / UWB** | ✅ 正常 | Wi-Fi、BT LE Audio、ST NFC、UWB 配置就绪 |
| **蜂窝 / IMS (VoLTE/VoWiFi)** | ✅ 正常 | QTI IMS 服务正常绑定 (`isBound=true`) |
| **eSIM (`OpenEUICC`)** | ✅ 正常 | 无桌面图标，通过 **设置 → 网络和互联网 → SIM 卡** 进入 |
| **在线 OTA 更新 (`Updater`)** | ✅ 正常 | Virtual A/B Partial OTA，Cloudflare R2 (`blanc-ota.hcgstudio.com`) 直链流式下载 |
| **SELinux** | ✅ Enforcing | 系统与 Recovery 双 `secilc` 门禁通过，`ro.adb.secure=1`、`ro.debuggable=0` |

## 指南与下载

- **刷入指南（首刷 / 完整 AVB / OTA 更新）**：[pixelos/install.md](pixelos/install.md)
- **从零编译指南（内核 + ROM）**：[build.md](build.md)
- **GitHub Release（首刷镜像与工具）**：[pixelos-17.2-20261228](https://github.com/moto-blanc-dev/ota/releases/tag/pixelos-17.2-20261228)
- **OTA 单文件直链（Cloudflare R2）**：[PixelOS_blanc-17.2-20261228-1013.zip](https://blanc-ota.hcgstudio.com/pixelos/seventeen/PixelOS_blanc-17.2-20261228-1013.zip)

## 组织全部仓库一览 (`moto-blanc-dev`)

| 仓库 | 默认分支 | 用途 |
| --- | --- | --- |
| [moto-blanc-dev/android_device_motorola_blanc](https://github.com/moto-blanc-dev/android_device_motorola_blanc) | `pixelos-17-qpr2` | 纯源码设备树（无二进制 Blob）+ `patches/` + `scripts/` |
| [moto-blanc-dev/proprietary_vendor_motorola_blanc](https://github.com/moto-blanc-dev/proprietary_vendor_motorola_blanc) | `android-17` | ROM 无关通用 Vendor 仓（QTI IMS/Telephony/Location、`202504` SELinux CIL、Recovery Goodix THP 触控模块） |
| [moto-blanc-dev/android_device_motorola_blanc-kernel](https://github.com/moto-blanc-dev/android_device_motorola_blanc-kernel) | `android16-6.12-kmi5` | 自编 GKI `6.12.38-android16-5` `Image` + 103 个 `system_dlkm/*.ko` + `check_kmi.py` |
| [moto-blanc-dev/kernel_manifest](https://github.com/moto-blanc-dev/kernel_manifest) | `android16-6.12-kmi5` | 锁定 `KMI_GENERATION=5` 的 AOSP Kleaf 内核源码 Manifest + 一键编译与 ABI 门禁脚本 |
| [moto-blanc-dev/local_manifests](https://github.com/moto-blanc-dev/local_manifests) | `main` | Per-ROM `repo` local manifests (`pixelos-17-qpr2.xml`) |
| [moto-blanc-dev/ota](https://github.com/moto-blanc-dev/ota) | `main` | PixelOS OTA 元数据 (`blanc.json`)、更新日志、AVB 公钥 (`avb_pkmd.bin`) 与 Release 发布索引 |
| [moto-blanc-dev/docs](https://github.com/moto-blanc-dev/docs) | `main` | 刷入指南、从零编译指南与辅助脚本（本仓库） |

## 免责声明

刷机存在风险，操作前请务必备份个人重要数据。如需启用 `avb_custom_key` 重锁 Bootloader，务必在锁机前确认 **OEM 解锁（`frp` 末字节 `0x01`）已开启** 且当前活跃槽位 `vbmeta` 已在解锁态实机验证可正常开机。使用本组织发布的镜像、源码与脚本即表示您自行承担相关风险。
