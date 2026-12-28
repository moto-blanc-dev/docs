# PixelOS 17.2 (Android 17 QPR2) 刷入指南 — Motorola Razr Fold (`blanc`)

本文档介绍如何在 **Motorola Razr Fold (`blanc` / `XT2651-4`)** 上刷入 **PixelOS 17.2 (Android 17 QPR2)**，支持标准刷入与 **完整 AVB (`flags=0`, `dm-verity` Enforcing) + `avb_custom_key`** 两种模式，并支持通过系统内置 **软件更新 (`Updater`)** 进行 Virtual A/B 在线 OTA 升级。

- **当前版本**：PixelOS 17.2 (`CP4A.261205.010`, Android 17 QPR2 / SDK 37)
- **安全补丁**：`2026-12-05`
- **内核版本**：`6.12.38-android16-5-gb059e02d4f1b-4k` (`KMI_GENERATION=5`, 660/660 模块 0 失配)
- **OTA 包名**：`PixelOS_blanc-17.2-20261228-1013.zip`（`2,492,435,814` 字节 / `2.32 GiB`）
- **SHA-256**：`e4cfd600d0cb11769b08fa5497d7cfb959f7f462dd04b3c4c8eed5e2470d1498`
- **OTA 直链（Cloudflare R2）**：[PixelOS_blanc-17.2-20261228-1013.zip](https://blanc-ota.hcgstudio.com/pixelos/seventeen/PixelOS_blanc-17.2-20261228-1013.zip)
- **GitHub Release（首刷镜像与工具）**：[pixelos-17.2-20261228](https://github.com/moto-blanc-dev/ota/releases/tag/pixelos-17.2-20261228)
- **在线系统更新 (`blanc.json`)**：已启用（**设置 → 系统 → 软件更新**）
- **从零编译指南**：[build.md](../build.md)

---

## 重要警告：切勿在零售机上回锁 Bootloader！

> **为什么不能刷完后回锁 Bootloader？**
> 我们已直接反汇编实机 `abl`（`LinuxLoader.efi`）机器码确认：
> 1. 虽然 `fastboot flash avb_custom_key avb_pkmd.bin` 可以在解锁态成功写入自定义 AVB 公钥，但 `ValidateVbmetaPublicKey` 在调用 `GetUserKey()` 读取 `avb_custom_key` 前会检查门禁函数：仅当设备处于解锁态、非熔断工程板或摩托罗拉内部工程 CID (`0x000F`) 时才允许使用 `avb_custom_key`。
> 2. **在零售机回锁态下，ABL 会直接跳过 `avb_custom_key`**，只认内置的 Motorola 原厂公钥，并触发 `WARNING: OEM images are required in the LOCKED state. Flash a proper OEM signed vbmeta.img first.` 与 `SSM: boot.img not OEM signed in locked state`，导致无法开机。
> 3. `abl` 受高通 QFPROM/XBL 硬件 Secure Boot 保护，**绝对不可修改**（修改 1 字节即进 EDL 9008 变砖）。
>
> **推荐安全方案**：**保持 Bootloader 解锁态**，配合 `avb_custom_key` + 完整 AVB（`vbmeta --flags 0` + 全分区 `dm-verity` Enforcing）即可实现除 BL 锁外完整的全链路分区校验。

---

## 1. 刷前准备

1. **解锁 Bootloader**：进入 Bootloader Fastboot 后执行 `fastboot getvar unlocked`（或确认开机屏幕显示解锁状态）。
2. **确认原厂底包**：本版本基于原厂 Android 16 (`W3WBC36V.36-61-ST4.8`, VSR `202504`)，保留原厂 `vendor`、`odm`、`vendor_dlkm`、`init_boot`、`vendor_boot`、`dtbo` 与基带固件。
   - **强烈建议先完整经历一次原厂 OTA**，确保 `_a` 与 `_b` 两个槽位都有完整的原厂底层固件（避免切槽后缺失非 Android 分区）。
3. **安装 Platform-Tools**：使用最新 [Android SDK Platform-Tools](https://developer.android.com/tools/releases/platform-tools)（`adb` / `fastboot` ≥ r35）。
4. **备份重要数据**：首次从原厂刷入 PixelOS 必须清空用户数据（Format data）。

---

## 2. 下载文件并校验

从 Cloudflare R2 与 GitHub Release [pixelos-17.2-20261228](https://github.com/moto-blanc-dev/ota/releases/tag/pixelos-17.2-20261228) 下载以下文件到同一目录：

| 文件名 | 说明 |
| --- | --- |
| `PixelOS_blanc-17.2-20261228-1013.zip` | 完整 Virtual A/B Partial OTA 包（Cloudflare R2 直链，含 `boot`/`recovery`/`system`/`system_dlkm`/`system_ext`/`product`/`vbmeta_system`） |
| `boot.img` | 首刷用 GKI `6.12.38-android16-5` 内核镜像 |
| `recovery.img` | 首刷用 PixelOS 17 Recovery（支持 Goodix THP 双屏触控） |
| `vbmeta_system.img` | 首刷用 `vbmeta_system`（RSA-4096 签名） |
| `vbmeta_disabled.img` | 通用首刷用 `vbmeta`（内置 `flags=3`，适用于所有底包版本快速首刷） |
| `avb_pkmd.bin` | 1032 字节自定义 AVB 公钥（`SHA-256: 80570289...661858ba`） |
| `build_full_avb_vbmeta.py` | 可选：结合本机原厂槽位分区生成完整 AVB (`flags=0`, `dm-verity` Enforcing) `vbmeta` |
| `flash_recovery.sh` | 一键首刷辅助脚本（Linux / macOS） |
| `SHA256SUMS.txt` / `SHA256SUMS_ZIP.txt` | 首刷镜像与 R2 OTA ZIP 校验值 |

校验命令：
```bash
sha256sum -c SHA256SUMS.txt
sha256sum -c SHA256SUMS_ZIP.txt
```

---

## 3. 首次刷入 PixelOS Recovery 与系统

将手机重启至 Bootloader Fastboot 模式（`adb reboot bootloader` 或关机按住电源键 + 音量下键）。

### 方式 A：标准通用首刷（推荐大多数用户）

- **一键脚本（Linux / macOS）**：
  ```bash
  chmod +x flash_recovery.sh
  ./flash_recovery.sh
  ```
- **或手动命令**（先用 `fastboot getvar current-slot` 确认活跃槽位，下方以 `b` 为例，若为 `a` 则将 `_b` 替换为 `_a`）：
  ```bash
  fastboot flash avb_custom_key avb_pkmd.bin
  fastboot --disable-verity --disable-verification flash vbmeta_b vbmeta_disabled.img
  fastboot flash vbmeta_system_b vbmeta_system.img
  fastboot flash boot_b boot.img
  fastboot flash recovery_b recovery.img
  fastboot reboot recovery
  ```

### 进入 PixelOS Recovery 后完成刷机（支持直接触控操作）

1. **首次全新刷入（必做）**：点击 **Factory reset → Format data/factory reset** 格式化用户数据。
   > 若是从旧版 PixelOS 17.2 覆盖升级（脏刷保留数据），**跳过此步**。
2. 返回主菜单，点击 **Apply update → Apply from ADB**。
3. 在电脑终端执行：
   ```bash
   adb sideload PixelOS_blanc-17.2-20261228-1013.zip
   ```
   > 刷入过程会通过 `update_engine_sideload` 将 7 个系统分区写入非活跃槽位并保留原厂 `vendor`/`odm`/`vendor_dlkm`。若提示是否重启到另一槽位安装附加包，选择 **No**。
4. 点击 **Reboot system now** 重启进入 PixelOS 17.2！

> **注意（双槽位 `vbmeta` 同步）**：`adb sideload` 会将系统更新写入**另一槽位**并切换槽位；如果目标槽位之前还是原厂 `vbmeta`（`flags=0`），首次切槽重启前请在 Bootloader 下对新活跃槽位也执行一次 `vbmeta` 刷入（标准模式刷 `vbmeta_disabled.img`，或按下方方式 B 刷入匹配的完整 AVB `vbmeta_full_embedded.img`）。

---

## 4. 进阶：启用完整 AVB (`flags=0` + `dm-verity` Enforcing)

如果你希望在解锁态下启用与原厂一致的 **全分区 `dm-verity` Enforcing + 全部物理分区哈希校验**：

1. 确保已通过 `fastboot flash avb_custom_key avb_pkmd.bin` 写入本发布版的自定义 AVB 公钥。
2. 使用设备当前活跃槽位的原厂 `vbmeta`（或从实机提取的 7 个未改动原厂分区描述符：`dtbo`、`init_boot`、`pvmfw`、`vendor_boot`、`odm`、`vendor`、`vendor_dlkm`），按 [build.md](../build.md) 第四步运行 `build_full_avb_vbmeta.py --mode embedded --flags 0` 生成与当前槽位完全匹配的 `vbmeta_full_embedded.img`（需使用对应的签名密钥，或自行编译 ROM 并使用自己的密钥签发全套镜像）。
3. 刷入 `vbmeta_full_embedded.img` 到当前活跃槽位后重启：
   ```bash
   fastboot flash vbmeta_<slot> vbmeta_full_embedded.img
   fastboot reboot
   ```
4. 开机后通过 ADB 验证：
   ```bash
   adb shell getprop ro.boot.veritymode                # 应返回 enforcing
   adb shell getprop ro.boot.vbmeta.public_key_digest  # 与 avb_pkmd.bin SHA-256 一致
   adb shell ls -l /dev/block/mapper/ | grep verity    # 全部 7 个逻辑分区均为 *-verity
   ```

---

## 5. 后续在线 OTA 更新

首次刷入 PixelOS 17.2 后，后续更新可直接通过 **设置 → 系统 → 软件更新 (`Updater`)** 在线检查并流式下载安装（无需连接电脑，不清除数据）：
- 元数据：[`moto-blanc-dev/ota`](https://raw.githubusercontent.com/moto-blanc-dev/ota/main/pixelos/seventeen/API/updater/blanc.json)
- 安装包托管：Cloudflare R2 (`https://blanc-ota.hcgstudio.com/pixelos/seventeen/`)

---

## 6. 常见问题

### Q1: 刷完 `vbmeta` 后重启提示 `No valid operating system found`
- 原因通常是当前槽位的 `vbmeta` 与该槽位实际刷入的 `boot`/`system`/`vendor` 哈希不匹配（例如切槽后另一槽位仍为原厂 `vbmeta`，或 `vbmeta` 中错误地 chain 了逻辑分区 `system_dlkm`）。
- 解决：进 Bootloader 确认当前活跃槽位 `fastboot getvar current-slot`，对当前槽位刷入匹配的 `vbmeta_disabled.img`（或重新生成的 `vbmeta_full_embedded.img`）即可恢复。

### Q2: 首次启动或 `adb sideload` 停在 `47%` 很久
- 正常现象：`0% → 47%` 期间电脑将 `2.32 GiB` ZIP 传输到设备内存，随后设备端 `update_engine_sideload` 解压并写入分区（约 2～5 分钟），完成后直接输出 `Total xfer: 1.00x`。

### Q3: 如何回退原厂系统
- 进入 Bootloader Fastboot 后使用 Motorola Rescue / 原厂线刷包完整刷回原厂分区并 `fastboot -w`。
