# Mainline Arch Linux Installation Guide — Motorola Razr Fold (`blanc`)

[English](#english) | [中文](#中文)

---

<a id="english"></a>

## English

This guide covers installing **Mainline Arch Linux (`aarch64`, Linux `7.4.0-moto-blanc`)** on the **Motorola Razr Fold (`blanc` / `XT2651-1` / `XT2651-4` / `XT2651-5`)** using the fastboot flasher bundle and the on-device touch QML Material 3 installer.

### What Gets Installed

- **EDK2 UEFI (`boot_edk2.img`)**: Boots directly from Android `boot` with `SuperLpDiskDxe` reading dynamic partitions inside `super`.
- **`super` Dynamic Partition Layout (`super-moto-blanc-installer.simg`)**:
  - `esp` (512 MiB FAT32): Houses `systemd-boot` and the lowest-priority installer UKI (`/EFI/Linux/zzz-moto-blanc-installer.efi`, `SORT_KEY=zzz-installer`). Once Arch Linux installs `/EFI/Linux/arch-linux-moto-blanc.efi`, Arch Linux automatically becomes the default boot entry while keeping the installer available at the bottom of the boot menu for recovery or reinstallation.
  - `installer` (read-only compressed EROFS): Boots via `overlayfs` (`tmpfs` upper layer) into the touch-first Qt6/QML Material 3 installer (`moto-blanc-installer`).
- **Installed Arch Linux (`userdata`, ext4)**:
  - Official **Arch Linux Ports (`aarch64`)** (`[core]`, `[extra]`, `[forge]`) + trusted **`[renegade-project]`** (`https://mirror.renegade-project.tech/arch/$arch`)
  - Complete hardware enablement base packages (dual 120 Hz OLED foldable panels, Goodix touch, Adreno 829 OpenGL/Vulkan via `mesa-adreno8`, WCN7851 Wi-Fi/BT, AudioReach ALSA UCM2/PipeWire, Hexagon FastRPC sensors, Qualcomm CAMSS/libcamera, Iris VPU40, 5G/VoLTE/VoNR via `modemmanager-qmap` + `81voltd`, Goodix QTEE fingerprint via `libfprint-moto-blanc`)
  - Your choice of graphical environment:
    1. **Robot Shell (Recommended)** — Integrated Android + Linux desktop experience (Waydroid + LineageOS 23.2 `user` Vanilla or GApps downloaded from Cloudflare R2 + native Linux apps via `robot-shell`). Uses a 4–16 digit numeric PIN password.
    2. **KDE Plasma + Plasma DM (`plasma-login-manager`)** — Full desktop experience with automatic foldable screen switching (`moto-blanc-fold-switch`) and `plasma-keyboard`.
    3. **GNOME + GDM** — Full desktop experience with automatic foldable screen switching (`moto-blanc-fold-switch`) and built-in touch virtual keyboard.

---

### Prerequisites

1. **Unlocked Bootloader** (`fastboot getvar securestate` reports `flashing_unlocked`).
2. **Full Backup**: Flashing `super` replaces Android system partitions, and running the on-device installer formats `userdata` as `ext4`. Stock firmware partitions (`modem`, `bluetooth`, `dsp`, `persist`, `abl`, `tz`, etc.) are **preserved untouched** and mounted read-only at runtime by Linux.
3. **Android SDK Platform-Tools** (`fastboot`) on your Linux, macOS, or Windows PC.
4. **Network Access**: Wi-Fi AP or a USB-C Ethernet adapter (supported in the installer; device-side USB gadget interfaces are ignored).

---

### Official Stock ROM Anti-Rollback (`AVB rollback_index`) Matrix & Flashing Advice

Every official Motorola Razr Fold stock ROM ships a signed `vbmeta.img` with an AVB `rollback_index`. We audited official stock releases across regions:

| Region / Channel | Model | Firmware Build | Security Patch | AVB `rollback_index` | Recommendation |
| --- | --- | --- | --- | --- | --- |
| `RETCN` (`blanc_cn`) | `XT2651-4` | `W3WBC36.36-44-7` | `2026-04-01` | **`2`** | **Upgrade stock firmware to ≥ `2026-06`/`2026-07` first** for latest modem/DSP/BT firmware, or flash with `vbmeta_disabled_rb0.img`. **Do not** flash `rb6` if you plan to return to `2026-04` stock without upgrading. |
| `RETEU` (`blanc_g`) | `XT2651-1` | `W3WB36.36-80-3` | `2026-05` / `06-01` | **`4`** | Compatible directly using **`vbmeta_disabled_rb0.img`** (default). |
| `RETAPAC` (`blanc_g`) | `XT2651-1` | `W3WBS36.36-48-5-1` | `2026-06-01` | **`5`** | Compatible directly using **`vbmeta_disabled_rb0.img`** (default). |
| `RETJP` (`blanc_g`) | `XT2651-5` | `W3WB36.36-104` | `2026-07-01` | **`6`** (Latest Global) | **Recommended baseline.** Use **`vbmeta_disabled_rb0.img`** (or `vbmeta_disabled_rb6.img` if your bootloader enforces `rb >= 6`). |
| `RETCN` (`blanc_cn`) | `XT2651-4` | `W3WBC36.36-114-4` | `2026-07-01` | **`6`** (Latest CN) | **Recommended baseline.** Use **`vbmeta_disabled_rb0.img`** (or `vbmeta_disabled_rb6.img` if your bootloader enforces `rb >= 6`). |
| Future Stock ROM | Any | Newer than `2026-07` | `> 2026-07-01` | **`> 6`** | Try **`vbmeta_disabled_rb0.img`** first. If unlocked ABL rejects a lower rollback index, flash your stock ROM's own `vbmeta.img` with `fastboot --disable-verity --disable-verification flash vbmeta vbmeta.img` (patches flags to `3` while preserving your stock `rollback_index`). |

> **Why is `vbmeta_disabled_rb0.img` the default?**
> With an unlocked bootloader and `--disable-verity --disable-verification`, ABL boots `vbmeta_disabled_rb0.img` cleanly across stock versions without permanently advancing AVB rollback fuses. `vbmeta_disabled_rb6.img` is bundled as an immediate fallback matching the latest verified `2026-07` firmware (`rollback_index = 6`).

---

### Step 1: Flash the Installer Bundle via Fastboot

Download and extract `moto-blanc-linux-installer-v1.0.0.zip` (available in the `moto-blanc-dev/moto-blanc-installer` Releases once published).

1. Reboot your phone into **Fastboot / Bootloader** mode (`adb reboot bootloader` or hold **Volume Down + Power**).
2. Run the one-click flashing script:
   - **Linux / macOS**:
     ```bash
     chmod +x flash_installer.sh
     ./flash_installer.sh
     ```
   - **Windows**: Double-click `flash_installer.bat`.

The script verifies `SHA256SUMS.txt`, checks `product == blanc` and unlocked bootloader status, presents the anti-rollback choices, flashes `vbmeta_a`, `vbmeta_b`, `boot_<active_slot>`, and `super`, then reboots into EDK2.

#### Manual Fastboot Commands (Optional)

```bash
sha256sum -c SHA256SUMS.txt
SLOT=$(fastboot getvar current-slot 2>&1 | sed -n 's/^current-slot:[[:space:]]*//p' | tr -d '\r')
fastboot --disable-verity --disable-verification flash vbmeta_a vbmeta_disabled_rb0.img
fastboot --disable-verity --disable-verification flash vbmeta_b vbmeta_disabled_rb0.img
fastboot flash "boot_${SLOT}" boot_edk2.img
fastboot flash super super-moto-blanc-installer.simg
fastboot reboot
```

---

### Step 2: Complete the On-Device Touch Installer

After rebooting, EDK2 launches `systemd-boot`, which automatically starts the touch QML installer (`zzz-moto-blanc-installer.efi`):

1. **Language**: Choose `简体中文` or `English`.
2. **Network**:
   - Connect to Wi-Fi using the built-in touch keyboard, **or**
   - Plug in a USB-C Ethernet adapter (automatic DHCP; device-side USB gadget interfaces are ignored).
3. **Manifest & Desktop Selection**:
   - The installer fetches the latest package manifest from `moto-blanc-dev/moto-blanc-installer`.
   - Select one graphical environment:
     - **Robot Shell (Recommended)** → also choose Android image variant downloaded from Cloudflare R2 (`blanc-ota.hcgstudio.com`):
       - **LineageOS (Vanilla)** (`lineage-23.2-moto-blanc-vanilla-*.tar.zst`)
       - **LineageOS + GApps** (`lineage-23.2-moto-blanc-gapps-*.tar.zst`, includes NikGapps Stock)
     - **KDE Plasma Desktop** (includes Plasma Login Manager, `moto-blanc-fold-switch`, and `plasma-keyboard`)
     - **GNOME Desktop** (includes GDM, `moto-blanc-fold-switch`, and built-in on-screen keyboard)
4. **Account & Hostname**:
   - Set your hostname, administrator username (added to `wheel` with `sudo`), and password.
   - *Note*: **Robot Shell** enforces a **4–16 digit numeric PIN** so Android lockscreen & Linux PAM stay unified.
5. **Install**:
   - Review the summary and tap **Install**. Real-time logs stream on screen while the installer formats `userdata`, bootstraps Arch Linux Ports + `[renegade-project]` (`renegade-project-keyring`), runs `pacstrap`, downloads & verifies the LineageOS tarball (if Robot Shell), applies device configurations, and generates `/efi/EFI/Linux/arch-linux-moto-blanc.efi`.
6. **Reboot**: Tap **Reboot** to boot straight into Arch Linux!

---

### Recovery, Reinstalling, and Returning to Stock Android

- **Re-enter the Touch Installer**: Hold **Volume Up / Down** during the 3-second `systemd-boot` countdown and choose **Motorola Razr Fold Linux Installer** at the bottom of the boot menu.
- **Return to Stock Android**: Reboot into Fastboot (`Volume Down + Power`) and flash your official Motorola Rescue / stock firmware package (`boot`, `vbmeta`, `super`, and erase `userdata`).

---

<a id="中文"></a>

## 中文

本指南介绍如何通过线刷安装器与机内触屏 QML (Material 3) 安装界面，在 **Motorola Razr Fold（`blanc` / `XT2651-1` / `XT2651-4` / `XT2651-5`）** 上安装 **主线 Arch Linux（`aarch64`，内核 `7.4.0-moto-blanc`）**。

### 系统架构与分区设计

- **EDK2 UEFI（`boot_edk2.img`）**：刷入 Android `boot` 分区，内置 `SuperLpDiskDxe` 驱动直接读取 `super` 中的动态逻辑分区。
- **`super` 动态分区布局（`super-moto-blanc-installer.simg`）**：
  - `esp`（512 MiB FAT32）：存放 `systemd-boot` 与优先级最低的安装器 UKI（`/EFI/Linux/zzz-moto-blanc-installer.efi`，`SORT_KEY=zzz-installer`）。安装完 Arch Linux 生成 `/EFI/Linux/arch-linux-moto-blanc.efi` 后，系统会自动默认启动 Arch Linux，同时在启动菜单最底部保留安装器条目以便日后重装或修复。
  - `installer`（只读压缩 EROFS）：启动时自动通过 `overlayfs`（内存 `tmpfs` 上层）挂载，进入触屏 Qt6/QML Material 3 安装器（`moto-blanc-installer`）。
- **已安装的 Arch Linux（`userdata`，ext4）**：
  - 预置 **Arch Linux Ports (`aarch64`)** 源（`[core]` / `[extra]` / `[forge]`）并自动添加信任 **`[renegade-project]`**（`https://mirror.renegade-project.tech/arch/$arch`）。
  - 必选基础包启用整机全部硬件能力（内外 120Hz 折叠双屏、Goodix 触控、Adreno 829 OpenGL/Vulkan `mesa-adreno8`、WCN7851 Wi-Fi/蓝牙、AudioReach 音频与通话、Hexagon 传感器、多摄 `libcamera`、Iris 硬件编解码、5G/VoLTE/VoNR `modemmanager-qmap` + `81voltd`、Goodix QTEE 指纹 `libfprint-moto-blanc`），不包含任何测试包。
  - 图形界面三选一：
    1. **Robot Shell（推荐）**：Android + Linux 桌面融合体验（Waydroid + 从 Cloudflare R2 下载的 `user` 版 LineageOS 23.2 标准版或 GApps 版 + 原生 Linux 桌面应用），仅使用 4～16 位纯数字密码。
    2. **KDE Plasma 桌面 + Plasma DM（`plasma-login-manager`）**：完整桌面体验，自动集成折叠屏自动切屏守护进程（`moto-blanc-fold-switch`）与虚拟键盘（`plasma-keyboard`）。
    3. **GNOME 桌面 + GDM**：完整桌面体验，自动集成折叠屏自动切屏守护进程（`moto-blanc-fold-switch`）与 GNOME 内置触屏虚拟键盘。

---

### 刷前准备

1. **已解锁 Bootloader**（`fastboot getvar securestate` 显示 `flashing_unlocked`）。
2. **完整备份个人数据**：刷入 `super` 会替换原 Android 系统分区，在机内执行安装时会格式化 `userdata` 为 `ext4`。原厂固件分区（`modem`、`bluetooth`、`dsp`、`persist`、`abl`、`tz` 等）会完整保留并供 Linux 只读挂载。
3. 电脑已安装 **Android SDK Platform-Tools**（`fastboot`）。
4. 准备可用的 Wi-Fi 网络或 USB-C 有线网卡（安装器支持外部 USB 网卡，自动排除本机 USB Gadget 虚拟网卡）。

---

### 官方原厂 ROM 防回滚位（`AVB rollback_index`）与分版本刷入建议

经实测校验不同地区与时间的官方原厂 `vbmeta.img`，防回滚位对应关系如下：

| 地区 / 渠道 | 型号 | 官方固件版本号 | 安全补丁日期 | AVB `rollback_index` | 刷入建议 |
| --- | --- | --- | --- | --- | --- |
| `RETCN` (`blanc_cn`) | `XT2651-4` | `W3WBC36.36-44-7` | `2026-04-01` | **`2`** | **建议先升级至 `2026-06`/`2026-07` 官方底包**以获得最新基带/DSP/蓝牙固件，或直接使用默认的 `vbmeta_disabled_rb0.img` 刷入。**切勿**在想退回 `2026-04` 官方包前刷入 `rb6`。 |
| `RETEU` (`blanc_g`) | `XT2651-1` | `W3WB36.36-80-3` | `2026-05` / `06-01` | **`4`** | 直接使用默认的 **`vbmeta_disabled_rb0.img`** 刷入即可。 |
| `RETAPAC` (`blanc_g`) | `XT2651-1` | `W3WBS36.36-48-5-1` | `2026-06-01` | **`5`** | 直接使用默认的 **`vbmeta_disabled_rb0.img`** 刷入即可。 |
| `RETJP` (`blanc_g`) | `XT2651-5` | `W3WB36.36-104` | `2026-07-01` | **`6`**（最新海外版） | **推荐底包基线**。优先使用 **`vbmeta_disabled_rb0.img`**；如引导器要求 `rb >= 6` 则选 `vbmeta_disabled_rb6.img`。 |
| `RETCN` (`blanc_cn`) | `XT2651-4` | `W3WBC36.36-114-4` | `2026-07-01` | **`6`**（最新国行版） | **推荐底包基线**。优先使用 **`vbmeta_disabled_rb0.img`**；如引导器要求 `rb >= 6` 则选 `vbmeta_disabled_rb6.img`。 |
| 未来更新的官方底包 | 任意 | 高于 `2026-07` | `> 2026-07-01` | **`> 6`** | 优先尝试 **`vbmeta_disabled_rb0.img`**；若解锁后的 ABL 拒绝低于当前版本的回滚位，请在脚本中选择 `[3]` 指定你当前官方底包里的原版 `vbmeta.img`（`fastboot --disable-verity --disable-verification` 会在保留原厂回滚位的同时原位禁用校验）。 |

> **为什么默认推荐 `vbmeta_disabled_rb0.img`？**
> 在已解锁 Bootloader 并附加 `--disable-verity --disable-verification` 刷入时，高通 ABL 会正常引导 `rb0` 且**不会永久抬高设备 AVB 防回滚计数**；包内同时提供 `vbmeta_disabled_rb6.img` 以匹配最新 `2026-07` 官方 ROM（`rollback_index = 6`）。

---

### 第一步：线刷安装器刷机包

下载并解压 `moto-blanc-linux-installer-v1.0.0.zip`（正式发布后位于 `moto-blanc-dev/moto-blanc-installer` Releases）。

1. 将手机重启至 **Fastboot / Bootloader** 模式（`adb reboot bootloader` 或开机按住 **音量下 + 电源键**）。
2. 运行一键刷入脚本：
   - **Linux / macOS**：
     ```bash
     chmod +x flash_installer.sh
     ./flash_installer.sh
     ```
   - **Windows**：双击运行 `flash_installer.bat`。

脚本会自动校验 `SHA256SUMS.txt`、检查机型代号 `blanc` 与解锁状态、展示防回滚版本建议并供选择 `vbmeta`，确认后刷入 `vbmeta_a`、`vbmeta_b`、`boot_<当前槽位>` 与 `super`，并自动重启进入 EDK2 与触屏安装器。

#### 手动线刷命令（可选）

```bash
sha256sum -c SHA256SUMS.txt
SLOT=$(fastboot getvar current-slot 2>&1 | sed -n 's/^current-slot:[[:space:]]*//p' | tr -d '\r')
fastboot --disable-verity --disable-verification flash vbmeta_a vbmeta_disabled_rb0.img
fastboot --disable-verity --disable-verification flash vbmeta_b vbmeta_disabled_rb0.img
fastboot flash "boot_${SLOT}" boot_edk2.img
fastboot flash super super-moto-blanc-installer.simg
fastboot reboot
```

---

### 第二步：在手机触屏安装器中完成安装

重启后 EDK2 会引导 `systemd-boot` 并自动进入只读 EROFS 触屏安装系统：

1. **选择语言**：选择 `简体中文` 或 `English`。
2. **连接网络**：
   - 使用内置触屏键盘连接 Wi-Fi；**或**
   - 直接插入 USB-C 有线网卡自动获取 IP（自动排除本机 USB Gadget）。
3. **读取安装清单与选择桌面**：
   - 安装器自动从 GitHub 读取 `moto-blanc-dev/moto-blanc-installer` 的最新 `manifest.json`。
   - 图形界面三选一：
     - **Robot Shell（推荐）**：同时选择从 Cloudflare R2（`blanc-ota.hcgstudio.com`）下载的专用 `user` 版 Android 镜像：
       - **LineageOS 标准版**（`lineage-23.2-moto-blanc-vanilla-*.tar.zst`）
       - **LineageOS + GApps**（`lineage-23.2-moto-blanc-gapps-*.tar.zst`，内置 NikGapps Stock）
     - **KDE Plasma 桌面**（Plasma DM + 折叠屏自动切屏 + `plasma-keyboard` 虚拟键盘）
     - **GNOME 桌面**（GDM + 折叠屏自动切屏 + 内置触屏虚拟键盘）
4. **账户与主机名设置**：
   - 设置主机名、管理员用户名（加入 `wheel` 组并具备 `sudo` 权限）与密码。
   - **注意**：选择 **Robot Shell** 时密码限定为 **4～16 位纯数字**，以保持 Android 锁屏与 Linux PAM 认证一致。
5. **执行安装与实时日志**：
   - 确认配置并点击 **开始安装**。界面实时滚动显示 `pacstrap`、签名密钥环初始化（含 `mirror.renegade-project.tech`）、Android 镜像下载与 SHA-256 校验、系统后处理以及生成 Arch Linux UKI（`/efi/EFI/Linux/arch-linux-moto-blanc.efi`）的完整日志。
6. **完成重启**：点击 **立即重启** 即可默认进入全新安装的 Arch Linux！

---

### 重新进入安装器 / 恢复官方 Android

- **重新进入安装器**：开机 `systemd-boot` 3 秒倒计时期间按音量键呼出启动菜单，选择最底部的 **Motorola Razr Fold Linux Installer**。
- **恢复官方 Android**：进入 Fastboot 模式后使用官方线刷包刷回 `boot`、`vbmeta`、`super` 并清除 `userdata` 即可。
