# PixelOS 17.2 (Android 17 QPR2) Installation Guide — Motorola Razr Fold (`blanc`)

[English](#english) | [中文](#中文)

---

<a id="english"></a>

## English

This guide covers installing and updating **PixelOS 17.2 (Android 17 QPR2)** on **Motorola Razr Fold (`blanc` / `XT2651-4`)** via PixelOS Recovery (`adb sideload`) and the built-in **System update (`Updater`)** app.

- **Version**: PixelOS 17.2 (`CP4A.261205.010`, Android 17 QPR2 / SDK 37)
- **Security Patch**: `2026-12-05`
- **Kernel**: `6.12.38-android16-5-gb059e02d4f1b-4k` (`KMI_GENERATION=5`, 660/660 stock modules matched)
- **OTA Package**: `PixelOS_blanc-17.2-20261228-1013.zip` (`2,492,435,814` bytes / `2.32 GiB`)
- **SHA-256**: `e4cfd600d0cb11769b08fa5497d7cfb959f7f462dd04b3c4c8eed5e2470d1498`
- **Direct OTA Download (Cloudflare R2)**: [PixelOS_blanc-17.2-20261228-1013.zip](https://blanc-ota.hcgstudio.com/pixelos/seventeen/PixelOS_blanc-17.2-20261228-1013.zip)
- **GitHub Release (First-Flash Images & Helper Script)**: [pixelos-17.2-20261228](https://github.com/moto-blanc-dev/ota/releases/tag/pixelos-17.2-20261228)
- **In-App OTA Metadata**: Enabled (**Settings → System → System update**)
- **Build from Source**: [build.md](../build.md)

### 1. Prerequisites

1. **Unlocked Bootloader**: Boot into Bootloader Fastboot mode and run `fastboot getvar securestate`, confirming it returns `flashing_unlocked:SDP`.
2. **Stock Firmware Baseline**: Built on stock Android 16 (`W3WBC36V.36-61-ST4.8`, VSR `202504`), keeping stock `vendor`, `odm`, `vendor_dlkm`, `init_boot`, `vendor_boot`, `dtbo`, and radio partitions untouched.
   - **Recommended**: Complete at least one stock OTA update before flashing so both slots (`_a` and `_b`) have complete stock firmware partitions.
3. **Platform-Tools**: Install the latest [Android SDK Platform-Tools](https://developer.android.com/tools/releases/platform-tools) (`adb` / `fastboot` ≥ r35).
4. **Backup Data**: A clean install from stock requires formatting `userdata`.

### 2. Download & Verify Files

Download the OTA ZIP from Cloudflare R2 and the first-flash files from GitHub Release [pixelos-17.2-20261228](https://github.com/moto-blanc-dev/ota/releases/tag/pixelos-17.2-20261228) into the same folder:

| File | Description |
| --- | --- |
| `PixelOS_blanc-17.2-20261228-1013.zip` | Virtual A/B Partial OTA package (Cloudflare R2 direct link: `boot`, `recovery`, `system`, `system_dlkm`, `system_ext`, `product`, `vbmeta_system`) |
| `boot.img` | First-flash GKI `6.12.38-android16-5` kernel image |
| `recovery.img` | First-flash PixelOS 17 Recovery (Goodix THP dual-screen touch enabled) |
| `vbmeta_system.img` | First-flash `vbmeta_system` image |
| `vbmeta_disabled.img` | First-flash `vbmeta` image (`flags=3`) |
| `avb_pkmd.bin` | Public RSA-4096 AVB key (`SHA-256: 80570289...661858ba`) |
| `flash_recovery.sh` | One-click first-flash script (Linux / macOS) |
| `SHA256SUMS.txt` / `SHA256SUMS_ZIP.txt` | Checksums for first-flash files and the R2 OTA ZIP |

Verify checksums (Linux / macOS):
```bash
sha256sum -c SHA256SUMS.txt
sha256sum -c SHA256SUMS_ZIP.txt
```

### 3. Flash PixelOS Recovery & Sideload ROM (First Install)

Reboot into Bootloader Fastboot mode (`adb reboot bootloader`, or power off and hold Power + Volume Down).

- **Option 1 — Helper Script (Linux / macOS)**:
  ```bash
  chmod +x flash_recovery.sh
  ./flash_recovery.sh
  ```
- **Option 2 — Manual Commands** (check active slot with `fastboot getvar current-slot`; replace `b` / `a` below if your active slot is `a`):
  ```bash
  fastboot --disable-verity --disable-verification flash vbmeta_a vbmeta_disabled.img
  fastboot --disable-verity --disable-verification flash vbmeta_b vbmeta_disabled.img
  fastboot flash vbmeta_system_b vbmeta_system.img
  fastboot flash boot_b boot.img
  fastboot flash recovery_b recovery.img
  fastboot reboot recovery
  ```

Once the device boots into **PixelOS Recovery** (touchscreen works directly):

1. **Clean install from stock (required)**: Tap **Factory reset → Format data/factory reset**.
   > Skip this step if dirty-flashing an update over an existing PixelOS 17.2 installation.
2. Return to the main menu and tap **Apply update → Apply from ADB**.
3. Run on your PC:
   ```bash
   adb sideload PixelOS_blanc-17.2-20261228-1013.zip
   ```
   > `update_engine_sideload` installs the 7 system/kernel partitions to the inactive slot while keeping stock `vendor` / `odm` / `vendor_dlkm` intact. If prompted to reboot to recovery for add-ons, choose **No**.
4. Tap **Reboot system now** to boot into PixelOS 17.2.

### 4. Future In-App OTA Updates

After initial installation, install future updates directly from **Settings → System → System update (`Updater`)** with no PC required and without wiping data:
- Metadata: [`moto-blanc-dev/ota`](https://raw.githubusercontent.com/moto-blanc-dev/ota/main/pixelos/seventeen/API/updater/blanc.json)
- Streaming Host: Cloudflare R2 (`https://blanc-ota.hcgstudio.com/pixelos/seventeen/`)

### 5. FAQ

- **`No valid operating system found` after flashing**: Ensure `vbmeta_disabled.img` has been flashed to both `_a` and `_b` slots with `--disable-verity --disable-verification`.
- **`adb sideload` pauses at `47%`**: Normal behavior. The host finishes transferring the `2.32 GiB` ZIP to RAM by `47%`; the device then writes partitions in `Step 1/2` and `Step 2/2` (~2–5 minutes) before finishing with `Total xfer: 1.00x`.
- **Returning to stock**: Boot into Bootloader Fastboot and flash the full stock Motorola firmware package, then run `fastboot -w`.

---

<a id="中文"></a>

## 中文

本文档介绍如何在 **Motorola Razr Fold (`blanc` / `XT2651-4`)** 上通过 PixelOS Recovery（`adb sideload`）首次刷入 **PixelOS 17.2 (Android 17 QPR2)**，以及后续通过系统内置 **软件更新 (`Updater`)** 进行在线 Virtual A/B 升级。

- **当前版本**：PixelOS 17.2 (`CP4A.261205.010`, Android 17 QPR2 / SDK 37)
- **安全补丁**：`2026-12-05`
- **内核版本**：`6.12.38-android16-5-gb059e02d4f1b-4k` (`KMI_GENERATION=5`, 660/660 模块 0 失配)
- **OTA 包名**：`PixelOS_blanc-17.2-20261228-1013.zip`（`2,492,435,814` 字节 / `2.32 GiB`）
- **SHA-256**：`e4cfd600d0cb11769b08fa5497d7cfb959f7f462dd04b3c4c8eed5e2470d1498`
- **OTA 直链（Cloudflare R2）**：[PixelOS_blanc-17.2-20261228-1013.zip](https://blanc-ota.hcgstudio.com/pixelos/seventeen/PixelOS_blanc-17.2-20261228-1013.zip)
- **GitHub Release（首刷镜像与工具）**：[pixelos-17.2-20261228](https://github.com/moto-blanc-dev/ota/releases/tag/pixelos-17.2-20261228)
- **在线系统更新 (`blanc.json`)**：已启用（**设置 → 系统 → 软件更新**）
- **从零编译指南**：[build.md](../build.md)

### 1. 刷前准备

1. **解锁 Bootloader**：进入 Bootloader Fastboot 后执行 `fastboot getvar securestate`，确认返回 `flashing_unlocked:SDP`。
2. **确认原厂底包**：本版本基于原厂 Android 16 (`W3WBC36V.36-61-ST4.8`, VSR `202504`)，保留原厂 `vendor`、`odm`、`vendor_dlkm`、`init_boot`、`vendor_boot`、`dtbo` 与基带固件。
   - **强烈建议先完整经历一次原厂 OTA**，确保 `_a` 与 `_b` 两个槽位均有完整的原厂底层固件。
3. **安装 Platform-Tools**：使用最新 [Android SDK Platform-Tools](https://developer.android.com/tools/releases/platform-tools)（`adb` / `fastboot` ≥ r35）。
4. **备份重要数据**：首次从原厂刷入 PixelOS 必须格式化用户数据（Format data）。

### 2. 下载文件并校验

从 Cloudflare R2 与 GitHub Release [pixelos-17.2-20261228](https://github.com/moto-blanc-dev/ota/releases/tag/pixelos-17.2-20261228) 下载以下文件到同一目录：

| 文件名 | 说明 |
| --- | --- |
| `PixelOS_blanc-17.2-20261228-1013.zip` | 完整 Virtual A/B Partial OTA 包（Cloudflare R2 直链，含 `boot`/`recovery`/`system`/`system_dlkm`/`system_ext`/`product`/`vbmeta_system`） |
| `boot.img` | 首刷用 GKI `6.12.38-android16-5` 内核镜像 |
| `recovery.img` | 首刷用 PixelOS 17 Recovery（支持 Goodix THP 双屏触控） |
| `vbmeta_system.img` | 首刷用 `vbmeta_system` 镜像 |
| `vbmeta_disabled.img` | 首刷用 `vbmeta` 镜像（`flags=3`） |
| `avb_pkmd.bin` | 自定义 AVB 公钥（`SHA-256: 80570289...661858ba`） |
| `flash_recovery.sh` | 一键首刷辅助脚本（Linux / macOS） |
| `SHA256SUMS.txt` / `SHA256SUMS_ZIP.txt` | 首刷镜像与 R2 OTA ZIP 校验值 |

校验命令：
```bash
sha256sum -c SHA256SUMS.txt
sha256sum -c SHA256SUMS_ZIP.txt
```

### 3. 首次刷入 PixelOS Recovery 与系统

将手机重启至 Bootloader Fastboot 模式（`adb reboot bootloader` 或关机按住电源键 + 音量下键）。

- **方式一：一键脚本（Linux / macOS）**：
  ```bash
  chmod +x flash_recovery.sh
  ./flash_recovery.sh
  ```
- **方式二：手动命令**（先用 `fastboot getvar current-slot` 确认活跃槽位，下方以 `b` 为例，若为 `a` 则将 `_b` 替换为 `_a`）：
  ```bash
  fastboot --disable-verity --disable-verification flash vbmeta_a vbmeta_disabled.img
  fastboot --disable-verity --disable-verification flash vbmeta_b vbmeta_disabled.img
  fastboot flash vbmeta_system_b vbmeta_system.img
  fastboot flash boot_b boot.img
  fastboot flash recovery_b recovery.img
  fastboot reboot recovery
  ```

进入 **PixelOS Recovery** 后（支持直接触控操作）：

1. **首次全新刷入（必做）**：点击 **Factory reset → Format data/factory reset** 格式化用户数据。
   > 若是从旧版 PixelOS 17.2 覆盖升级（脏刷保留数据），**跳过此步**。
2. 返回主菜单，点击 **Apply update → Apply from ADB**。
3. 在电脑终端执行：
   ```bash
   adb sideload PixelOS_blanc-17.2-20261228-1013.zip
   ```
   > `update_engine_sideload` 会将 7 个系统/内核分区写入非活跃槽位并保留原厂 `vendor`/`odm`/`vendor_dlkm`。若提示是否重启到另一槽位安装附加包，选择 **No**。
4. 点击 **Reboot system now** 重启进入 PixelOS 17.2！

### 4. 后续在线 OTA 更新

首次刷入 PixelOS 17.2 后，后续更新可直接通过 **设置 → 系统 → 软件更新 (`Updater`)** 在线检查并流式下载安装（无需连接电脑，不清除数据）：
- 元数据：[`moto-blanc-dev/ota`](https://raw.githubusercontent.com/moto-blanc-dev/ota/main/pixelos/seventeen/API/updater/blanc.json)
- 安装包托管：Cloudflare R2 (`https://blanc-ota.hcgstudio.com/pixelos/seventeen/`)

### 5. 常见问题

- **刷完重启提示 `No valid operating system found`**：请确认 `_a` 与 `_b` 两个槽位均已刷入带 `--disable-verity --disable-verification` 参数的 `vbmeta_disabled.img`。
- **`adb sideload` 停在 `47%` 很久**：正常现象，`0% → 47%` 期间电脑将 `2.32 GiB` ZIP 传输到设备内存，随后设备端解压写入分区（约 2～5 分钟），完成后直接输出 `Total xfer: 1.00x`。
- **回退原厂系统**：进入 Bootloader Fastboot 后使用 Motorola Rescue / 原厂线刷包完整刷回原厂分区并执行 `fastboot -w`。
