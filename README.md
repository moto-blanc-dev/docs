# Motorola Razr Fold (`blanc`) — Documentation & Guides

[English](#english) | [中文](#中文)

---

<a id="english"></a>

## English

Documentation hub for **Motorola Razr Fold** (`blanc` / `XT2651-1` / `XT2651-4` / `XT2651-5`), maintaining installation guides, reproducible build instructions, hardware status, and helper scripts for:

1. **Mainline Arch Linux (`aarch64`, Linux `7.4.0-moto-blanc`)** — EDK2 UEFI + Touch QML Installer supporting **Robot Shell (Android + Linux)**, **KDE Plasma**, and **GNOME**
2. **PixelOS 17.2 (Android 17 QPR2)** — Virtual A/B Partial OTA with self-compiled GKI `6.12` (`KMI_GENERATION=5`)

### Device Specifications

| Item | Specification |
| --- | --- |
| **Device / Codename** | Motorola Razr Fold (`blanc` / `XT2651-1` / `XT2651-4` / `XT2651-5`) |
| **SoC / Platform** | Qualcomm Snapdragon 8 Gen 5 (`SM8845` / `alor` / `canoe`, Oryon, 64-bit only) |
| **Displays** | Cover `1080 × 2520` @ 120 Hz + Inner Foldable `2232 × 2484` @ 120 Hz (HDR / WCG) |
| **Partition Layout** | Virtual A/B (`super` `40,466,644,992` bytes, dedicated `recovery_a/b`) |

---

### Mainline Arch Linux (`7.4.0-moto-blanc`)

- **Installation Guide (Fastboot Flasher, Anti-Rollback Matrix & Touch Installer)**: [linux/install.md](linux/install.md)
- **Build from Source (Kernel, EDK2, Cross-Compiled PKGBUILDs, LineageOS & EROFS Installer)**: [linux/build.md](linux/build.md)
- **Porting Robot Shell to a New Device (EDK2, Mainline Linux, Host Bridge & Android Build)**: [linux/porting.md](linux/porting.md)
- **Package Mirror**: [`https://mirror.renegade-project.tech/arch/aarch64`](https://mirror.renegade-project.tech/arch/aarch64)

| Component | Status | Notes |
| --- | --- | --- |
| **EDK2 UEFI & `systemd-boot`** | ✅ Working | `SuperLpDiskDxe` reads `esp` + read-only EROFS `installer` directly from `super` |
| **Dual 120 Hz Foldable Displays & Touch** | ✅ Working | Inner + outer DSI panels, Goodix touch, automatic Hall-sensor display switching |
| **Adreno 829 GPU (OpenGL & Vulkan)** | ✅ Working | `mesa-adreno8` + `vulkan-freedreno-adreno8` (Mesa 27.0 preview) |
| **Wi-Fi / Bluetooth / USB-C DRD** | ✅ Working | WCN7851 (`ath12k` + QCA BT), external USB-C Ethernet & USB gadget support |
| **Audio / Sensors / Cameras / VPU40** | ✅ Working | AudioReach ALSA UCM2 + PipeWire, Hexagon FastRPC sensors, CAMSS/libcamera, Iris VPU40 |
| **5G Cellular / VoLTE / VoNR** | ✅ Working | `modemmanager-qmap` + `81voltd` + `android-apns-conf` |
| **Fingerprint Sensor** | ✅ Working | Goodix Milan-F QTEE via `libfprint-moto-blanc` + `libgoodix-qtee` |
| **Desktops & Robot Shell** | ✅ Working | Robot Shell (LineageOS 23.2 `user` Vanilla/GApps + Linux desktop), KDE Plasma + Plasma DM, GNOME + GDM |

---

### PixelOS 17.2 (Android 17 QPR2)

- **Installation Guide (First Flash & OTA)**: [pixelos/install.md](pixelos/install.md)
- **Build from Source (GKI 6.12 Kernel + ROM)**: [build.md](build.md)
- **GitHub Release (First-Flash Images & Scripts)**: [pixelos-17.2-20261228](https://github.com/moto-blanc-dev/ota/releases/tag/pixelos-17.2-20261228)
- **Direct Single-File OTA ZIP (Cloudflare R2)**: [PixelOS_blanc-17.2-20261228-1122.zip](https://blanc-ota.hcgstudio.com/pixelos/seventeen/PixelOS_blanc-17.2-20261228-1122.zip)

---

### Organization Repositories (`moto-blanc-dev`)

#### Mainline Arch Linux & Robot Shell

| Repository | Default Branch | Purpose |
| --- | --- | --- |
| [moto-blanc-dev/linux-moto-blanc](https://github.com/moto-blanc-dev/linux-moto-blanc) | `blanc-7.4` | Mainline Linux `7.4.0-moto-blanc` kernel & `alor-motorola-blanc.dtb` |
| [moto-blanc-dev/Mu-Silicium](https://github.com/moto-blanc-dev/Mu-Silicium) | `blanc` | EDK2 UEFI bootloader (`SuperLpDiskDxe`, 270° rotated GOP/console) |
| [moto-blanc-dev/moto-blanc-installer](https://github.com/moto-blanc-dev/moto-blanc-installer) | `main` | Touch-first Qt6/QML Material 3 installer, `manifest.json`, static EROFS initramfs & `super` builder |
| [moto-blanc-dev/pkgbuilds](https://github.com/moto-blanc-dev/pkgbuilds) | `main` | Unified Arch Linux `aarch64` PKGBUILDs, upstream patches & `x86_64` cross-compile scripts |
| [moto-blanc-dev/moto-blanc-config](https://github.com/moto-blanc-dev/moto-blanc-config) | `main` | Non-conflicting hardware configs, firmware/modem/sensor/ESP scripts, ALSA UCM2 & KDE/GNOME fold switcher |
| [moto-blanc-dev/robot-shell](https://github.com/moto-blanc-dev/robot-shell) | `main` | Robot Shell Wayland compositor (`robot-wm`), Linux-Android bridge & greetd DM |
| [moto-blanc-dev/libgoodix-qtee](https://github.com/moto-blanc-dev/libgoodix-qtee) | `main` | Userspace Goodix Milan-F QTEE fingerprint library & `libfprint` driver |
| [moto-blanc-dev/lineage-23.2-moto-blanc-patches](https://github.com/moto-blanc-dev/lineage-23.2-moto-blanc-patches) | `main` | Exported LineageOS 23.2 AOSP patches, local manifests & Vanilla/GApps `user` build scripts |
| [moto-blanc-dev/android_packages_apps_LinuxHost](https://github.com/moto-blanc-dev/android_packages_apps_LinuxHost) | `main` | Robot Shell Android host app for native Linux GUI windows |
| [moto-blanc-dev/android_packages_apps_LinuxServices](https://github.com/moto-blanc-dev/android_packages_apps_LinuxServices) | `main` | Robot Shell Android system integration services |
| [moto-blanc-dev/android_packages_apps_ArchPackages](https://github.com/moto-blanc-dev/android_packages_apps_ArchPackages) | `main` | Android app manager for Arch Linux (`pacman`) packages |
| [moto-blanc-dev/android_packages_apps_LinuxPolkitAgent](https://github.com/moto-blanc-dev/android_packages_apps_LinuxPolkitAgent) | `main` | Android authentication dialog agent for Linux PolicyKit (`polkit`) |

#### PixelOS 17.2 (Android 17) & Documentation

| Repository | Default Branch | Purpose |
| --- | --- | --- |
| [moto-blanc-dev/android_device_motorola_blanc](https://github.com/moto-blanc-dev/android_device_motorola_blanc) | `pixelos-17-qpr2` | Pure-source device tree + `patches/` + `scripts/` |
| [moto-blanc-dev/proprietary_vendor_motorola_blanc](https://github.com/moto-blanc-dev/proprietary_vendor_motorola_blanc) | `android-17` | ROM-agnostic vendor blobs |
| [moto-blanc-dev/android_device_motorola_blanc-kernel](https://github.com/moto-blanc-dev/android_device_motorola_blanc-kernel) | `android16-6.12-kmi5` | Self-compiled GKI `6.12.38-android16-5` `Image` + `system_dlkm/*.ko` |
| [moto-blanc-dev/kernel_manifest](https://github.com/moto-blanc-dev/kernel_manifest) | `android16-6.12-kmi5` | Pinned AOSP Kleaf kernel source manifest (`KMI_GENERATION=5`) |
| [moto-blanc-dev/local_manifests](https://github.com/moto-blanc-dev/local_manifests) | `main` | Per-ROM `repo` local manifests |
| [moto-blanc-dev/ota](https://github.com/moto-blanc-dev/ota) | `main` | PixelOS OTA metadata (`blanc.json`) & releases |
| [moto-blanc-dev/docs](https://github.com/moto-blanc-dev/docs) | `main` | Installation guides, build guides & helper scripts (this repo) |

### Disclaimer

Flashing custom software carries inherent risks. Always back up your personal data before proceeding. You assume full responsibility for using the images, source code, and scripts published by this organization.

---

<a id="中文"></a>

## 中文

本仓库是 **Motorola Razr Fold**（`blanc` / `XT2651-1` / `XT2651-4` / `XT2651-5`）第三方系统的文档中心，维护以下两套完整系统的刷入指南、从零复现编译指南与辅助脚本：

1. **主线 Arch Linux（`aarch64`，内核 `7.4.0-moto-blanc`）**：EDK2 UEFI + 只读 EROFS 触屏 QML 安装器，支持 **Robot Shell（Android + Linux 融合体验）**、**KDE Plasma** 与 **GNOME**
2. **PixelOS 17.2（Android 17 QPR2）**：自编 GKI `6.12`（`KMI_GENERATION=5`）内核与 Virtual A/B Partial OTA

### 设备硬件规格

| 项目 | 规格 |
| --- | --- |
| **机型 / 代号** | Motorola Razr Fold（`blanc` / `XT2651-1` / `XT2651-4` / `XT2651-5`） |
| **SoC / 平台** | Qualcomm Snapdragon 8 Gen 5（`SM8845` / `alor` / `canoe`, Oryon 64-bit only） |
| **屏幕** | 外屏 `1080 × 2520` @ 120 Hz + 内折叠屏 `2232 × 2484` @ 120 Hz（HDR / WCG） |
| **分区架构** | Virtual A/B（`super` 分区 `40,466,644,992` 字节，独立 `recovery_a/b`） |

---

### 主线 Arch Linux（`7.4.0-moto-blanc`）

- **安装与线刷指南（含官方防回滚位矩阵与机内触屏安装流程）**：[linux/install.md](linux/install.md)
- **从零复现编译指南（内核、EDK2、PKGBUILDs 交叉编译、LineageOS 与 EROFS 安装器）**：[linux/build.md](linux/build.md)
- **将 Robot Shell 移植到新设备的完整指南（EDK2、主线内核、宿主桥接与安卓构建）**：[linux/porting.md](linux/porting.md)
- **软件源镜像**：[`https://mirror.renegade-project.tech/arch/aarch64`](https://mirror.renegade-project.tech/arch/aarch64)

| 功能模块 | 状态 | 备注 |
| --- | --- | --- |
| **EDK2 UEFI 与 `systemd-boot`** | ✅ 正常 | `SuperLpDiskDxe` 直接从 `super` 挂载 `esp` 与只读 EROFS `installer` |
| **内外 120 Hz 折叠双屏与触控** | ✅ 正常 | 内外 DSI 屏、Goodix 触控、霍尔传感器自动切屏 |
| **Adreno 829 GPU（OpenGL & Vulkan）** | ✅ 正常 | `mesa-adreno8` + `vulkan-freedreno-adreno8`（Mesa 27.0 预览版） |
| **Wi-Fi / 蓝牙 / USB-C 双角色** | ✅ 正常 | WCN7851（`ath12k` + QCA 蓝牙），支持外部 USB-C 网卡与 USB Gadget |
| **音频 / 传感器 / 多摄 / 硬解** | ✅ 正常 | AudioReach ALSA UCM2 + PipeWire、Hexagon 传感器、CAMSS/libcamera、Iris VPU40 |
| **5G 蜂窝 / VoLTE / VoNR** | ✅ 正常 | `modemmanager-qmap` + `81voltd` + `android-apns-conf` |
| **侧边指纹识别** | ✅ 正常 | Goodix Milan-F QTEE（`libfprint-moto-blanc` + `libgoodix-qtee`） |
| **桌面与 Robot Shell** | ✅ 正常 | Robot Shell（LineageOS 23.2 `user` 标准版/GApps 版 + Linux 桌面）、KDE Plasma + Plasma DM、GNOME + GDM |

---

### PixelOS 17.2（Android 17 QPR2）

- **刷入指南（首刷 / 在线 OTA）**：[pixelos/install.md](pixelos/install.md)
- **从零编译指南（GKI 6.12 内核 + ROM）**：[build.md](build.md)
- **GitHub Release（首刷镜像与工具）**：[pixelos-17.2-20261228](https://github.com/moto-blanc-dev/ota/releases/tag/pixelos-17.2-20261228)
- **OTA 单文件直链（Cloudflare R2）**：[PixelOS_blanc-17.2-20261228-1122.zip](https://blanc-ota.hcgstudio.com/pixelos/seventeen/PixelOS_blanc-17.2-20261228-1122.zip)

---

### 组织全部仓库一览（`moto-blanc-dev`）

#### 主线 Arch Linux 与 Robot Shell

| 仓库 | 默认分支 | 用途 |
| --- | --- | --- |
| [moto-blanc-dev/linux-moto-blanc](https://github.com/moto-blanc-dev/linux-moto-blanc) | `blanc-7.4` | 主线 Linux `7.4.0-moto-blanc` 内核与设备树 |
| [moto-blanc-dev/Mu-Silicium](https://github.com/moto-blanc-dev/Mu-Silicium) | `blanc` | EDK2 UEFI 引导器（`SuperLpDiskDxe`、270° 旋转显示） |
| [moto-blanc-dev/moto-blanc-installer](https://github.com/moto-blanc-dev/moto-blanc-installer) | `main` | 触屏 Qt6/QML Material 3 安装器、`manifest.json`、静态 EROFS initramfs 与 `super` 构建脚本 |
| [moto-blanc-dev/pkgbuilds](https://github.com/moto-blanc-dev/pkgbuilds) | `main` | 统一 Arch Linux `aarch64` PKGBUILDs、上游补丁与 `x86_64` 交叉编译脚本 |
| [moto-blanc-dev/moto-blanc-config](https://github.com/moto-blanc-dev/moto-blanc-config) | `main` | 无冲突设备硬件配置、固件/基带/传感器/ESP 脚本、ALSA UCM2 与 KDE/GNOME 切屏守护进程 |
| [moto-blanc-dev/robot-shell](https://github.com/moto-blanc-dev/robot-shell) | `main` | Robot Shell Wayland 合成器（`robot-wm`）、Linux-Android 桥接与 greetd 登录管理器 |
| [moto-blanc-dev/libgoodix-qtee](https://github.com/moto-blanc-dev/libgoodix-qtee) | `main` | Goodix Milan-F QTEE 用户态指纹库与 `libfprint` 驱动 |
| [moto-blanc-dev/lineage-23.2-moto-blanc-patches](https://github.com/moto-blanc-dev/lineage-23.2-moto-blanc-patches) | `main` | LineageOS 23.2 AOSP 全部 71 份源码补丁、local manifests 与标准版/GApps 构建脚本 |
| [moto-blanc-dev/android_packages_apps_LinuxHost](https://github.com/moto-blanc-dev/android_packages_apps_LinuxHost) | `main` | Robot Shell 原生 Linux 窗口宿主 Android 应用 |
| [moto-blanc-dev/android_packages_apps_LinuxServices](https://github.com/moto-blanc-dev/android_packages_apps_LinuxServices) | `main` | Robot Shell Android 系统服务集成应用 |
| [moto-blanc-dev/android_packages_apps_ArchPackages](https://github.com/moto-blanc-dev/android_packages_apps_ArchPackages) | `main` | Arch Linux (`pacman`) 软件包管理 Android 应用 |
| [moto-blanc-dev/android_packages_apps_LinuxPolkitAgent](https://github.com/moto-blanc-dev/android_packages_apps_LinuxPolkitAgent) | `main` | Linux PolicyKit (`polkit`) Android 图形鉴权代理应用 |

#### PixelOS 17.2（Android 17）与文档

| 仓库 | 默认分支 | 用途 |
| --- | --- | --- |
| [moto-blanc-dev/android_device_motorola_blanc](https://github.com/moto-blanc-dev/android_device_motorola_blanc) | `pixelos-17-qpr2` | 纯源码设备树 + `patches/` + `scripts/` |
| [moto-blanc-dev/proprietary_vendor_motorola_blanc](https://github.com/moto-blanc-dev/proprietary_vendor_motorola_blanc) | `android-17` | ROM 无关通用 Vendor 仓 |
| [moto-blanc-dev/android_device_motorola_blanc-kernel](https://github.com/moto-blanc-dev/android_device_motorola_blanc-kernel) | `android16-6.12-kmi5` | 自编 GKI `6.12.38-android16-5` `Image` + `system_dlkm/*.ko` |
| [moto-blanc-dev/kernel_manifest](https://github.com/moto-blanc-dev/kernel_manifest) | `android16-6.12-kmi5` | 锁定 `KMI_GENERATION=5` 的 AOSP Kleaf 内核源码 Manifest |
| [moto-blanc-dev/local_manifests](https://github.com/moto-blanc-dev/local_manifests) | `main` | Per-ROM `repo` local manifests |
| [moto-blanc-dev/ota](https://github.com/moto-blanc-dev/ota) | `main` | PixelOS OTA 元数据与 Release 索引 |
| [moto-blanc-dev/docs](https://github.com/moto-blanc-dev/docs) | `main` | 刷入指南、从零编译指南与辅助脚本（本仓库） |

### 免责声明

刷机存在风险，操作前请务必备份个人重要数据。使用本组织发布的镜像、源码与脚本即表示您自行承担相关风险。
