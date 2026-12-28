# Build Guide (Kernel + PixelOS 17.2 ROM) — Motorola Razr Fold (`blanc`)

[English](#english) | [中文](#中文)

---

<a id="english"></a>

## English

All builds use a **100% reproducible dual-manifest architecture**:
1. **Kernel Manifest** ([`moto-blanc-dev/kernel_manifest`](https://github.com/moto-blanc-dev/kernel_manifest)): Builds the stamped GKI `6.12` kernel (`KMI_GENERATION=5`) via AOSP Kleaf/Bazel and validates ABI compatibility against all 660 stock vendor `.ko` modules.
2. **ROM Local Manifest** ([`moto-blanc-dev/local_manifests`](https://github.com/moto-blanc-dev/local_manifests)): Syncs the device tree, kernel artifacts repo, vendor blobs repo, and upstream `OpenEUICC`, outputting a Virtual A/B Partial OTA ZIP (preserving stock `vendor` / `odm` / `vendor_dlkm`).

> **Why must the kernel stay on `KMI_GENERATION=5`?**
> All 660 stock `blanc` vendor `.ko` modules (`333` in `vendor_ramdisk` + `327` in `vendor_dlkm`) are built with `CONFIG_GENDWARFKSYMS=y` against `KMI_GENERATION=5`. Bumping to `KMI_GENERATION=6/7` (`android16-6.12-2025-12`+) causes 1,959 unique / 16,451 total symbol CRC mismatches. Pinning `common-android16-6.12-2025-09` delivers security and bugfix updates through 2026-12-14 (+191 commits ahead of stock) with **0 missing symbols and 0 CRC mismatches**.

### Requirements

- Linux x86_64 (Arch / Ubuntu 22.04+ recommended)
- ≥ 16 CPU cores, ≥ 32 GB RAM (64 GB or ample swap recommended)
- Free disk space: ~300–350 GB for ROM build (+ ~40 GB if building the kernel from source)
- Standard AOSP build dependencies: `repo`, `git`, `git-lfs`, `python3`, `ccache`, `binutils` (`readelf`)

### Step 1 (Optional): Build the GKI 6.12 Kernel from Source

Skip this step if you only want to build the ROM (`local_manifests` automatically fetches the prebuilt artifacts from [`android_device_motorola_blanc-kernel`](https://github.com/moto-blanc-dev/android_device_motorola_blanc-kernel)).

```bash
mkdir -p blanc-kernel-src && cd blanc-kernel-src
repo init -u https://github.com/moto-blanc-dev/kernel_manifest -b android16-6.12-kmi5
repo sync -c --no-clone-bundle --no-tags -j$(nproc)

# Optional: point to extracted stock vendor modules to run the 660-module KMI-5 gate
export VENDOR_RAMDISK_KO_DIR=/path/to/vendor_boot_modules
export VENDOR_DLKM_IMG=/path/to/vendor_dlkm.img

# Build stamped GKI 6.12 Image + 103 system_dlkm .ko modules and export
.repo/manifests/build_kernel.sh /path/to/pixelos/device/motorola/blanc-kernel
```

Expected KMI gate output:
```text
RESULT: modules=660 matched=31952 vendor_internal=4286 missing=0 crc_mismatch=0
PASS: 0 missing symbols, 0 CRC mismatches!
```

### Step 2: Sync & Build PixelOS 17.2 Partial A/B OTA

```bash
# 1. Sync PixelOS 17 QPR2 + moto-blanc-dev local manifest
mkdir -p pixelos && cd pixelos
repo init -u https://github.com/PixelOS-AOSP/android_manifest.git -b seventeen-qpr2 --git-lfs
curl -fsSL --create-dirs -o .repo/local_manifests/pixelos-17-qpr2.xml \
  https://raw.githubusercontent.com/moto-blanc-dev/local_manifests/main/pixelos-17-qpr2.xml
repo sync -c --no-clone-bundle --no-tags -j$(nproc)

# 2. Apply required source patches (frameworks/base multidisplay bootanim + headless OpenEUICC)
./device/motorola/blanc/patches/apply-patches.sh .

# 3. Enable CCACHE (keep these exact environment variables across incremental builds)
export USE_CCACHE=1
export CCACHE_EXEC=/usr/bin/ccache
export CCACHE_DIR="$PWD/../.ccache"
ccache -M 50G

# 4. Configure target and build images + Partial A/B OTA package
source build/envsetup.sh
lunch custom_blanc-cp4a-user
m bootimage recoveryimage systemimage systemextimage productimage system_dlkmimage vbmetasystemimage partialotapackage secilc avbtool

# 5. Run host SELinux pre-flash gate (System + Recovery against stock 202504 vendor/odm CILs)
./device/motorola/blanc/scripts/check_selinux.sh
```

Output artifacts in `out/target/product/blanc/`:
- `custom_blanc-partial-ota.zip` (Virtual A/B OTA package containing `boot`, `recovery`, `system`, `system_dlkm`, `system_ext`, `product`, `vbmeta_system`)
- `boot.img`, `recovery.img`, `vbmeta_system.img`, `system_dlkm.img`

### Upstream Hygiene Notes

- Do **not** commit or push directly inside `packages/apps/OpenEUICC` or `frameworks/base`; keep all changes exported as patches under `android_device_motorola_blanc/patches/`.
- Never commit private signing keys, build logs, or >100 MB binaries into git history.

---

<a id="中文"></a>

## 中文

本组织采用 **100% 可复现双 Manifest 架构**：
1. **内核 Manifest**（[`moto-blanc-dev/kernel_manifest`](https://github.com/moto-blanc-dev/kernel_manifest)）：使用 AOSP Kleaf/Bazel 从源码编译带签名 GKI `6.12` 内核（`KMI_GENERATION=5`），并通过全部 660 个原厂 `.ko` 模块的 ABI 门禁校验。
2. **ROM Local Manifest**（[`moto-blanc-dev/local_manifests`](https://github.com/moto-blanc-dev/local_manifests)）：拉取设备树、内核产物仓、通用 Vendor 仓与上游 `OpenEUICC`，输出 Virtual A/B Partial OTA 包（保留原厂 `vendor`/`odm`/`vendor_dlkm` 分区）。

> **为什么内核必须锁定 `KMI_GENERATION=5`？**
> Motorola Razr Fold (`blanc`) 原厂全部 660 个 `.ko`（`vendor_ramdisk` 333 + `vendor_dlkm` 327）启用了 `CONFIG_GENDWARFKSYMS=y` 并基于 `KMI_GENERATION=5` 编译。升级到 `KMI_GENERATION=6/7`（`android16-6.12-2025-12` 及以上）会产生 1,959 个唯一符号 / 16,451 处 CRC 失配；而锁定 `common-android16-6.12-2025-09` 可在保持 **0 缺失、0 CRC 失配** 的前提下获得 2026-12-14 的全部安全与稳定补丁（较原厂领先 191 个提交）。

### 环境要求

- Linux x86_64（推荐 Arch / Ubuntu 22.04+）
- CPU ≥ 16 核，内存 ≥ 32 GB（推荐 64 GB 或充足 swap）
- 磁盘可用空间：编译 ROM 约 300～350 GB（如同时从零编内核需额外约 40 GB）
- 已安装 `repo`、`git`、`git-lfs`、`python3`、`ccache`、`binutils` (`readelf`) 等标准 AOSP 编译依赖

### 第一步（可选）：从源码编译 GKI 6.12 内核

如果只需复现 ROM，可直接跳过本步（`local_manifests` 会自动拉取由本步编出的 [`android_device_motorola_blanc-kernel`](https://github.com/moto-blanc-dev/android_device_motorola_blanc-kernel)）。

```bash
mkdir -p blanc-kernel-src && cd blanc-kernel-src
repo init -u https://github.com/moto-blanc-dev/kernel_manifest -b android16-6.12-kmi5
repo sync -c --no-clone-bundle --no-tags -j$(nproc)

# （推荐）指定从实机解包的原厂模块路径，自动执行 660 模块 KMI-5 门禁
export VENDOR_RAMDISK_KO_DIR=/path/to/vendor_boot_modules
export VENDOR_DLKM_IMG=/path/to/vendor_dlkm.img

# 编译 GKI 6.12 Image + 103 个 system_dlkm .ko 并导出到内核产物仓
.repo/manifests/build_kernel.sh /path/to/pixelos/device/motorola/blanc-kernel
```

期望门禁输出：
```text
RESULT: modules=660 matched=31952 vendor_internal=4286 missing=0 crc_mismatch=0
PASS: 0 missing symbols, 0 CRC mismatches!
```

### 第二步：同步并编译 PixelOS 17.2 Partial A/B OTA 包

```bash
# 1. 同步 PixelOS 17 QPR2 主源码 + moto-blanc-dev local manifest
mkdir -p pixelos && cd pixelos
repo init -u https://github.com/PixelOS-AOSP/android_manifest.git -b seventeen-qpr2 --git-lfs
curl -fsSL --create-dirs -o .repo/local_manifests/pixelos-17-qpr2.xml \
  https://raw.githubusercontent.com/moto-blanc-dev/local_manifests/main/pixelos-17-qpr2.xml
repo sync -c --no-clone-bundle --no-tags -j$(nproc)

# 2. 应用所需源码补丁（frameworks/base 多屏开机动画 + packages/apps/OpenEUICC 隐藏桌面图标）
./device/motorola/blanc/patches/apply-patches.sh .

# 3. 启用 CCACHE（务必每次构建保持相同环境变量，避免 CC_WRAPPER 变化触发全量重编）
export USE_CCACHE=1
export CCACHE_EXEC=/usr/bin/ccache
export CCACHE_DIR="$PWD/../.ccache"
ccache -M 50G

# 4. 配置目标并编译镜像与 Partial A/B OTA 包
source build/envsetup.sh
lunch custom_blanc-cp4a-user
m bootimage recoveryimage systemimage systemextimage productimage system_dlkmimage vbmetasystemimage partialotapackage secilc avbtool

# 5. 执行刷前双 SELinux 门禁校验（System + Recovery 对抗原厂 202504 vendor/odm CIL）
./device/motorola/blanc/scripts/check_selinux.sh
```

输出产物位于 `out/target/product/blanc/`：
- `custom_blanc-partial-ota.zip`（包含 `boot`、`recovery`、`system`、`system_dlkm`、`system_ext`、`product`、`vbmeta_system` 7 个分区的 Virtual A/B OTA 包）
- `boot.img`、`recovery.img`、`vbmeta_system.img`、`system_dlkm.img`

### 上游规范提醒

- **不要**在 `packages/apps/OpenEUICC` 或 `frameworks/base` 内直接 commit / push，所有源码改动必须以补丁形式保存在 `android_device_motorola_blanc/patches/`。
- **切勿**将私有签名密钥、构建日志或超过 100 MB 的镜像提交进 Git 仓库。
