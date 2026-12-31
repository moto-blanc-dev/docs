# Mainline Arch Linux Build Guide — Motorola Razr Fold (`blanc`)

[English](#english) | [中文](#中文)

---

<a id="english"></a>

## English

Every component of the Motorola Razr Fold (`blanc`) mainline Arch Linux release is open-source under [`moto-blanc-dev`](https://github.com/moto-blanc-dev) and reproducible on an `x86_64` Linux host **without QEMU**.

> Looking to bring up **Robot Shell** on a different ARM64 device? See the end-to-end [Porting Robot Shell to a New Device Guide](porting.md).

### 1. Mainline Linux 7.4 Kernel (`7.4.0-moto-blanc`)

Repository: [`moto-blanc-dev/linux-moto-blanc`](https://github.com/moto-blanc-dev/linux-moto-blanc) (branch `blanc-7.4`, tag `v7.4.0-moto-blanc`)

```bash
git clone -b blanc-7.4 https://github.com/moto-blanc-dev/linux-moto-blanc.git
cd linux-moto-blanc
make O=out ARCH=arm64 LLVM=1 LOCALVERSION="" moto_blanc_defconfig
make O=out ARCH=arm64 LLVM=1 LOCALVERSION="" -j$(nproc) \
  qcom/alor-motorola-blanc.dtb Image modules
cat out/include/config/kernel.release   # -> 7.4.0-moto-blanc
```

### 2. EDK2 UEFI Bootloader (`boot_edk2.img`)

Repository: [`moto-blanc-dev/Mu-Silicium`](https://github.com/moto-blanc-dev/Mu-Silicium) (branch `blanc`, tag `v1.0.0`)

Includes `SuperLpDiskDxe` for dynamic `super` logical partition block I/O, 270° rotated GOP/console, and Renegade Project SVG splash logo. See `PORTING_NOTES.md` inside the repository for build commands.

### 3. Unified Arch Linux `aarch64` PKGBUILDs (Cross-Compiled on `x86_64`)

Repository: [`moto-blanc-dev/pkgbuilds`](https://github.com/moto-blanc-dev/pkgbuilds) (tag `v1.0.0`)

Packages all device-specific configs (`moto-blanc-config`, `alsa-ucm-conf-moto-blanc`, `moto-blanc-fold-switch`), patched upstream packages (`hexagonrpc-moto-blanc`, `libfprint-moto-blanc`), generic suffixed packages (`mesa-adreno8`, `modemmanager-qmap`), self-developed components (`robot-shell`, `moto-blanc-installer`), and `linux-moto-blanc`. Upstream patches are stored alongside their PKGBUILDs.

```bash
git clone https://github.com/moto-blanc-dev/pkgbuilds.git
cd pkgbuilds
# Build all packages natively on x86_64 against an aarch64 Arch Linux Ports sysroot
./cross/build-all.sh /path/to/sysroot-aarch64 ./out-aarch64
```

### 4. LineageOS 23.2 `user` Images (Vanilla & GApps) for Robot Shell

Patch & Manifest Repository: [`moto-blanc-dev/lineage-23.2-moto-blanc-patches`](https://github.com/moto-blanc-dev/lineage-23.2-moto-blanc-patches)

Standalone Android App Repositories (pulled automatically by `local_manifests/03-moto-blanc-apps.xml`):
- [`moto-blanc-dev/android_packages_apps_LinuxHost`](https://github.com/moto-blanc-dev/android_packages_apps_LinuxHost)
- [`moto-blanc-dev/android_packages_apps_LinuxServices`](https://github.com/moto-blanc-dev/android_packages_apps_LinuxServices)
- [`moto-blanc-dev/android_packages_apps_ArchPackages`](https://github.com/moto-blanc-dev/android_packages_apps_ArchPackages)
- [`moto-blanc-dev/android_packages_apps_LinuxPolkitAgent`](https://github.com/moto-blanc-dev/android_packages_apps_LinuxPolkitAgent)

Follow the README inside `lineage-23.2-moto-blanc-patches` to sync LineageOS 23.2, apply the patch series across 13 repositories via `scripts/apply-patches.sh`, and build both `vanilla` and `gapps` (`NikGapps Stock`) `user` variants with `ccache`:

```bash
./scripts/build-lineage.sh --variant vanilla --ccache-dir /mnt/ccache
./scripts/build-lineage.sh --variant gapps --gapps-zip /path/to/NikGapps-stock-arm64-16-20260222-signed.zip --ccache-dir /mnt/ccache
```

### 5. Read-Only EROFS Installer, ESP & Sparse `super` Image

Repository: [`moto-blanc-dev/moto-blanc-installer`](https://github.com/moto-blanc-dev/moto-blanc-installer)

```bash
git clone https://github.com/moto-blanc-dev/moto-blanc-installer.git
sudo ./moto-blanc-installer/tools/build-installer-images.sh \
  --local-repo /path/to/out-aarch64 \
  --kernel-out /path/to/linux-moto-blanc/out \
  --sysroot    /path/to/sysroot-aarch64 \
  --work-dir   /tmp/blanc-installer-work \
  --out-dir    ./flasher-out
```

This produces `super-moto-blanc-installer.simg` containing:
- `esp` (512 MiB FAT32): `systemd-boot` + lowest-priority `/EFI/Linux/zzz-moto-blanc-installer.efi`
- `installer` (read-only zstd-compressed EROFS): minimal touch QML installer rootfs booted via our static C `blanc-installer-init` initramfs (`overlayfs` + `tmpfs`).

---

<a id="中文"></a>

## 中文

Motorola Razr Fold (`blanc`) 主线 Arch Linux 项目的全部组件均已开源在 [`moto-blanc-dev`](https://github.com/moto-blanc-dev) 组织下，支持在 `x86_64` Linux 主机上**无需 QEMU** 全量交叉复现编译。

> 如需将 **Robot Shell** 移植到其他 ARM64 设备，请查阅完整移植教程：[将 Robot Shell 移植到新设备的完整指南](porting.md)。

### 1. 主线 Linux 7.4 内核（`7.4.0-moto-blanc`）

仓库：[`moto-blanc-dev/linux-moto-blanc`](https://github.com/moto-blanc-dev/linux-moto-blanc)（分支 `blanc-7.4`，标签 `v7.4.0-moto-blanc`）

```bash
git clone -b blanc-7.4 https://github.com/moto-blanc-dev/linux-moto-blanc.git
cd linux-moto-blanc
make O=out ARCH=arm64 LLVM=1 LOCALVERSION="" moto_blanc_defconfig
make O=out ARCH=arm64 LLVM=1 LOCALVERSION="" -j$(nproc) \
  qcom/alor-motorola-blanc.dtb Image modules
cat out/include/config/kernel.release   # 输出 7.4.0-moto-blanc
```

### 2. EDK2 UEFI 引导器（`boot_edk2.img`）

仓库：[`moto-blanc-dev/Mu-Silicium`](https://github.com/moto-blanc-dev/Mu-Silicium)（分支 `blanc`，标签 `v1.0.0`）

内置支持 Android 动态 `super` 分区的 `SuperLpDiskDxe`、270° 旋转 GOP/控制台以及 Renegade Project 启动徽标，详细编译方式见仓库内 `PORTING_NOTES.md`。

### 3. 统一 Arch Linux `aarch64` PKGBUILDs（`x86_64` 交叉编译）

仓库：[`moto-blanc-dev/pkgbuilds`](https://github.com/moto-blanc-dev/pkgbuilds)（标签 `v1.0.0`）

统一收录所有设备专属包、打补丁的上游包（补丁文件随 PKGBUILD 一同保存）、带后缀的通用修改包（`mesa-adreno8`、`modemmanager-qmap`）、自研组件（`robot-shell`、`moto-blanc-installer`）与内核包：

```bash
git clone https://github.com/moto-blanc-dev/pkgbuilds.git
cd pkgbuilds
./cross/build-all.sh /path/to/sysroot-aarch64 ./out-aarch64
```

### 4. Robot Shell 专用 LineageOS 23.2 `user` 镜像（标准版 & GApps 版）

补丁与 Manifest 仓库：[`moto-blanc-dev/lineage-23.2-moto-blanc-patches`](https://github.com/moto-blanc-dev/lineage-23.2-moto-blanc-patches)

4 个独立全新开发的 Android App 仓库（由 `local_manifests/03-moto-blanc-apps.xml` 自动拉取）：
- [`moto-blanc-dev/android_packages_apps_LinuxHost`](https://github.com/moto-blanc-dev/android_packages_apps_LinuxHost)
- [`moto-blanc-dev/android_packages_apps_LinuxServices`](https://github.com/moto-blanc-dev/android_packages_apps_LinuxServices)
- [`moto-blanc-dev/android_packages_apps_ArchPackages`](https://github.com/moto-blanc-dev/android_packages_apps_ArchPackages)
- [`moto-blanc-dev/android_packages_apps_LinuxPolkitAgent`](https://github.com/moto-blanc-dev/android_packages_apps_LinuxPolkitAgent)

按照 `lineage-23.2-moto-blanc-patches` 中的说明同步 LineageOS 23.2，运行 `scripts/apply-patches.sh` 应用全部 13 个仓库的补丁集，并启用 `ccache` 分别编译标准版与 GApps Stock 版：

```bash
./scripts/build-lineage.sh --variant vanilla --ccache-dir /mnt/ccache
./scripts/build-lineage.sh --variant gapps --gapps-zip /path/to/NikGapps-stock-arm64-16-20260222-signed.zip --ccache-dir /mnt/ccache
```

### 5. 只读 EROFS 安装器、ESP 与稀疏 `super` 镜像

仓库：[`moto-blanc-dev/moto-blanc-installer`](https://github.com/moto-blanc-dev/moto-blanc-installer)

```bash
git clone https://github.com/moto-blanc-dev/moto-blanc-installer.git
sudo ./moto-blanc-installer/tools/build-installer-images.sh \
  --local-repo /path/to/out-aarch64 \
  --kernel-out /path/to/linux-moto-blanc/out \
  --sysroot    /path/to/sysroot-aarch64 \
  --work-dir   /tmp/blanc-installer-work \
  --out-dir    ./flasher-out
```

脚本会在零 QEMU 环境下生成包含 `esp`（512 MiB FAT32 + `systemd-boot` + 最低优先级安装器 UKI）与只读 `installer`（zstd 压缩 EROFS）逻辑分区的 `super-moto-blanc-installer.simg`。
