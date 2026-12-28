# 从零编译指南（内核 + PixelOS 17.2 ROM）— Motorola Razr Fold (`blanc`)

本组织采用 **100% 可复现双 Manifest 架构**：
1. **内核 Manifest**（[`moto-blanc-dev/kernel_manifest`](https://github.com/moto-blanc-dev/kernel_manifest)）：使用 AOSP Kleaf/Bazel 从源码编译带签名 GKI `6.12` 内核（`KMI_GENERATION=5`），并通过全部 660 个原厂 `.ko` 模块的 ABI 门禁校验。
2. **ROM Local Manifest**（[`moto-blanc-dev/local_manifests`](https://github.com/moto-blanc-dev/local_manifests)）：拉取设备树、内核产物仓、通用 Vendor 仓与上游 `OpenEUICC`，输出 Virtual A/B Partial OTA 包（保留原厂 `vendor`/`odm`/`vendor_dlkm` 分区）。

> **为什么内核必须锁定 `KMI_GENERATION=5`？**
> Motorola Razr Fold (`blanc`) 原厂全部 660 个 `.ko`（`vendor_ramdisk` 333 + `vendor_dlkm` 327）启用了 `CONFIG_GENDWARFKSYMS=y` 并基于 `KMI_GENERATION=5` 编译。升级到 `KMI_GENERATION=6/7`（`android16-6.12-2025-12` 及以上）会产生 1,959 个唯一符号 / 16,451 处 CRC 失配；而锁定 `common-android16-6.12-2025-09` 可在保持 **0 缺失、0 CRC 失配** 的前提下获得 2026-12-14 的全部安全与稳定补丁（较原厂领先 191 个提交）。

---

## 环境要求

- Linux x86_64（推荐 Arch / Ubuntu 22.04+）
- CPU ≥ 16 核，内存 ≥ 32 GB（推荐 64 GB 或充足 swap）
- 磁盘可用空间：
  - 编译 ROM：约 **300 ～ 350 GB**
  - 同时从零编译内核：额外约 **40 GB**
- 已安装 `repo`、`git`、`git-lfs`、`python3`、`ccache`、`openssl`、`binutils` (`readelf`) 等标准 AOSP 编译依赖

---

## 第一步（可选）：从源码编译 GKI 6.12 内核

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

---

## 第二步：配置 AVB 签名密钥（可选，启用 `avb_custom_key`）

默认未配置私有密钥时，`BoardConfig.mk` 会回退到 AOSP 测试密钥 `external/avb/test/data/testkey_rsa4096.pem`。若要使用自定义 RSA-4096 AVB 密钥：

```bash
# 在源码仓库之外生成私有密钥（切勿提交到任何 Git 仓库！）
mkdir -p ~/.keys/blanc-avb && chmod 700 ~/.keys/blanc-avb
openssl genrsa -out ~/.keys/blanc-avb/avb_blanc_rsa4096.pem 4096
chmod 600 ~/.keys/blanc-avb/avb_blanc_rsa4096.pem

# 提取 1032 字节公钥（用于 fastboot flash avb_custom_key avb_pkmd.bin）
out/host/linux-x86/bin/avbtool extract_public_key \
  --key ~/.keys/blanc-avb/avb_blanc_rsa4096.pem \
  --output ~/.keys/blanc-avb/avb_pkmd.bin

# 链接到 vendor/blanc-signing（或编译时导出 BLANC_AVB_KEY_PATH）
ln -s ~/.keys/blanc-avb /path/to/pixelos/vendor/blanc-signing
```

---

## 第三步：同步并编译 PixelOS 17.2 Partial A/B OTA 包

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

---

## 第四步（可选）：构建完整 AVB (`flags=0`) `vbmeta.img`

由于 `blanc` 保留原厂 `dtbo`、`init_boot`、`pvmfw`、`vendor_boot`、`odm`、`vendor`、`vendor_dlkm` 分区，且实机 ABL 无法通过 `--chain_partition` 打开 `super` 内的逻辑分区 `system_dlkm`，完整 AVB (`flags=0`, `dm-verity` Enforcing) 必须使用与原厂 1:1 一致的 **embedded 模式** 合并本机原厂分区描述符与自编分区描述符：

```bash
python3 device/motorola/blanc/scripts/build_full_avb_vbmeta.py \
  --mode embedded \
  --flags 0 \
  --stock-vbmeta /path/to/stock_slot_vbmeta.img \
  --key vendor/blanc-signing/avb_blanc_rsa4096.pem \
  --boot out/target/product/blanc/boot.img \
  --recovery out/target/product/blanc/recovery.img \
  --system-dlkm out/target/product/blanc/system_dlkm.img \
  --output out/target/product/blanc/vbmeta_full_embedded.img
```

> 若实机原厂经过多次 OTA 导致 `stock_vbmeta` 与当前槽位不一致，可改用多个 `--stock-image` 参数直接传入从设备当前活跃槽位提取的原厂分区镜像/AVB footer。

---

## 上游规范提醒

- **不要**在 `packages/apps/OpenEUICC` 或 `frameworks/base` 内直接 commit / push，所有源码改动必须以补丁形式保存在 `android_device_motorola_blanc/patches/`。
- **切勿**将私有 AVB 密钥（`avb_blanc_rsa4096.pem`）、构建日志或超过 100 MB 的镜像提交进 Git 仓库。
