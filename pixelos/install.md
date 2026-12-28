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

## 重要说明：关于自定义 AVB 密钥（`avb_custom_key`）与重锁 Bootloader（`YELLOW`）

我们已通过实机 `abl`（`LinuxLoader.efi`）反汇编并在零售机（`blanc_cn` / `XT2651-4` / `cid: 0x000B` / `secure: yes`）上**实机验证通过**：

1. **零售机支持重锁 Bootloader + `avb_custom_key`（`YELLOW` 验证启动态）**：
   - 执行 `fastboot oem lock` 后，Motorola `abl` 进入重锁态（状态码 `0x88ff`，`securestate: flashing_locked:SDP`），与出厂未解锁态（`0x0000`）不同：**重锁态 `0x88ff` 下 `ValidateVbmetaPublicKey` 会主动调用 `GetUserKey()` 校验已刷入的 `avb_custom_key`（`avb_pkmd.bin`），并跳过仅限出厂锁机态的 SSM OEM 签名拦截**。
   - 实机已验证在 `flashing_locked:SDP` + `verity-state: enforcing (0)` 下正常进入 PixelOS 17.2 系统。
2. **重锁前必须满足的安全前提（防砖底线）**：
   - **必须先在解锁态下验证 `vbmeta_full_embedded.img`（`flags=0`）能正常开机进入系统**，再执行 `fastboot oem lock`；
   - **必须确保 `OEM unlocking` 开启**（即 `frp` 分区末字节为 `0x01`，在 PixelOS Recovery 中可用 `dd if=/dev/block/by-name/frp ...` 确认）。只要 `frp` 末字节为 `0x01`，从重锁态 `0x88ff` 执行 `fastboot oem unlock` 可随时免解锁码重新解锁；**若关闭了 OEM 解锁再回锁，一旦无法开机将失去 Fastboot 解锁退路**；
   - **绝对不可修改或刷入改版 `abl`**：高通 SM8845 QFPROM/XBL 硬件 Secure Boot 强制验签 `abl`，修改 1 字节即进 EDL 9008 变砖。
3. **重锁态与在线 OTA 的取舍**：
   - 解锁态 + 双槽 `vbmeta_disabled.img`（下方方式 A）：可直接通过系统内 **软件更新 (`Updater`)** 无缝跨槽升级内核与系统；
   - 重锁态 + `vbmeta_full_embedded.img`（下方方式 B）：享受完整的 `flashing_locked:SDP` + `YELLOW` 自定义公钥 + 全分区 `dm-verity` Enforcing；但在未来安装包含新 `boot`/`recovery`/`system_dlkm` 或需要切槽的 OTA 前，需先同步目标槽位匹配的 `vbmeta`（或先 `fastboot oem unlock` 后更新再重锁）。

---

## 1. 刷前准备

1. **解锁 Bootloader**：进入 Bootloader Fastboot 后执行 `fastboot getvar securestate`，确认返回 `flashing_unlocked:SDP`。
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

## 4. 启用完整 AVB (`flags=0` + `dm-verity` Enforcing) 并重锁 Bootloader（可选推荐）

> **为什么推荐？**
> 在完成刷机并确认系统正常工作后，启用完整 AVB 并通过 `avb_custom_key` 重锁 Bootloader（`YELLOW` 验证启动态）可同时获得：
> - 真正的 `flashing_locked:SDP` 锁机保护（防止物理接触通过 `fastboot` 篡改分区）；
> - 全分区 `dm-verity` Enforcing（全部 7 个逻辑分区 + 5 个物理分区均由硬件启动链严格校验）；
> - 只要保持 **OEM 解锁（`frp` 末字节 `0x01`）** 开启，日后随时可通过 `fastboot oem unlock` 免解锁码重新解锁。

### 4.1 刷入自定义 AVB 公钥

```bash
fastboot flash avb_custom_key avb_pkmd.bin
```

### 4.2 生成匹配本机当前槽位的完整 AVB `vbmeta_full_embedded.img`

使用设备当前活跃槽位的原厂 `vbmeta`（或从实机当前活跃槽位提取的 7 个未改动原厂分区描述符：`dtbo`、`init_boot`、`pvmfw`、`vendor_boot`、`odm`、`vendor`、`vendor_dlkm`），按 [build.md](../build.md) 第四步运行 `build_full_avb_vbmeta.py --mode embedded --flags 0 --hab-meta blanc_11`（需使用与你刷入的 `boot`/`recovery`/`vbmeta_system` 对应的签名密钥）。

### 4.3 先在解锁态验证完整 AVB 开机（重锁前必做）

```bash
fastboot flash vbmeta_<slot> vbmeta_full_embedded.img
fastboot reboot
```

开机后通过 ADB 确认以下三项全部通过，再进入回锁步骤：

```bash
adb shell getprop ro.boot.veritymode                # 应返回 enforcing
adb shell getprop ro.boot.vbmeta.public_key_digest  # 与 avb_pkmd.bin SHA-256 一致
adb shell ls -l /dev/block/mapper/ | grep verity    # 全部 7 个逻辑分区均为 *-verity
```

### 4.4 重锁 Bootloader（可选推荐，实机已验证 `YELLOW` 态正常开机）

1. **检查安全退路（必做）**：在 PixelOS Recovery 中启用 ADB，确认 `frp` 分区末字节为 `0x01`（表示 OEM 解锁开启，可随时免解锁码 `fastboot oem unlock` 退回）：
   ```bash
   adb shell 'FRP=$(readlink -f /dev/block/by-name/frp); dd if="$FRP" bs=1 skip=$(($(blockdev --getsize64 "$FRP")-1)) count=1 2>/dev/null | od -An -tx1'
   # 必须输出：01
   ```
2. **重启至 Bootloader 并执行重锁**（**注意：重锁会自动清空 `userdata` 并弹出手机屏幕确认界面**）：
   ```bash
   adb reboot bootloader
   fastboot oem lock
   ```
3. **在手机屏幕按音量键 / 电源键确认锁定**，等待终端输出 `(bootloader) Bootloader is now locked`。
4. **核验锁机与验证状态后重启开机**：
   ```bash
   fastboot getvar securestate    # 应返回 flashing_locked:SDP
   fastboot getvar verity-state   # 应返回 enforcing (0)
   fastboot reboot
   ```
5. 设备将弹出 **`YELLOW`** 自定义系统提示并正常启动进入 **PixelOS 17.2**。
   - **如何日后重新解锁**：进入 Bootloader 执行 `fastboot oem unlock`（只要未在系统设置中关闭 OEM 解锁，`frp` 末字节保持 `0x01`，重锁态 `0x88ff` 下无需再次输入 Motorola 解锁码即可直接解锁）。
   - **关于后续 OTA 更新**：重锁态下若未来 OTA 更新包含新 `boot` / `recovery` / `system_dlkm` 或需要切换槽位，请先解锁并确保目标槽位有匹配的 `vbmeta` 后再重新回锁。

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
