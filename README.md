# Motorola Razr Fold (`blanc`) — Documentation & Guides

[English](#english) | [中文](#中文)

---

<a id="english"></a>

## English

Documentation hub for **Motorola Razr Fold** (`blanc` / `blanc_cn` / `XT2651-4`), maintaining hardware status, flashing guides, reproducible dual-manifest build guides, and helper scripts for **PixelOS 17.2 (Android 17 QPR2)**.

### Device Specifications

| Item | Specification |
| --- | --- |
| **Device / Codename** | Motorola Razr Fold (`blanc` / `blanc_cn` / `XT2651-4`) |
| **SoC / Platform** | Qualcomm Snapdragon 8 Gen 5 (`SM8845` / `canoe`, Oryon, 64-bit only) |
| **Displays** | Cover `1080 × 2520` + Inner Foldable `2232 × 2484` @ 420 dpi (HDR / WCG) |
| **Partition Layout** | Virtual A/B (`super` `40,466,644,992` bytes, `mot_dp_group` `40,462,450,688` bytes, dedicated `recovery_a/b`) |
| **Stock Firmware Baseline** | Stock Android 16 (`W3WBC36V.36-61-ST4.8`, VSR `202504`); stock `vendor` / `odm` / `vendor_dlkm` / `init_boot` / `vendor_boot` remain untouched |

### Hardware Status (PixelOS 17.2 — Verified on Device)

| Component | Status | Notes |
| --- | --- | --- |
| **Dual Foldable Displays & Color** | ✅ Working | Cover + inner switching, calibrated WCG/HDR color management, dual-display bootanimation, OOBE gestures |
| **Self-Compiled GKI 6.12 Kernel** | ✅ Working | `6.12.38-android16-5-gb059e02d4f1b-4k` (`KMI_GENERATION=5`), 660/660 stock vendor modules matched (0 missing, 0 CRC mismatches) |
| **PixelOS Recovery Touch** | ✅ Working | Goodix THP (`odm_tsc` + 6 stock touch `.ko` modules) auto-loaded on cold boot for both screens |
| **Multi-Camera (Rear & Front)** | ✅ Working | All 7 cameras detected, 0.5x / 1x / 2x / 3x rear lens switching |
| **Fingerprint / Audio / Haptics** | ✅ Working | Verified on hardware |
| **Wi-Fi / Bluetooth / NFC / UWB** | ✅ Working | Wi-Fi, BT LE Audio, ST NFC, UWB configured |
| **Cellular / IMS (VoLTE & VoWiFi)** | ✅ Working | QTI IMS service bound (`isBound=true`) |
| **eSIM (`EuiccGoogle`)** | ✅ Working | Official Google SIM Manager (`com.google.android.euicc`) + `EuiccPolicy` |
| **In-App OTA (`Updater`)** | ✅ Working | Virtual A/B Partial OTA streamed from Cloudflare R2 (`blanc-ota.hcgstudio.com`) |
| **SELinux** | ✅ Enforcing | System + Recovery host `secilc` gates passed; `ro.adb.secure=1`, `ro.debuggable=0` |

### Guides & Downloads

- **Installation Guide (First Flash & OTA)**: [pixelos/install.md](pixelos/install.md)
- **Build from Source (Kernel + ROM)**: [build.md](build.md)
- **GitHub Release (First-Flash Images & Scripts)**: [pixelos-17.2-20261228](https://github.com/moto-blanc-dev/ota/releases/tag/pixelos-17.2-20261228)
- **Direct Single-File OTA ZIP (Cloudflare R2)**: [PixelOS_blanc-17.2-20261228-1122.zip](https://blanc-ota.hcgstudio.com/pixelos/seventeen/PixelOS_blanc-17.2-20261228-1122.zip)

### Organization Repositories (`moto-blanc-dev`)

| Repository | Default Branch | Purpose |
| --- | --- | --- |
| [moto-blanc-dev/android_device_motorola_blanc](https://github.com/moto-blanc-dev/android_device_motorola_blanc) | `pixelos-17-qpr2` | Pure-source device tree (no binary blobs) + `patches/` + `scripts/` |
| [moto-blanc-dev/proprietary_vendor_motorola_blanc](https://github.com/moto-blanc-dev/proprietary_vendor_motorola_blanc) | `android-17` | ROM-agnostic vendor blobs (QTI IMS/Telephony/Location, `202504` SELinux CILs, Recovery Goodix THP touch) |
| [moto-blanc-dev/android_device_motorola_blanc-kernel](https://github.com/moto-blanc-dev/android_device_motorola_blanc-kernel) | `android16-6.12-kmi5` | Self-compiled GKI `6.12.38-android16-5` `Image` + 103 `system_dlkm/*.ko` + `check_kmi.py` |
| [moto-blanc-dev/kernel_manifest](https://github.com/moto-blanc-dev/kernel_manifest) | `android16-6.12-kmi5` | Pinned AOSP Kleaf kernel source manifest (`KMI_GENERATION=5`) + build & KMI gate scripts |
| [moto-blanc-dev/local_manifests](https://github.com/moto-blanc-dev/local_manifests) | `main` | Per-ROM `repo` local manifests (`pixelos-17-qpr2.xml`) |
| [moto-blanc-dev/ota](https://github.com/moto-blanc-dev/ota) | `main` | PixelOS OTA metadata (`blanc.json`), changelogs, and first-flash GitHub Releases |
| [moto-blanc-dev/docs](https://github.com/moto-blanc-dev/docs) | `main` | Installation guides, build guides, and helper scripts (this repo) |

### Disclaimer

Flashing custom software carries inherent risks. Always back up your personal data before proceeding. You assume full responsibility for using the images, source code, and scripts published by this organization.

---

<a id="中文"></a>

## 中文

本仓库是 **Motorola Razr Fold** (`blanc` / `blanc_cn` / `XT2651-4`) 第三方系统的文档中心，维护 **PixelOS 17.2 (Android 17 QPR2)** 的硬件支持状态、刷入指南、双 Manifest 从零编译指南与辅助脚本。

### 设备硬件规格

| 项目 | 规格 |
| --- | --- |
| **机型 / 代号** | Motorola Razr Fold (`blanc` / `blanc_cn` / `XT2651-4`) |
| **SoC / 平台** | Qualcomm Snapdragon 8 Gen 5 (`SM8845` / `canoe`, Oryon 64-bit only) |
| **屏幕** | 外屏 `1080 × 2520` + 内折叠屏 `2232 × 2484` @ 420 dpi (HDR / WCG) |
| **分区架构** | Virtual A/B (`super` 分区 `40,466,644,992` 字节，`mot_dp_group` `40,462,450,688` 字节，独立 `recovery_a/b`) |
| **原厂底包基线** | 原厂 Android 16 (`W3WBC36V.36-61-ST4.8`, VSR `202504`)，保留原厂 `vendor`/`odm`/`vendor_dlkm`/`init_boot`/`vendor_boot` |

### 实机功能验证状态 (PixelOS 17.2)

| 功能模块 | 状态 | 备注 |
| --- | --- | --- |
| **内外折叠双屏 / 颜色管理** | ✅ 正常 | 外屏 + 内屏自动切换、HDR/WCG 色调校准、双屏开机动画、OOBE 手势正常 |
| **自编 GKI 6.12 内核** | ✅ 正常 | `6.12.38-android16-5-gb059e02d4f1b-4k` (`KMI_GENERATION=5`)，660/660 原厂模块 0 失配 |
| **PixelOS Recovery 触控** | ✅ 正常 | Goodix THP (`odm_tsc` + 6 个触控 `.ko`) 冷启动自动生效，内/外屏可用 |
| **后置多摄 / 前置相机** | ✅ 正常 | 7 颗相机（含 0.5x/1x/2x/3x 逻辑多摄）切换正常 |
| **指纹 / 音频 / 震动** | ✅ 正常 | 实机验证工作正常 |
| **Wi-Fi / 蓝牙 / NFC / UWB** | ✅ 正常 | Wi-Fi、BT LE Audio、ST NFC、UWB 配置就绪 |
| **蜂窝 / IMS (VoLTE/VoWiFi)** | ✅ 正常 | QTI IMS 服务正常绑定 (`isBound=true`) |
| **eSIM (`EuiccGoogle`)** | ✅ 正常 | 原版 Google 签名 SIM Manager (`com.google.android.euicc`) + `EuiccPolicy` |
| **在线 OTA 更新 (`Updater`)** | ✅ 正常 | Virtual A/B Partial OTA，Cloudflare R2 (`blanc-ota.hcgstudio.com`) 直链流式下载 |
| **SELinux** | ✅ Enforcing | 系统与 Recovery 双 `secilc` 门禁通过，`ro.adb.secure=1`、`ro.debuggable=0` |

### 指南与下载

- **刷入指南（首刷 / 在线 OTA）**：[pixelos/install.md](pixelos/install.md)
- **从零编译指南（内核 + ROM）**：[build.md](build.md)
- **GitHub Release（首刷镜像与工具）**：[pixelos-17.2-20261228](https://github.com/moto-blanc-dev/ota/releases/tag/pixelos-17.2-20261228)
- **OTA 单文件直链（Cloudflare R2）**：[PixelOS_blanc-17.2-20261228-1122.zip](https://blanc-ota.hcgstudio.com/pixelos/seventeen/PixelOS_blanc-17.2-20261228-1122.zip)

### 组织全部仓库一览 (`moto-blanc-dev`)

| 仓库 | 默认分支 | 用途 |
| --- | --- | --- |
| [moto-blanc-dev/android_device_motorola_blanc](https://github.com/moto-blanc-dev/android_device_motorola_blanc) | `pixelos-17-qpr2` | 纯源码设备树（无二进制 Blob）+ `patches/` + `scripts/` |
| [moto-blanc-dev/proprietary_vendor_motorola_blanc](https://github.com/moto-blanc-dev/proprietary_vendor_motorola_blanc) | `android-17` | ROM 无关通用 Vendor 仓（QTI IMS/Telephony/Location、`202504` SELinux CIL、Recovery Goodix THP 触控模块） |
| [moto-blanc-dev/android_device_motorola_blanc-kernel](https://github.com/moto-blanc-dev/android_device_motorola_blanc-kernel) | `android16-6.12-kmi5` | 自编 GKI `6.12.38-android16-5` `Image` + 103 个 `system_dlkm/*.ko` + `check_kmi.py` |
| [moto-blanc-dev/kernel_manifest](https://github.com/moto-blanc-dev/kernel_manifest) | `android16-6.12-kmi5` | 锁定 `KMI_GENERATION=5` 的 AOSP Kleaf 内核源码 Manifest + 一键编译与 ABI 门禁脚本 |
| [moto-blanc-dev/local_manifests](https://github.com/moto-blanc-dev/local_manifests) | `main` | Per-ROM `repo` local manifests (`pixelos-17-qpr2.xml`) |
| [moto-blanc-dev/ota](https://github.com/moto-blanc-dev/ota) | `main` | PixelOS OTA 元数据 (`blanc.json`)、更新日志与 Release 发布索引 |
| [moto-blanc-dev/docs](https://github.com/moto-blanc-dev/docs) | `main` | 刷入指南、从零编译指南与辅助脚本（本仓库） |

### 免责声明

刷机存在风险，操作前请务必备份个人重要数据。使用本组织发布的镜像、源码与脚本即表示您自行承担相关风险。
