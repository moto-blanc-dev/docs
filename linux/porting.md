# Porting Robot Shell to a New Device — Complete Guide

[English](#english) | [中文](#中文)

---

<a id="english"></a>

## English

This guide documents the complete end-to-end engineering workflow for porting **Mainline Arch Linux + Robot Shell** (EDK2 UEFI → Mainline Linux → Arch Linux `aarch64` → `robot-wm` + `robot-linux-bridge` → Source-Built LineageOS 23.2 Waydroid + Native Linux Apps → Touch EROFS Installer) to a new ARM64 device, using **Motorola Razr Fold (`blanc` / SM8845)** under [`moto-blanc-dev`](https://github.com/moto-blanc-dev) as the reference implementation.

Both **single-screen phones/tablets** and **foldable dual-screen devices** are covered. Where a step differs between Qualcomm (`Mu-Silicium` / Adreno / QRTR) and other ARM64 SoCs (e.g., MediaTek / Exynos / Rockchip / Mali), the adaptation points are explicitly called out.

---

### Architecture Overview & Reuse Matrix

```text
Stock Bootloader (XBL / ABL)
  └── EDK2 UEFI (Mu-Silicium + SuperLpDiskDxe)               [boot_<slot>]
        └── systemd-boot (super:esp FAT32, 512 MiB)
              ├── /EFI/Linux/arch-linux-<dev>.efi  (Main UKI)
              └── /EFI/Linux/zzz-<dev>-installer.efi (EROFS Live Installer)
                    └── Mainline Linux (EFI_STUB, DRM/KMS, Binder, ConfigFS)
                          └── Arch Linux Ports (aarch64) on userdata (ext4)
                                ├── Hardware daemons (fw-mount, UCM2, PipeWire,
                                │   NetworkManager, ModemManager, 81voltd, fprintd)
                                └── Robot Shell (greetd -> robot-shell-session)
                                      ├── robot-wm (wlroots 0.20, scale=1.0, DRM/KMS)
                                      ├── robot-linux-compositor (headless Wayland/XWayland)
                                      ├── robot-linux-bridge (auth/sys/hal/camera sockets)
                                      ├── robot-bt-hci (HCI_CHANNEL_USER proxy)
                                      ├── robot-usb-mgr (ConfigFS gadget + OTG storage)
                                      ├── robot-fcitx-ime (Fcitx5/LibIME Pinyin daemon)
                                      └── Waydroid LXC (LineageOS 23.2 user + 4 Linux Apps)
```

| Layer | Reference Repository | Portability | What Must Change for a New Device |
| --- | --- | --- | --- |
| **EDK2 UEFI** | [`Mu-Silicium`](https://github.com/moto-blanc-dev/Mu-Silicium) | Device port | SoC/Device package, `MemoryMapLib`, `SimpleFbDxe` geometry/rotation, stock DXE blobs/patches, `boot_image` header; **`SuperLpDiskDxe` is directly reusable** |
| **Mainline Kernel** | [`linux-moto-blanc`](https://github.com/moto-blanc-dev/linux-moto-blanc) | Device port | Board DTS & hardware drivers; **Waydroid/EFI/Robot Shell defconfig checklist is reusable** |
| **Hardware Config** | [`moto-blanc-config`](https://github.com/moto-blanc-dev/moto-blanc-config) | Device port | Firmware partition mount script, ALSA UCM2, camera IPA YAML, udev rules, kernel cmdline |
| **Cross-Compile PKGBUILDs** | [`pkgbuilds`](https://github.com/moto-blanc-dev/pkgbuilds) | Mostly reusable | Add kernel/config/GPU/fingerprint packages; **`cross/gen-cross-env.sh` + `build-all.sh` zero-QEMU toolchain is reusable** |
| **Robot Shell Host** | [`robot-shell`](https://github.com/moto-blanc-dev/robot-shell) | Mostly reusable | Update display/cutout/backlight/touch/fold profiles in `robot-wm`, LED/gadget paths in `bridge`, and `waydroid-<dev>.prop`; **`robot-linux-compositor`, `bt-hci`, `fcitx-ime` are reusable** |
| **LineageOS 23.2 Patches** | [`lineage-23.2-moto-blanc-patches`](https://github.com/moto-blanc-dev/lineage-23.2-moto-blanc-patches) | Mostly reusable | Customize `device/waydroid/waydroid` (identity, overlays, GPU), `hwcomposer` display specs, and GPU/Codec2 if different; **Wi-Fi, Connectivity, LatinIME, Launcher3, most of `frameworks/base`, and bridge AIDL HALs are reusable** |
| **4 Android System Apps** | `android_packages_apps_{LinuxHost,LinuxServices,ArchPackages,LinuxPolkitAgent}` | **100% reusable** | Pull directly via `local_manifests` with zero code changes |
| **EROFS Installer** | [`moto-blanc-installer`](https://github.com/moto-blanc-dev/moto-blanc-installer) | Mostly reusable | Update `super` byte size, DTB path, package list, `manifest.json`, and `vbmeta` rollback matrix |

---

### Stage 0: Prerequisites & Stock Hardware Dump

Before writing any code, collect a complete hardware snapshot from the target device (with bootloader unlocked and root/recovery/stock firmware package available):

1. **Stock Firmware & Partition Metadata**:
   - Record exact `super` partition byte size (`fastboot getvar partition-size:super` or `lpdump` on stock `super.img`).
   - Record full GPT table (`sgdisk --print /dev/block/sda..sdg`) and UFS/eMMC logical block size (modern UFS uses **4096 B** sectors — critical for `SuperLpDiskDxe` and FAT32 loop mounting).
   - Inspect stock `boot.img` header version (`unpack_bootimg --boot_img boot.img`), kernel compression, page size, and whether `fastboot boot` is supported or disabled by OEM ABL.
   - Audit stock `vbmeta.img` AVB `rollback_index` across regional ROM releases (`avbtool info_image --image vbmeta.img`).
   - Extract stock `xbl_config.elf`, `xbl.elf` / `uefi.elf`, `abl.elf` (for EDK2 memory map and DXE blobs), plus firmware partitions (`modem`, `bluetooth`, `dsp`, `persist`).
2. **Live Stock Kernel Dump**:
   - Live device tree: `/sys/firmware/fdt` → decompile with `dtc -I dtb -O dts -o live.dts live.dtb`
   - Memory & I/O map: `/proc/iomem`, `/proc/cmdline`, `/proc/bootconfig`, `/proc/interrupts`, `/proc/cpuinfo`, `dmesg`
   - Exact framebuffer physical address (`simple-framebuffer` / `cont_splash_mem`), width, height, stride, bpp, and physical rotation
   - Exact panel resolutions, refresh rates, physical dimensions (`mm`), DPI, camera cutout coordinates (`x, y, w, h` in pixels), and fingerprint sensor position
   - Stock Android build identity (`ro.build.fingerprint`, `ro.build.description`, `ro.product.*`, `ro.com.google.clientidbase`) for LineageOS certification/GApps compatibility

---

### Stage 1: EDK2 UEFI Bootloader Porting (`Mu-Silicium`)

> If your target device does not use Qualcomm XBL/ABL (e.g., Rockchip/Allwinner/MediaTek with upstream U-Boot + EFI boot), you may use **U-Boot with `CONFIG_EFI_LOADER`** instead of EDK2 and jump directly to Stage 2 once `systemd-boot` loads a mainline Linux EFI stub.

For Qualcomm Snapdragon Android devices, Robot Shell uses **Project Silicium ([`Mu-Silicium`](https://github.com/moto-blanc-dev/Mu-Silicium))** so the mainline Linux kernel boots cleanly via standard `EFI_STUB` + `systemd-boot` without fighting OEM Android bootloaders.

#### 1.1 Create SoC & Device Packages

Reference: `Platforms/Motorola/blancPkg/` and `Resources/Configs/blanc.toml` in [`moto-blanc-dev/Mu-Silicium`](https://github.com/moto-blanc-dev/Mu-Silicium).

1. Check whether `Silicon/Qualcomm/<SoC>Pkg` already exists in upstream `Mu-Silicium`. If not, create it by porting the closest Snapdragon generation's `<SoC>Pkg.dsc.inc` and PCDs.
2. Create `Platforms/<Vendor>/<device>Pkg/` containing:
   - `<device>.dec`, `<device>.dsc`, `<device>.fdf`, `DeviceBuild.py`
   - `Include/{APRIORI.inc,DXE.inc,RAW.inc,Extra.fdf.inc}`
   - `Library/MemoryMapLib/MemoryMapLib.c` and `Library/ConfigurationMapLib/ConfigurationMapLib.c`
   - `Drivers/SimpleFbDxe/`, `Drivers/GraphicsConsoleDxe/`, `Library/FrameBufferSerialPortLib/`
   - `Drivers/SuperLpDiskDxe/` (copy directly from `blancPkg/Drivers/SuperLpDiskDxe/`)
   - `FdtBlob/<soc>-<vendor>-<device>.dtb` and `Resources/BootLogo.bmp`
3. Create `Resources/Configs/<device>.toml` matching the stock `boot.img` format:
   ```toml
   [boot_shim]
   requires_kernel_header = true
   zero_text_offset       = true

   [uefi_fd]
   base = 0xA7100000   # Replace with free RAM region from stock xbl_config / memory map
   size = 0x300000     # 3 MiB FD

   [boot_image_kernel]
   kernel_compression = "none"
   append_dtb         = false

   [boot_image]
   header_version    = 4      # Match stock boot.img (v2 / v3 / v4)
   use_empty_ramdisk = true
   ```

#### 1.2 Extract Stock UEFI DXE Binaries & Build Exact `MemoryMapLib.c`

1. Extract XBL/UEFI FV modules from the device's stock `xbl.elf` / `uefi.elf` into `Binaries/<device>/` (using `UEFIExtract` / `edk2-porting` extractors) and populate `Include/{APRIORI.inc,DXE.inc,RAW.inc}`.
2. Build `Library/MemoryMapLib/MemoryMapLib.c` by **cross-checking both** stock `xbl_config.elf` (`uefiplat.cfg` / memory map DTB) **and** every `reserved-memory` / `no-map` region in `live.dts` (TZ, Gunyah hypervisor, PIL/ADSP/MPSS/CDSP, `DBI_Dump`, `ramoops`, `cont_splash`):
   - **Zero-overlap rule**: `UEFI_FD`, `PcdCPUCoresStackBase`, and `DXE_Heap` must never overlap any `no-map` or hypervisor-protected region.
   - **`NoHob` trap**: Never leave TZ/hypervisor holes such as `DBI_Dump` marked `NoHob` if `RamManagerDxe` fills gaps — mark them `AddMem, MEM_RES, UNCACHEABLE, Reserv, UNCACHED_UNBUFFERED_XN` so UEFI never hands protected RAM to Linux as `EfiConventionalMemory`.

#### 1.3 Display Framebuffer, Rotation & Boot Logo

1. Set `PcdFrameBufferWidth`, `PcdFrameBufferHeight`, and `PcdFrameBufferColorDepth` in `<device>.dsc` to match the hardware continuous-splash framebuffer initialized by XBL/ABL (typically `32` bpp `BGRX`).
2. If the display panel is mounted rotated (e.g., `blanc` inner 8.09" panel has physical framebuffer `2484×2232` rotated 270° CCW), apply the rotation transform in `SimpleFbDxe` and `FrameBufferSerialPortLib` so GOP exposes upright portrait pixels (`2232×2484`) to `systemd-boot`. For standard portrait panels, use identity mapping.
3. Scale bitmap console glyphs (`2x` or `3x` in `GraphicsConsoleDxe` and `FrameBufferSerialPortLib`) so `systemd-boot` menus and DEBUG logs are readable on high-DPI mobile screens.
4. Render a 24-bpp `Resources/BootLogo.bmp` matching the screen aspect ratio.

#### 1.4 Integrate `SuperLpDiskDxe` (Android Dynamic `super` ESP Support)

Most modern Android devices lock or verify the physical UFS GPT partition table. Copying `blancPkg/Drivers/SuperLpDiskDxe/` unchanged into `<device>Pkg/Drivers/SuperLpDiskDxe/` and adding it to `<device>.dsc` and `<device>.fdf` allows EDK2 to:
- Scan physical UFS/eMMC block devices for the GPT partition named `super`.
- Parse AOSP `liblp` v10.0 / v10.2 metadata with FIPS 180-4 SHA-256 verification.
- Expose logical partitions (specifically `esp`) as 512 B-sector `EFI_BLOCK_IO_PROTOCOL` child handles so `FatDxe` and `systemd-boot` boot directly from `super:esp`.

#### 1.5 Post-`ExitBootServices` Stock DXE Bring-up & Debugging

Because EDK2 executes from Android `boot` **after** OEM ABL has already called `ExitBootServices()`, expect these recurring Qualcomm bring-up fixes (keep unmodified backups as `*.orig`):

- **Enable compact exception output in `DEBUG` builds**: Add a single-line `FAULT <module>+0x<off> LR=... ESR=... FAR=...` summary in `CpuExceptionHandlerLib.c` so on-screen framebuffer logs immediately reveal the crashing DXE and exact offset.
- **Remove non-applicable DXEs** from `APRIORI.inc` / `DXE.inc` (e.g., `SdccDxe.inf` on phones without microSD; factory `CalibrationDxe.inf` that dereferences missing SLT keys). Add missing OEM dependency DXEs if `PmicDxe` / `UFSDxe` stalls in `DEPEX`.
- **TZ-locked SPMI writes in `PmicDxe`**: If `PmicDxe` faults on a `FAR` in SPMI address space during init or `ExitBootServices` cleanup, NOP or `ret`-patch the offending TZ-locked write.
- **UFS cold re-init in `UFSDxe`**: ABL shuts down the UFS host controller before jumping to the kernel. If `UFSDxe` fails with link/gear errors (`skip_init` set), patch the `plat_cfg.skip_init` branch so `UFSDxe` runs full UFS PHY calibration, `DME_LINKSTARTUP`, and `fDeviceInit`.
- **`ExitBootServices` storage writes**: Patch out any OEM DXE (such as `MotUtagsDxe`) that tries to write to UFS *after* `UFSDxe` has already torn down UFS during `ExitBootServices`.

#### 1.6 Build & Verify EDK2

```bash
cd Mu-Silicium
python3 -m venv .venv && source .venv/bin/activate
pip install -r pip-requirements.txt
export CLANGPDB_AARCH64_PREFIX=aarch64-linux-gnu-

# Build DEBUG first for on-screen bring-up logs, then RELEASE for daily use
python3 build_uefi.py -d <device> -r DEBUG
python3 build_uefi.py -d <device> -r RELEASE
```

Flash `Mu-<device>.img` to the inactive or test boot slot (never overwrite both A/B boot slots at once; keep the other slot as a working stock recovery fallback):
```bash
fastboot flash boot_a Mu-<device>.img
fastboot set_active a
fastboot reboot
```
**Stage 1 Gate**: Device displays the boot logo, `SuperLpDiskDxe` detects `super:esp`, and `systemd-boot` menu appears and responds to Volume Up/Down/Power keys.

---

### Stage 2: Mainline Linux Kernel Porting

#### 2.1 Base Tree & Device Tree Authoring

1. Clone the latest `linux-next` or mainline Linux tree (e.g., `linux-7.4` as in [`moto-blanc-dev/linux-moto-blanc`](https://github.com/moto-blanc-dev/linux-moto-blanc)).
2. Check existing upstream SoC `.dtsi` under `arch/arm64/boot/dts/<vendor>/`. If the SoC is brand new, add core SoC drivers first (`clk`, `pinctrl`, `interconnect`, `rpmh`/`soc`, `remoteproc`, `smmu`).
3. Create `arch/arm64/boot/dts/<vendor>/<soc>-<vendor>-<device>.dts` using your Stage 0 decompiled `live.dts` as hardware truth (memory map, `reserved-memory`, regulators, GPIOs, I2C/SPI buses, DSI lanes/timings, touch IC, audio codecs, cameras, USB-C TCPM/PHY, Hall sensor).

#### 2.2 Recommended Bottom-Up Hardware Bring-Up Order

Bring up subsystems strictly in dependency order so you always have a working debug path:

1. **Early Boot & Crash Visibility**: `EFI_STUB`, `earlycon` (UART if accessible), continuous-splash `simple-framebuffer` (`DRM_SIMPLEDRM`), and `pstore`/`ramoops` (so panics survive reboot into recovery/Linux).
2. **Storage**: UFS (`SCSI_UFS_QCOM`) or eMMC/NVMe + `DM_LINEAR` + `EROFS` + `OVERLAY_FS` so the kernel mounts `userdata` and `super` logical partitions.
3. **USB-C DRD & RNDIS SSH**: `dwc3` + USB PHY + `USB_CONFIGFS_RNDIS` — gives an instant `172.16.42.1` SSH shell over USB-C for all remaining bring-up work.
4. **Core SoC & Power**: Clocks, regulators, pinctrl, interconnect, `remoteproc` (ADSP/CDSP/MPSS), `QRTR`, battery/fuel-gauge (`power_supply`), thermal zones, and `s2idle` suspend.
5. **Display & Touch**:
   - MIPI DSI panel driver(s) (with DSC parameters if compressed, accurate physical dimensions `width-mm`/`height-mm`, panel orientation property, and `/sys/class/backlight/*` control).
   - Touchscreen driver(s). **Foldable tip**: wire `drm_panel_follower` so disabling an inactive OLED panel automatically suspends its touch controller and prevents ghost touches or power drain.
   - Hardware keys (`gpio-keys`: `KEY_POWER`, `KEY_VOLUMEUP`, `KEY_VOLUMEDOWN`) and Hall sensor(s) (`SW_LID` / `SW_MACHINE_COVER`) for foldables.
6. **GPU**: Mainline DRM driver (`DRM_MSM` for Adreno, `DRM_PANTHOR`/`DRM_PANFROST` for Mali, etc.) + `DMABUF_HEAPS_SYSTEM`.
7. **Connectivity & Peripherals**:
   - Wi-Fi & Bluetooth (`ath12k` / `hci_qca` / `brcmfmac` / `mt7921`, etc.)
   - Audio (Qualcomm AudioReach ASoC / SOF / ALSA)
   - Cellular modem (Qualcomm IPA + QRTR/QMI + WWAN, or MHI/USB WWAN)
   - Sensors (Qualcomm Hexagon FastRPC SSC ADSP or I2C/SPI IIO sensors)
   - Cameras (Qualcomm CAMSS / V4L2 ISP + I2C camera sensor drivers + LED flash)
   - Hardware video codec (Qualcomm Iris / Venus V4L2 M2M, or SoC-equivalent stateful/stateless V4L2 M2M)
   - Haptics (`INPUT_FF_MEMLESS` / `EV_FF`), NFC (`/dev/st21nfc` or `/dev/nxp-nci`), Fingerprint driver (SPI/misc/QTEE)

#### 2.3 Mandatory Kernel `defconfig` Checklist (Arch + UEFI + Waydroid + Robot Shell)

Every Robot Shell device **must** enable the following kernel options in `arch/arm64/configs/<vendor>_<device>_defconfig`:

```kconfig
# --- UEFI Boot & Early Framebuffer ---
CONFIG_EFI=y
CONFIG_EFI_STUB=y
CONFIG_EFIVAR_FS=y
CONFIG_DMI=y
CONFIG_DRM_SIMPLEDRM=y
CONFIG_RTC_DRV_EFI=y

# --- Storage, Dynamic super, EROFS Installer & Containers ---
CONFIG_BLK_DEV_DM=y
CONFIG_DM_LINEAR=y
CONFIG_FUSE_FS=y
CONFIG_OVERLAY_FS=y
CONFIG_EROFS_FS=y
CONFIG_EROFS_FS_ZIP_DEFLATE=y
CONFIG_EROFS_FS_ZIP_ZSTD=y
CONFIG_VFAT_FS=y
CONFIG_EXT4_FS=y
CONFIG_EXFAT_FS=m
CONFIG_NTFS3_FS=m
CONFIG_ZRAM=y

# --- Android / Waydroid Binder IPC ---
# Linux 7.4+ (upstream Rust Binder replaces C binder; includes built-in binderfs):
CONFIG_RUST=y
CONFIG_ANDROID_BINDER_IPC_RUST=y
CONFIG_ANDROID_BINDER_DEVICES="binder,hwbinder,vndbinder"
# (On older mainline kernels < 7.4 using C binder, set instead:
#  CONFIG_ANDROID_BINDER_IPC=y and CONFIG_ANDROID_BINDERFS=y)

# --- Android Memory, PSI, DMA-BUF & LXC Cgroups/Namespaces ---
CONFIG_PSI=y
CONFIG_MEMFD_CREATE=y
CONFIG_DMABUF_HEAPS=y
CONFIG_DMABUF_HEAPS_SYSTEM=y
CONFIG_NAMESPACES=y
CONFIG_UTS_NS=y
CONFIG_IPC_NS=y
CONFIG_PID_NS=y
CONFIG_NET_NS=y
CONFIG_USER_NS=y
CONFIG_CGROUPS=y
CONFIG_CGROUP_PIDS=y
CONFIG_CGROUP_FREEZER=y
CONFIG_CGROUP_DEVICE=y
CONFIG_CGROUP_CPUACCT=y
CONFIG_CGROUP_PERF=y
CONFIG_CGROUP_BPF=y

# --- Waydroid LXC Bridge, Cellular rmnet0 veth & USB Tethering NAT ---
CONFIG_BRIDGE=m
CONFIG_VETH=m
CONFIG_NETFILTER=y
CONFIG_NF_TABLES=y
CONFIG_NFT_NAT=m
CONFIG_NFT_MASQ=m
CONFIG_NFT_CT=m

# --- Shared USB Composite Gadget (RNDIS + ACM + ADB/MTP/PTP FunctionFS) ---
CONFIG_USB_GADGET=y
CONFIG_USB_CONFIGFS=y
CONFIG_USB_CONFIGFS_SERIAL=y
CONFIG_USB_CONFIGFS_ACM=y
CONFIG_USB_CONFIGFS_NCM=y
CONFIG_USB_CONFIGFS_RNDIS=y
CONFIG_USB_CONFIGFS_MASS_STORAGE=y
CONFIG_USB_CONFIGFS_F_FS=y

# --- Hardware Bridges (Haptics, V4L2, Qualcomm QRTR if applicable) ---
CONFIG_INPUT_FF_MEMLESS=y
CONFIG_V4L2_MEM2MEM_DEV=y
CONFIG_QRTR=y
CONFIG_QRTR_SMD=y
CONFIG_QRTR_TUN=y
```

#### 2.4 Build Kernel & Verify Release String

```bash
make O=out ARCH=arm64 LLVM=1 LOCALVERSION="" <vendor>_<device>_defconfig
make O=out ARCH=arm64 LLVM=1 LOCALVERSION="" -j$(nproc) \
  <vendor>/<soc>-<vendor>-<device>.dtb Image modules
cat out/include/config/kernel.release
```

Recommended kernel command line (`/etc/kernel/cmdline`):
```text
efi=noruntime acpi=off root=LABEL=archlinux rw systemd.gpt_auto=0 quiet loglevel=3 vt.global_cursor_default=0 msm.fbdev=0 drm_kms_helper.fbdev_emulation=0 mem_sleep_default=s2idle clk_ignore_unused pd_ignore_unused regulator_ignore_unused arm-smmu.disable_bypass=0 pstore.compress=none oops=panic panic=15 deferred_probe_timeout=15
```
> Adjust SoC-specific flags (e.g., drop `msm.fbdev=0` / `arm-smmu.disable_bypass=0` on non-Qualcomm SoCs; add `arm64.nosme` only if needed for Oryon/SME errata). Keep `efi=noruntime acpi=off systemd.gpt_auto=0` when booting via EDK2 + DTB on Android GPT layouts.

---

### Stage 3: Mainline Arch Linux Hardware Enablement & Cross-Compilation

Before bringing up Android/Robot Shell, get **native mainline Arch Linux (`aarch64`)** running with every hardware subsystem verified over SSH.

#### 3.1 Create `<vendor>-<device>-config`

Fork [`moto-blanc-dev/moto-blanc-config`](https://github.com/moto-blanc-dev/moto-blanc-config) and adapt:

1. **Firmware Partition Mounting (`<dev>-mount-fw` + `<dev>-fw-mount.service`)**:
   - Detect the active A/B slot (`qbootctl -c` or `androidboot.slot_suffix`), mount stock `modem_<slot>`, `bluetooth_<slot>`, and `dsp_<slot>` read-only (`ro,noload,nosuid,nodev,noexec`) under `/mnt/fw_*`, and symlink or overlay required `.mbn`/`.bin`/`.jsn`/`.tlv` firmware files into `/usr/lib/firmware/`.
   - **Never redistribute proprietary stock firmware** in packages; always read them at runtime from the device's untouched stock firmware partitions.
2. **ESP Mounting Helper (`<dev>-mount-esp` + `<dev>-efi-mount.service`)**:
   - When `esp` is a dynamic logical partition inside `super` on a 4096 B-sector UFS LUN, FAT32 with 512 B logical sectors cannot be mounted directly from a `dm-linear` mapping on the 4096 B block device — parse `super` LP metadata and attach a 512 B loop device (`losetup -b 512 -o <offset> --sizelimit <size>`) mounted at `/efi`.
   - Update `/etc/mkinitcpio.d/linux-<vendor>-<device>.preset` and `/etc/kernel/uki.conf` so `mkinitcpio -P` automatically builds `/efi/EFI/Linux/arch-linux-<vendor>-<device>.efi` (UKI).
3. **Audio (`alsa-ucm-conf-<vendor>-<device>`) & PipeWire**:
   - Author ALSA UCM2 profiles (`HiFi.conf` for speakers/earpiece/mic/headphones and `VoiceCall.conf` for cellular voice calls) + WirePlumber rules (`/etc/wireplumber/wireplumber.conf.d/50-<dev>-audio.conf`).
4. **Cameras & Udev Rules**:
   - Add `libcamera` SoftISP IPA tuning YAML files under `/usr/share/libcamera/ipa/simple/` for each camera sensor.
   - Add `/usr/lib/udev/rules.d/99-<dev>-hw.rules` creating stable symlinks for V4L2 M2M hardware video codecs (`/dev/video-dec0`, `/dev/video-enc0`), backlight permissions, and touch/input `WL_OUTPUT` tags.
5. **Cellular, Sensors & Fingerprint**:
   - On Qualcomm SoCs: enable `qrtr`, `rmtfs`, `tqftpserv`, `qbootctl-mark-successful`, `ModemManager` (or `modemmanager-qmap` for QMAP netlink fix), `81voltd` (VoLTE/VoNR IMS), `android-apns-conf` + auto-APN service, and `hexagonrpcd-adsp-sensorspd` for SSC ADSP sensors.
   - If the device has a supported fingerprint sensor (e.g., Goodix QTEE via [`libgoodix-qtee`](https://github.com/moto-blanc-dev/libgoodix-qtee) or another `libfprint` driver), package `libfprint-<vendor>-<device>`.

#### 3.2 Zero-QEMU `x86_64` → `aarch64` Cross-Compilation (`pkgbuilds`)

Clone [`moto-blanc-dev/pkgbuilds`](https://github.com/moto-blanc-dev/pkgbuilds) to build all Arch Linux `aarch64` packages natively on an `x86_64` host:

1. Bootstrap an `aarch64` Arch Linux Ports sysroot (via `pacman --config pacman-aarch64.conf --root /path/to/sysroot-aarch64 -Sy ...` containing headers/libs for `wlroots`, `pipewire`, `mesa`, `qt6`, `systemd`, `libpam`, `libfprint`, etc.).
2. Add your device packages (`linux-<vendor>-<device>`, `<vendor>-<device>-config`, optional GPU `mesa-*` / `libfprint-*`) to `TARGETS` in `cross/build-all.sh`.
3. Build everything natively:
   ```bash
   ./cross/gen-cross-env.sh /path/to/sysroot-aarch64 ./build-cross
   ./cross/build-all.sh /path/to/sysroot-aarch64 ./out-aarch64
   ```

#### 3.3 Stage 3 Hardware Gate (Verify on Linux Before Touching Android)

Boot Arch Linux on `userdata` and confirm every Linux subsystem works cleanly first:
- **DRM/KMS & GPU**: `modetest -M <driver>` lists expected panel mode(s) and refresh rate; `glxinfo`/`eglinfo`/`vulkaninfo` shows hardware GPU (not `llvmpipe`).
- **Touch & Keys**: `evtest` reports clean single/multi-touch coordinates and `KEY_POWER`/`KEY_VOLUME*` (and `SW_LID` on foldables).
- **Backlight**: writing to `/sys/class/backlight/<dev>/brightness` dims and blanks the panel cleanly.
- **Audio & Camera**: `wpctl status` shows speakers/mic; `pw-dump | grep libcamera_input` enumerates cameras and `gst-launch-1.0 pipewiresrc ! ...` captures frames without `-16 EBUSY`.
- **Network / Modem / BT**: `nmcli dev wifi list` works; `hciconfig` / `btmgmt info` sees `hci0`; `mmcli -L` detects modem and SIM.
- **Binder**: `grep binder /proc/filesystems` succeeds and `/dev/binderfs` mounts cleanly.

---

### Stage 4: Porting Robot Shell Host Components (`robot-shell`)

Fork [`moto-blanc-dev/robot-shell`](https://github.com/moto-blanc-dev/robot-shell). Most of the host stack is already generic; below is the exact list of files to adapt for a new device.

#### 4.1 `native/robot-wm/` (Wayland Hardware Host Compositor)

1. **Display Profile (`native/robot-wm/src/output.c`, `configure_blanc_profile()`)**:
   - Match your kernel's DRM connector name(s) (check `/sys/class/drm/card*-*`, typically `DSI-1` for single-screen devices, or `DSI-1` + `DSI-2` for foldables).
   - **Mandatory rule**: Keep `configured_scale = 1.0f` (1:1 physical pixels) so Waydroid `hwcomposer` and Android `SurfaceFlinger` render at native panel resolution with exact `ro.sf.lcd_density` and zero touch offset.
   - Set `configured_transform` (`WL_OUTPUT_TRANSFORM_NORMAL`, `_90`, `_180`, or `_270`), `cutout = {.x, .y, .w, .h}` in oriented logical pixels, and `backlight_dir` (`/sys/class/backlight/<your-panel>`).
   - **Single-screen devices**: Assign your panel to `display_id = 0`, `layout_x = 0`, `layout_y = 0`, `power_mode = ROBOT_DPMS_ON` (same behavior as `ROBOT_OUTPUT_GENERIC` with your exact `backlight_dir`, `transform`, and `cutout`).
   - **Foldable dual-screen devices**: Assign inner display to `display_id = 0` at scene `(0, 0)` (`app_id="waydroid.display.0"`) and outer display to `display_id = 1` at disjoint scene `(4096, 0)` (`app_id="waydroid.display.1"`).
2. **Touchscreen-to-Output Mapping (`native/robot-wm/src/input.c`)**:
   - Single-screen devices work automatically once `WL_OUTPUT` matches the sole output (or returns `NULL` to target the active output).
   - Foldable devices: tag each touchscreen via udev `WL_OUTPUT` (or match `ID_PATH` / device name in `input.c`) so inner touch routes exclusively to `display_id = 0` and outer touch to `display_id = 1`.
3. **Hall / Fold Switch (`native/robot-wm/src/fold.c`)**:
   - Foldables: update the input device path (e.g., `/dev/input/by-path/platform-gpio-keys-event`) and switch codes (`SW_LID`, `SW_MACHINE_COVER`).
   - Non-foldables: no Hall sensor is required; `robot-wm` stays permanently on `display_id = 0`.

#### 4.2 `native/robot-linux-compositor/`

**Zero porting required.** `robot-linux-compositor` is a completely device-agnostic headless Wayland + lazy XWayland compositor exporting DMA-BUF swapchains over `/run/robot-bridge/linux-wm.sock` to Android `LinuxHost`.

#### 4.3 `bridge/` (`robot-linux-bridge`, `robot-bt-hci`, `robot-usb-mgr`, `robot-fcitx-ime`)

| File | Device-Specific Adaptation |
| --- | --- |
| `bridge/src/bridge.h`, `bridge_dbus.c`, `bridge_sys.c` | Update default display ID/output name/width/height/refresh rate, fallback `/sys/class/backlight/*` path(s), camera flashlight `/sys/class/leds/*` path(s), default hostname, and fold config path (if foldable). |
| `bridge/src/bridge_hal.c` & `bridge_ssc.c` | Battery reads `/sys/class/power_supply/*` automatically; sensors automatically fall back from Qualcomm SSC (`AF_QIPCRTR`) to Linux IIO (`/sys/bus/iio/devices/iio:device*`) and `iio-sensor-proxy`; haptics scans `/dev/input/event*` for `EV_FF`/`FF_RUMBLE` automatically. On non-Qualcomm modems, standard ModemManager D-Bus handles cellular/SMS/GNSS without QMI fallback. |
| `bridge/src/bridge_camera.c` | **No porting needed** once PipeWire + `libcamera` enumerate `libcamera_input.*` nodes. |
| `bridge/src/bt_hci_proxy.c` | **No porting needed** — proxies `hci0` `HCI_CHANNEL_USER` (runtime-masking `bluetooth.service` while Android owns BT). |
| `bridge/src/fcitx_ime_daemon.cpp` | **No porting needed** — serves `/run/robot-bridge/ime.sock` using `libime` + `fcitx5` dictionaries. |
| `bridge/src/usb_mgr.c` | Update `DEFAULT_GADGET_DIR` (`/sys/kernel/config/usb_gadget/<dev>`), USB VID/PID/manufacturer/product strings, and verify `/sys/class/udc/*` and `/sys/class/typec/port0`. |
| `bridge/data/waydroid-bridge.lxc` & `98-robot-shell-hardware.rules` | Adjust optional bind-mounts for your device's V4L2 M2M codec nodes (`/dev/video-dec0`, `/dev/video-enc0`), `/dev/dma_heap/system`, NFC char device (e.g., `/dev/st21nfc` or `/dev/nxp-nci`; remove if no NFC), and home bind-mount. |

#### 4.4 `packaging/` (Waydroid Properties & Session Glue)

1. **`packaging/etc/robot-shell/waydroid-<device>.prop`**:
   ```properties
   persist.waydroid.multi_windows=false
   persist.waydroid.cursor_on_subsurface=false
   persist.waydroid.uevent=true
   persist.waydroid.suspend=false
   ro.surface_flinger.supports_background_blur=1
   ro.sf.lcd_density=<your_dpi>               # e.g. 420 / 440 / 480
   ro.hardware.hwcomposer=blanc               # Matches your HWC2.4 HAL name
   ro.hardware.gralloc=minigbm_gbm_mesa
   gralloc.gbm.device=/dev/dri/renderD128
   ro.hardware.egl=mesa
   ro.hardware.vulkan=<vulkan_icd>            # freedreno (Adreno) | panfrost (Mali) | broadcom | intel | radeon
   ro.audio.flinger_standbytime_ms=30000
   waydroid.stub_sensors_hal=false
   ```
2. **`packaging/bin/robot-shell-session`**: Update the backlight unblank sysfs path loop to point to `/sys/class/backlight/<your-panel>`.
3. **`packaging/bin/robot-waydroid-configure`**: Keep the exact stop → `waydroid init -f` → clear `package_cache` → apply `waydroid-bridge.lxc` + `waydroid-<dev>.prop` → verify → start sequence!
   > **Critical Pitfall**: Never run `waydroid init -f` while the container is running. Upstream `waydroid init` wipes custom LXC includes and properties and immediately restarts the container with `ro.hardware.gralloc=gbm` and no `/run/robot-bridge`, causing an infinite `SurfaceFlinger` `SIGABRT` loop.

---

### Stage 5: Building & Porting Android (LineageOS 23.2 / Android 16 QPR2)

Robot Shell runs full source-built **LineageOS 23.2 (`user` build, Vanilla or NikGapps Stock)** inside Waydroid LXC, compiled on an `x86_64` Linux host (recommended: ≥ 16 CPU cores, ≥ 32–64 GB RAM, ~350 GB free disk space, `ccache` 100 GB).

#### 5.1 Sync LineageOS 23.2 + Waydroid + 4 Standalone Apps

```bash
mkdir -p lineage-23.2 && cd lineage-23.2
repo init -u https://github.com/LineageOS/android.git -b lineage-23.2 --git-lfs
mkdir -p .repo/local_manifests
cp /path/to/lineage-23.2-moto-blanc-patches/local_manifests/*.xml .repo/local_manifests/
repo sync -c -j$(nproc) --force-sync --no-clone-bundle --no-tags
```

Note that `local_manifests/03-moto-blanc-apps.xml` automatically pulls the 4 standalone Robot Shell Android system apps (`LinuxHost`, `LinuxServices`, `ArchPackages`, `LinuxPolkitAgent`), which are **100% device-agnostic** and require no modifications.

#### 5.2 Apply Waydroid Base Patches & Robot Shell Patch Series

```bash
# 1. Waydroid upstream LineageOS 23.2 base patches
./vendor/extra/waydroid-patches/apply-patches.sh

# 2. Robot Shell reference patch series (71 patches across 13 repos)
/path/to/lineage-23.2-moto-blanc-patches/scripts/apply-patches.sh "$(pwd)"
```

#### 5.3 Customize Device-Specific Patches Across the 13 AOSP Repos

After applying the reference series, inspect and adapt **only** the device-specific parts:

##### A. Must Customize for the New Device

1. **`device/waydroid/waydroid/`**:
   - **`waydroid_arm64_only/BoardConfig.mk`**:
     - Set `BOARD_MESA3D_GALLIUM_DRIVERS` and `BOARD_MESA3D_VULKAN_DRIVERS` for your target GPU (e.g., `freedreno` for Qualcomm Adreno, `panfrost` for ARM Mali, `zink`/`llvmpipe` fallback).
     - Set `BUILD_FINGERPRINT` to your device's stock certified Android fingerprint.
   - **`waydroid_arm64_only/lineage_waydroid_arm64_only.mk`**:
     - Update `PRODUCT_GMS_CLIENTID_BASE` and `PRODUCT_BUILD_PROP_OVERRIDES` (`DeviceName`, `SystemDevice`, `DeviceProduct`, `SystemName`, `BuildDesc`, `BuildFingerprint`).
   - **Display & Fold Configs (`configs/`)**:
     - `configs/display_port_0.xml` (and `display_port_1.xml` for foldables): set display name, port, and brightness/quirks.
     - `configs/input-port-associations.xml`: associate touch device path(s) to display port `0` (and `1` if foldable).
     - `configs/device_state_configuration.xml` & `configs/display_layout_configuration.xml`: adjust hinge/folded/unfolded device states for foldables, or **remove these two files and the foldable overlay flags** for single-screen slab phones/tablets.
   - **Resource Overlays (`overlay/`)**:
     - `overlay/frameworks/base/core/res/res/values/config.xml`: camera cutout path (`config_mainBuiltInDisplayCutout`), rounded corner radii, `config_sfps_sensor_locations` (SideFPS) or UDFPS location, and `config_foldedDeviceStates` (foldables only).
     - `overlay/frameworks/base/packages/SystemUI/res/values/dimens.xml`: status bar / cutout padding and power-button / fingerprint indicator Y offset.
     - `overlay/packages/apps/Launcher3/res/xml/device_profiles.xml`: home screen grid profile for your screen size.
   - **HAL Selection (`device.mk`, `manifest.xml`, `configs/init.waydroid.vendor.rc`)**:
     - Keep/drop optional HAL packages to match your hardware (e.g., swap `android.hardware.nfc-service.st` + `libnfc-hal-st.conf` for NXP NFC or drop NFC if absent; drop `android.hardware.media.c2-service.blanc` if using software video codecs; drop `android.hardware.biometrics.fingerprint-service.blanc` if no `libfprint` support yet).

2. **`hardware/waydroid/`**:
   - **`hwcomposer_blanc/BlancHwc2.h` & `BlancHwc2.cpp`** (Native HWC 2.4):
     - Set `kNumDisplays` to `1` (single-screen) or `2` (foldable dual-screen).
     - Update `kDisplaySpecs[]`: `.width`, `.height`, `.widthMm`, `.heightMm`, `.edidProductId`, `.name`, and `.touchPipePath` (`/dev/input/wl_touch_events`, plus secondary FIFO for dual-screen).
     - Update `kRefreshPeriodNs` (`16666666` for 60 Hz, `11111111` for 90 Hz, `8333333` for 120 Hz) and `kDisplayDpiMilli` (`DPI * 1000`).
   - **`fingerprint/BlancFingerprint.cpp`**: update `sensorLocationX`, `sensorLocationY`, `sensorRadius` (and `FingerprintSensorType` if UDFPS instead of SideFPS).
   - **`codec2/media_codecs_c2.xml`**: advertise only the video codecs your V4L2 M2M hardware supports (H.264/HEVC/VP9/AV1, max resolution, 8/10-bit).
   - **All other Robot Shell AIDL HALs** (`audio`, `bluetooth`, `camera`, `gatekeeper`, `gnss`, `radio`, `sensors`, `thermal`, `usb`, `vibrator`): talk exclusively to `/run/robot-bridge/*.sock` and work across devices with zero or minimal changes.

3. **`external/mesa3d/`**:
   - If your GPU is already supported by Waydroid's `external/mesa3d`, skip the `blanc` Adreno 829 patch.
   - If your GPU is newer (e.g., Adreno Gen8 / newer Mali), add its chip ID / table entry here (just as `0001-blanc-freedreno-add-mainline-MSM-Adreno-829-chip-IDs.patch` edits `src/freedreno/common/freedreno_devices.py`).

4. **`external/v4l2_codec2/`**:
   - Keep if targeting Qualcomm Iris/Venus stateful V4L2 M2M, adapt pixel formats/profiles for other stateful V4L2 M2M drivers, or skip if using Android's built-in software Codec2.

5. **`frameworks/base/` & `frameworks/native/`**:
   - In `frameworks/base/core/java/android/view/DisplayCutout.java`: replace `blanc`'s hardcoded inner/outer cutout fallback dimensions with your device's cutout (or rely purely on `config_mainBuiltInDisplayCutout` for single-screen devices).
   - In `frameworks/base/libs/WindowManager/Shell/.../DesktopStateImpl.kt`: adjust Desktop Windowing gating if desired (on `blanc`, it is gated to unfolded `sw600dp+`).
   - In `frameworks/native/services/inputflinger/reader/EventHub.cpp`: single-screen devices only need 1 Wayland touch FIFO; foldables use 2 FIFOs with per-display port association.
   - All remaining `frameworks/base` patches (PAM/Gatekeeper lockscreen, `RobotBridgeSyncService`, UDC/OTG `StubVolume`, `LinuxHost` TaskDescription icons/headers, VINTF boot check) are **directly reusable**.

##### B. Directly Reusable Without Changes

- `packages/modules/Wifi` (`BlancWifiBridge` → host NetworkManager + SoftAP)
- `packages/modules/Connectivity` (`BlancNetworkBridge` → Wi-Fi/Cellular capabilities + `rmnet0`)
- `packages/inputmethods/LatinIME` (Fcitx5/LibIME Chinese Pinyin via `ime.sock`)
- `packages/apps/Launcher3` (LinuxHost app labels/icons & taskbar spacing)
- `hardware/interfaces` (Battery Health HAL → `hal.sock`, `libminradio` build fix)
- `vendor/lineage` (remove LineageOS OTA `Updater`) & `vendor/extra` (enable `vendor.hwcomposer-2-4`)

Export your final modified commits per repo with `git format-patch` into your own `lineage-23.2-<vendor>-<device>-patches` repository so builds stay 100% reproducible.

#### 5.4 Release Signing Keys & Building Vanilla / GApps `user` Images

1. Generate release signing keys under `vendor/lineage-priv/keys/` following the [LineageOS Signing Builds guide](https://wiki.lineageos.org/signing_builds) (`keys.mk` setting `PRODUCT_DEFAULT_DEV_CERTIFICATE := vendor/lineage-priv/keys/releasekey`).
2. Configure `ccache` and build both variants:
   ```bash
   export USE_CCACHE=1
   export CCACHE_EXEC=$(command -v ccache)
   export CCACHE_DIR=/path/to/ccache
   ccache -M 100G

   # Vanilla user build
   /path/to/scripts/build-lineage.sh \
     --tree "$(pwd)" \
     --variant vanilla \
     --out-dir ./release-images

   # GApps user build (with NikGapps Stock 16 arm64 zip)
   /path/to/scripts/build-lineage.sh \
     --tree "$(pwd)" \
     --variant gapps \
     --gapps-zip /path/to/NikGapps-stock-arm64-16-*.zip \
     --out-dir ./release-images
   ```
   Under the hood, `build-lineage.sh` runs `lunch lineage_waydroid_arm64_only-bp4a-user && mka systemimage vendorimage` and archives `system.img`, `vendor.img`, and `robot-lineage-version.txt` into `lineage-23.2-<vendor>-<device>-<variant>-<date>.tar.zst` + `.sha256`.

#### 5.5 First Robot Shell Boot Test on Device

Copy the built `system.img`, `vendor.img`, and `robot-lineage-version.txt` into `/usr/share/waydroid-extra/images/` on your running Arch Linux device, install your `robot-shell*` packages, and run:
```bash
sudo /usr/bin/robot-waydroid-configure --force --no-restart
sudo systemctl enable --now robot-bt-hci.service robot-usb-mgr.service robot-waydroid-init.service waydroid-container.service robot-dm.service
```
Reboot and watch `journalctl -u robot-dm -u waydroid-container` and `sudo waydroid shell logcat -b main,system,crash` over USB-C SSH (`172.16.42.1`).

---

### Stage 6: Touch QML Installer, `super` Packing & Fastboot Flasher

Once Robot Shell runs cleanly on a manually bootstrapped Arch rootfs, fork [`moto-blanc-dev/moto-blanc-installer`](https://github.com/moto-blanc-dev/moto-blanc-installer) to deliver a one-click flasher and on-device touch installer:

1. **Update `manifest.json`**:
   - Set `device`, `device_name`, `repositories`, `pacman_keys`, `base_packages` (replacing `linux-moto-blanc`, `moto-blanc-config`, `alsa-ucm-conf-moto-blanc`, `mesa-*`, `libfprint-*`), `base_services`, and `desktops[].android_variants[]` pointing to your hosted `lineage-23.2-<dev>-{vanilla,gapps}-*.tar.zst` URLs and SHA-256 checksums.
2. **Update `tools/build-installer-images.sh`**:
   - Set `KERNEL_DTB` to your device's `.dtb`.
   - Set `LIVE_PKGS` and the firmware pruning whitelist to your device's kernel, config, GPU, and Wi-Fi firmware packages.
   - Set `CMDLINE` to your verified kernel command line (with `<dev>.installer=1`).
   - Set **`SUPER_SIZE_BYTES`** to your target device's **exact** stock `super` partition byte size from Stage 0, and `SUPER_GROUP_BYTES` slightly smaller (~6 MiB margin for LP metadata + 1 MiB alignment).
   - Run the zero-QEMU builder:
     ```bash
     sudo ./tools/build-installer-images.sh \
       --local-repo /path/to/out-aarch64 \
       --kernel-out /path/to/linux-<vendor>-<device>/out \
       --sysroot    /path/to/sysroot-aarch64 \
       --work-dir   /tmp/<device>-installer-work \
       --out-dir    ./flasher-out
     ```
     This outputs `super-<vendor>-<device>-installer.simg` containing:
     - `esp` (512 MiB FAT32, 512 B sector size): `systemd-boot` + lowest-priority `/EFI/Linux/zzz-<dev>-installer.efi` (`SORT_KEY=zzz-installer`)
     - `installer` (read-only zstd-compressed EROFS): minimal live Qt6/QML installer booted via static C `initramfs` (`overlayfs` + `tmpfs`)
3. **Prepare `vbmeta` & Fastboot Flasher Bundle**:
   - Generate `vbmeta_disabled_rb0.img` (`avbtool make_vbmeta_image --flags 3 --rollback_index 0`) plus a fallback matching the latest stock ROM's `rollback_index` (documented in an anti-rollback matrix like [linux/install.md](install.md)).
   - Bundle `boot_edk2.img`, `super-<dev>-installer.simg`, `vbmeta_disabled_*.img`, `SHA256SUMS.txt`, and `flash_installer.{sh,bat}` (verifying `fastboot getvar product` and `securestate` before flashing).

---

### Stage 7: End-to-End Verification Checklist & Common Pitfalls

#### Verification Checklist

- [ ] **EDK2 & Bootloader**: Boot logo renders upright; `systemd-boot` menu lists Arch Linux UKI above the fallback EROFS installer UKI; volume/power keys navigate menu.
- [ ] **Display & Touch**: Native resolution & refresh rate (`scale=1.0`), accurate touch coordinates, brightness slider works smoothly, screen blanks cleanly on sleep (and switches cleanly on fold/unfold for foldables).
- [ ] **GPU & Media**: Android UI runs smooth via Mesa/Turnip/Panfrost (verify `dumpsys SurfaceFlinger` shows hardware GLES/Vulkan); hardware video decode works (or clean software fallback).
- [ ] **Auth & Security**: Lockscreen PIN authenticates against Linux PAM (`auth.sock`); fingerprint enroll/unlock works (if hardware supported); `LinuxPolkitAgent` pops up on Linux privilege requests.
- [ ] **Native Linux Apps**: `LinuxHost` lists `.desktop` apps, renders Wayland & XWayland windows smoothly inside Android WMS via DMA-BUF, and `ArchPackages` / `LinuxServices` manage host packages and systemd units.
- [ ] **Connectivity**: Wi-Fi & SoftAP hotspot (`BlancWifiBridge`), Bluetooth audio/HID (`bt-hci.sock`), 4G/5G cellular data (`rmnet0`), voice calls (`callaudiod`), SMS, and GNSS/GPS.
- [ ] **Peripherals**: Cameras stream via PipeWire without `-16 EBUSY`, flashlight toggles, sensors/auto-rotate work, USB composite gadget switches ADB/MTP/PTP/Tethering while keeping host `rndis.usb0` alive, and USB OTG drives mount read/write in both Linux and Android.

#### Common Porting Pitfalls

| Symptom | Root Cause | Fix |
| --- | --- | --- |
| EDK2 hangs/reboots before `systemd-boot` | `MemoryMapLib.c` overlaps TZ/Gunyah/PIL region or leaves `DBI_Dump` as `NoHob` | Audit against `xbl_config.elf` + `live.dts`; mark protected holes `MEM_RES` / `Reserv` |
| `UFSDxe` fails with link/gear errors | OEM ABL powered off UFS before `ExitBootServices` and `skip_init` stayed `1` | Patch `UFSDxe` `skip_init` check so UFS runs full cold PHY/link init |
| Linux panics or fails to mount `super:esp` | 4096 B UFS sector size vs 512 B FAT32 ESP, or missing `DM_LINEAR` / `EROFS` | Mount `super:esp` via 512 B `losetup -b 512` (`mount-esp` helper); verify kernel defconfig |
| `waydroid` cannot start container on Linux 7.4+ | Legacy `CONFIG_ANDROID_BINDER_IPC` removed in 7.4 | Enable `CONFIG_RUST=y` and `CONFIG_ANDROID_BINDER_IPC_RUST=y` |
| `SurfaceFlinger` infinite `SIGABRT` loop after upgrade | `waydroid init -f` ran while container was active and wiped `waydroid_base.prop` / LXC include | Always use `robot-waydroid-configure` (stops container BEFORE `waydroid init`, re-applies config BEFORE start) |
| Blurry Android UI or shifted touch input | `robot-wm` output `scale != 1.0` or `BlancHwc2` dimensions mismatch `robot-wm` | Lock `configured_scale = 1.0f` and match `BlancHwc2` width/height/transform 1:1 with `robot-wm` |
| Camera fails with `-16 EBUSY` | Android HAL or bridge opened `/dev/media0` / `libcamera.so` in-process while WirePlumber owned it | Always route camera capture exclusively through PipeWire `libcamera_input.*` (`camera.sock`) |
| Android Bluetooth fails to enable | Host `bluetooth.service` (BlueZ / WirePlumber D-Bus activation) raced `hci0` | Ensure `robot-bt-hci.service` starts `Before=waydroid-container.service` and runtime-masks `bluetooth.service` |
| Newly added Android hardware feature ignored after image update | Stale `/var/lib/waydroid/data/system/package_cache` | Clear `package_cache` while container is stopped (done automatically by `robot-waydroid-configure`) |

---

<a id="中文"></a>

## 中文

本指南记录将 **主线 Arch Linux + Robot Shell**（EDK2 UEFI → 主线 Linux 内核 → Arch Linux `aarch64` → `robot-wm` + `robot-linux-bridge` → 源码编译 LineageOS 23.2 Waydroid + 原生 Linux 桌面应用 → 触屏 EROFS 安装器）完整移植到一台新 ARM64 设备的全流程工程步骤，以 [`moto-blanc-dev`](https://github.com/moto-blanc-dev) 下的 **Motorola Razr Fold（`blanc` / SM8845）** 为参考实现。

指南同时覆盖**传统直板单屏手机/平板**与**折叠双屏设备**；涉及高通平台（`Mu-Silicium` / Adreno / QRTR）与其他 ARM64 SoC（如 MediaTek / Exynos / Rockchip / Mali）的差异点均会明确标出。

---

### 整体架构与组件复用矩阵

```text
原厂引导器 (XBL / ABL)
  └── EDK2 UEFI (Mu-Silicium + SuperLpDiskDxe)                [boot_<slot>]
        └── systemd-boot (super:esp FAT32, 512 MiB)
              ├── /EFI/Linux/arch-linux-<dev>.efi   (主系统 UKI)
              └── /EFI/Linux/zzz-<dev>-installer.efi (EROFS 触屏安装器)
                    └── 主线 Linux (EFI_STUB, DRM/KMS, Binder, ConfigFS)
                          └── Arch Linux Ports (aarch64) 运行于 userdata (ext4)
                                ├── 硬件守护进程 (fw-mount, UCM2, PipeWire,
                                │   NetworkManager, ModemManager, 81voltd, fprintd)
                                └── Robot Shell (greetd -> robot-shell-session)
                                      ├── robot-wm (wlroots 0.20, scale=1.0, DRM/KMS)
                                      ├── robot-linux-compositor (无头 Wayland/XWayland)
                                      ├── robot-linux-bridge (auth/sys/hal/camera 套接字)
                                      ├── robot-bt-hci (HCI_CHANNEL_USER 代理)
                                      ├── robot-usb-mgr (ConfigFS 复合设备 + 共享 OTG 存储)
                                      ├── robot-fcitx-ime (Fcitx5/LibIME 拼音守护进程)
                                      └── Waydroid LXC (LineageOS 23.2 user + 4 个 Linux 应用)
```

| 层级 | 参考仓库 | 可复用程度 | 移植到新设备需要改动的内容 |
| --- | --- | --- | --- |
| **EDK2 UEFI** | [`Mu-Silicium`](https://github.com/moto-blanc-dev/Mu-Silicium) | 需按设备移植 | SoC/设备包、`MemoryMapLib`、`SimpleFbDxe` 分辨率与旋转、原厂 DXE 提取/补丁、`boot_image` 头；**`SuperLpDiskDxe` 可直接复用** |
| **主线 Linux 内核** | [`linux-moto-blanc`](https://github.com/moto-blanc-dev/linux-moto-blanc) | 需按设备移植 | 设备树（DTS）与板级硬件驱动；**Waydroid/EFI/Robot Shell 必需 Kconfig 清单可直接复用** |
| **设备硬件配置** | [`moto-blanc-config`](https://github.com/moto-blanc-dev/moto-blanc-config) | 需按设备移植 | 原厂固件分区挂载脚本、ALSA UCM2、相机 IPA 配置、udev 规则、内核 cmdline |
| **交叉编译 PKGBUILDs** | [`pkgbuilds`](https://github.com/moto-blanc-dev/pkgbuilds) | 大部分可复用 | 替换内核/配置/GPU/指纹包；**`cross/gen-cross-env.sh` + `build-all.sh` 零 QEMU 交叉编译框架可直接复用** |
| **Robot Shell 宿主** | [`robot-shell`](https://github.com/moto-blanc-dev/robot-shell) | 大部分可复用 | 修改 `robot-wm` 的显示/挖孔/背光/触控/折叠配置、`bridge` 的 LED/USB Gadget 路径及 `waydroid-<dev>.prop`；**`robot-linux-compositor`、`bt-hci`、`fcitx-ime` 直接复用** |
| **LineageOS 23.2 补丁** | [`lineage-23.2-moto-blanc-patches`](https://github.com/moto-blanc-dev/lineage-23.2-moto-blanc-patches) | 大部分可复用 | 按需调整 `device/waydroid/waydroid`（机型身份、Overlay、GPU）、`hwcomposer` 显示参数及 GPU/Codec2；**Wi-Fi、Connectivity、LatinIME、Launcher3、大部分 `frameworks/base` 及桥接 AIDL HAL 均可直接复用** |
| **4 个 Android 系统应用** | `android_packages_apps_{LinuxHost,LinuxServices,ArchPackages,LinuxPolkitAgent}` | **100% 直接复用** | 通过 `local_manifests` 直接拉取，无需修改任何代码 |
| **EROFS 触屏安装器** | [`moto-blanc-installer`](https://github.com/moto-blanc-dev/moto-blanc-installer) | 大部分可复用 | 更新 `super` 精确字节大小、DTB 路径、软件包列表、`manifest.json` 与 `vbmeta` 防回滚矩阵 |

---

### 第零阶段：前置条件与原厂硬件信息转储

开始任何移植前，先从已解锁 Bootloader 的目标设备及官方底包中收集完整的硬件基准信息：

1. **原厂固件与分区元数据**：
   - 记录 `super` 分区的**精确字节大小**（`fastboot getvar partition-size:super` 或对原厂 `super.img` 执行 `lpdump`）。
   - 导出完整 GPT 分区表（`sgdisk --print /dev/block/sda..sdg`）以及 UFS/eMMC 物理扇区大小（现代 UFS 为 **4096 B** 扇区，直接影响 `SuperLpDiskDxe` 与 FAT32 loop 挂载）。
   - 检查原厂 `boot.img` 的 Header 版本（`unpack_bootimg --boot_img boot.img`）、内核压缩方式、页大小，以及原厂 ABL 是否禁用了 `fastboot boot`。
   - 校验不同地区官方底包 `vbmeta.img` 的 AVB `rollback_index`（`avbtool info_image --image vbmeta.img`）。
   - 提取原厂 `xbl_config.elf`、`xbl.elf` / `uefi.elf`、`abl.elf`（用于 EDK2 内存映射与 DXE 提取），并确认原厂固件分区名（`modem`、`bluetooth`、`dsp`、`persist` 等）。
2. **真机运行态内核转储**：
   - 导出实时设备树 `/sys/firmware/fdt`，反编译为可读源码：`dtc -I dtb -O dts -o live.dts live.dtb`
   - 收集 `/proc/iomem`、`/proc/cmdline`、`/proc/bootconfig`、`/proc/interrupts`、`/proc/cpuinfo`、`dmesg`
   - 记录连续帧缓冲（`simple-framebuffer` / `cont_splash_mem`）的物理基址、宽高、stride、色深与物理安装旋转角度
   - 记录每块屏幕的分辨率、刷新率、物理尺寸（`mm`）、DPI、前摄挖孔矩形（像素坐标 `x, y, w, h`）以及指纹传感器位置
   - 提取原厂已认证的 Android 构建属性（`ro.build.fingerprint`、`ro.build.description`、`ro.product.*`、`ro.com.google.clientidbase`）供 LineageOS 身份配置使用

---

### 第一阶段：EDK2 UEFI 引导器移植（`Mu-Silicium`）

> 若目标设备并非高通 XBL/ABL 平台（例如支持主线 U-Boot + `CONFIG_EFI_LOADER` 的 Rockchip / Allwinner / MediaTek 设备），可直接用 U-Boot UEFI 引导 `systemd-boot` 并跳至第二阶段。

对于高通骁龙 Android 设备，Robot Shell 使用 **Project Silicium（[`Mu-Silicium`](https://github.com/moto-blanc-dev/Mu-Silicium)）**，使主线 Linux 通过标准 `EFI_STUB` + `systemd-boot` 引导，摆脱原厂 Android 引导器对 DTB、initramfs 和多系统切换的限制。

#### 1.1 创建 SoC 包与设备包

参考 [`moto-blanc-dev/Mu-Silicium`](https://github.com/moto-blanc-dev/Mu-Silicium) 中的 `Platforms/Motorola/blancPkg/` 与 `Resources/Configs/blanc.toml`：

1. 检查上游 `Mu-Silicium` 的 `Silicon/Qualcomm/` 下是否已有目标 SoC 包；若无，参照相近世代骁龙平台的 `<SoC>Pkg.dsc.inc` 新建 SoC 包。
2. 新建 `Platforms/<Vendor>/<device>Pkg/`，包含：
   - `<device>.dec`、`<device>.dsc`、`<device>.fdf`、`DeviceBuild.py`
   - `Include/{APRIORI.inc,DXE.inc,RAW.inc,Extra.fdf.inc}`
   - `Library/MemoryMapLib/MemoryMapLib.c` 与 `Library/ConfigurationMapLib/ConfigurationMapLib.c`
   - `Drivers/SimpleFbDxe/`、`Drivers/GraphicsConsoleDxe/`、`Library/FrameBufferSerialPortLib/`
   - `Drivers/SuperLpDiskDxe/`（直接从 `blancPkg/Drivers/SuperLpDiskDxe/` 复用）
   - `FdtBlob/<soc>-<vendor>-<device>.dtb` 与 `Resources/BootLogo.bmp`
3. 新建 `Resources/Configs/<device>.toml` 以匹配原厂 `boot.img` 格式：
   ```toml
   [boot_shim]
   requires_kernel_header = true
   zero_text_offset       = true

   [uefi_fd]
   base = 0xA7100000   # 替换为原厂 xbl_config / 内存映射中的安全空闲 RAM 地址
   size = 0x300000     # 3 MiB FD

   [boot_image_kernel]
   kernel_compression = "none"
   append_dtb         = false

   [boot_image]
   header_version    = 4      # 与原厂 boot.img 一致（v2 / v3 / v4）
   use_empty_ramdisk = true
   ```

#### 1.2 提取原厂 DXE 并编写零越界 `MemoryMapLib.c`

1. 从原厂 `xbl.elf` / `uefi.elf` 解包 UEFI FV 中的高通与 OEM DXE 二进制至 `Binaries/<device>/`，并在 `Include/{APRIORI.inc,DXE.inc,RAW.inc}` 中声明加载顺序。
2. 编写 `Library/MemoryMapLib/MemoryMapLib.c` 时，**必须同时交叉核对**原厂 `xbl_config.elf`（`uefiplat.cfg` / 内存表）与 `live.dts` 中的全部 `reserved-memory` / `no-map` 空洞（TZ、Gunyah、PIL/ADSP/MPSS/CDSP、`DBI_Dump`、`ramoops`、`cont_splash`）：
   - **零越界原则**：`UEFI_FD`、`PcdCPUCoresStackBase` 与 `DXE_Heap` 绝不可与任何 `no-map` 或安全区重叠。
   - **警惕 `NoHob` 陷阱**：不要将 `DBI_Dump` 等 TZ/Gunyah 保护空洞标记为 `NoHob`（否则 `RamManagerDxe` 可能将该空洞误分配为 `EfiConventionalMemory` 交给 Linux 导致崩溃），应标记为 `AddMem, MEM_RES, UNCACHEABLE, Reserv, UNCACHED_UNBUFFERED_XN`。

#### 1.3 帧缓冲显示、屏幕旋转与启动 Logo

1. 在 `<device>.dsc` 中将 `PcdFrameBufferWidth`、`PcdFrameBufferHeight`、`PcdFrameBufferColorDepth` 配置为 XBL/ABL 初始化好的连续帧缓冲参数（通常为 `32` bpp `BGRX`）。
2. 若面板物理安装存在旋转（例如 `blanc` 8.09" 内屏物理帧缓冲为 `2484×2232` 逆时针旋转 270°），在 `SimpleFbDxe` 与 `FrameBufferSerialPortLib` 中实现坐标旋转映射，使 GOP 向 `systemd-boot` 提供正向竖屏输出；普通竖屏设备保持直通映射即可。
3. 在 `GraphicsConsoleDxe` 与 `FrameBufferSerialPortLib` 中设置合适的字形缩放（通常 `2x` 或 `3x`），确保高 PPI 手机屏上的启动菜单与调试日志清晰可读。
4. 准备适配屏幕比例的 24-bpp `Resources/BootLogo.bmp`。

#### 1.4 集成 `SuperLpDiskDxe`（支持 `super` 动态分区内的 ESP）

绝大多数现代 Android 手机都会锁定物理 UFS GPT 分区表。直接复用 `blancPkg/Drivers/SuperLpDiskDxe/` 并在 `<device>.dsc` / `<device>.fdf` 中引入后，EDK2 会：
- 自动扫描 UFS/eMMC 块设备上的 `super` 分区；
- 解析 AOSP `liblp` v10.0 / v10.2 元数据并执行 FIPS 180-4 SHA-256 校验；
- 将 `super` 内的 `esp` 逻辑分区映射为标准 512 B 扇区的 `EFI_BLOCK_IO_PROTOCOL` 子设备，供 `FatDxe` 与 `systemd-boot` 原生识别。

#### 1.5 原厂 DXE 退出后重启（Post-`ExitBootServices`）典型问题与补丁

由于 EDK2 是在原厂 ABL 已经执行完 `ExitBootServices()` 后才从 `boot` 分区启动的，高通平台真机 Bring-up 常见以下 5 类问题（原始二进制务必保留 `.orig` 备份）：

- **在 DEBUG 版开启单行异常摘要**：在 `CpuExceptionHandlerLib.c` 的 `ASSERT` 前输出 `FAULT <模块>+0x<偏移> LR=... ESR=... FAR=...`，屏幕串口日志可一步定位崩溃 DXE 与精确指令偏移。
- **裁剪不适用驱动并补全依赖**：从 `APRIORI.inc` / `DXE.inc` 移除无硬件对应的驱动（如无 TF 卡槽的 `SdccDxe.inf`、无产线键会空指针崩溃的 `CalibrationDxe.inf`），并补齐 `PmicDxe` / `UFSDxe` 所需的 OEM 依赖协议 DXE。
- **`PmicDxe` 触碰已被 TZ 锁定的 SPMI 寄存器**：若启动或 `ExitBootServices` 清理阶段触发 SPMI 地址空间 `FAR` 异常，将该调用打补丁为 `mov w0, wzr` 或 `ret`。
- **`UFSDxe` 跳过冷初始化**：ABL 在跳转内核前会关停 UFS 控制器。若 `UFSDxe` 报链路/Gear 错误，检查 `plat_cfg.skip_init` 分支并打补丁强制执行完整 UFS PHY 校准、`DME_LINKSTARTUP` 与 `fDeviceInit`。
- **`ExitBootServices` 末期回写 UFS 死等**：若 OEM DXE（如 `MotUtagsDxe`）在 `UFSDxe` 停机后仍尝试回写 UFS，直接 `ret` 跳过该回调。

#### 1.6 编译与真机验证

```bash
cd Mu-Silicium
python3 -m venv .venv && source .venv/bin/activate
pip install -r pip-requirements.txt
export CLANGPDB_AARCH64_PREFIX=aarch64-linux-gnu-

# 先编译 DEBUG 版用于真机屏幕日志调试，稳定后再编 RELEASE 版
python3 build_uefi.py -d <device> -r DEBUG
python3 build_uefi.py -d <device> -r RELEASE
```

刷入测试槽位验证（**切勿同时覆盖 A/B 两个 `boot` 槽**，保留另一槽位以便随时切回原厂系统）：
```bash
fastboot flash boot_a Mu-<device>.img
fastboot set_active a
fastboot reboot
```
**第一阶段验收门禁**：屏幕正向显示启动 Logo，`SuperLpDiskDxe` 成功识别 `super:esp`，进入 `systemd-boot` 菜单且音量键/电源键选择正常。

---

### 第二阶段：主线 Linux 内核移植

#### 2.1 选择内核基线与编写设备树

1. 拉取最新 `linux-next` 或主线 Linux（参考 [`moto-blanc-dev/linux-moto-blanc`](https://github.com/moto-blanc-dev/linux-moto-blanc) 的 `7.4` 基线）。
2. 检查 `arch/arm64/boot/dts/<vendor>/` 是否已有目标 SoC 的 `.dtsi`；若是全新 SoC，需先补齐基础 SoC 驱动（时钟 `clk`、`pinctrl`、`interconnect`、`rpmh`/`soc`、`remoteproc`、`smmu`）。
3. 以第零阶段反编译的 `live.dts` 为硬件真值，编写 `arch/arm64/boot/dts/<vendor>/<soc>-<vendor>-<device>.dts`（内存与保留区、供电、GPIO、I2C/SPI 总线、MIPI DSI 面板与时序、触控 IC、音频、相机、USB-C、霍尔传感器等）。

#### 2.2 推荐的自底向上硬件 Bring-up 顺序

严格按依赖层次逐级点亮，确保每一步都具备调试手段：

1. **早期启动与崩溃捕获**：`EFI_STUB`、`earlycon`（如有串口）、连续帧缓冲 `simple-framebuffer`（`DRM_SIMPLEDRM`）以及 `pstore`/`ramoops`（保证 Panic 日志重启后可查）。
2. **存储子系统**：UFS（`SCSI_UFS_QCOM`）或 eMMC/NVMe + `DM_LINEAR` + `EROFS` + `OVERLAY_FS`，确保内核能访问 `userdata` 与 `super` 逻辑分区。
3. **USB-C DRD 与 RNDIS 调试网络**：`dwc3` + USB PHY + `USB_CONFIGFS_RNDIS`，打通 USB-C `172.16.42.1` SSH 通道，后续所有驱动调试均可在线完成。
4. **核心 SoC 与电源管理**：时钟、调压器、pinctrl、总线互联、`remoteproc`（ADSP/CDSP/MPSS）、`QRTR`、电池电量计（`power_supply`）、温控与 `s2idle` 休眠。
5. **显示与触控**：
   - MIPI DSI 面板驱动（含 DSC 参数、准确物理尺寸 `width-mm`/`height-mm`、面板方向属性与 `/sys/class/backlight/*` 背光接口）。
   - 触控驱动。**折叠屏要点**：为两块面板接入 `drm_panel_follower`，确保息屏/切屏时非活动面板触控同步休眠，避免误触与漏电。
   - 物理按键（`gpio-keys`：`KEY_POWER`、`KEY_VOLUMEUP`、`KEY_VOLUMEDOWN`）以及折叠屏霍尔开关（`SW_LID` / `SW_MACHINE_COVER`）。
6. **GPU 加速**：主线 DRM 驱动（高通 Adreno 为 `DRM_MSM`，ARM Mali 为 `DRM_PANTHOR`/`DRM_PANFROST` 等）+ `DMABUF_HEAPS_SYSTEM`。
7. **无线与全功能外设**：
   - Wi-Fi / 蓝牙（`ath12k` / `hci_qca` / `brcmfmac` / `mt7921` 等）
   - 音频（高通 AudioReach ASoC / SOF / ALSA）
   - 蜂窝基带（高通 IPA + QRTR/QMI + WWAN，或 MHI/USB WWAN）
   - 传感器（高通 Hexagon FastRPC SSC ADSP 或标准 IIO 传感器）
   - 相机（高通 CAMSS / V4L2 ISP + I2C 传感器驱动 + 闪光灯 LED）
   - 硬件视频编解码（高通 Iris / Venus V4L2 M2M 或目标 SoC 对应 V4L2 M2M 驱动）
   - 线性马达（`INPUT_FF_MEMLESS` / `EV_FF`）、NFC（`/dev/st21nfc` 或 `/dev/nxp-nci`）、指纹驱动

#### 2.3 Arch Linux + UEFI + Waydroid + Robot Shell 必选内核配置（`defconfig`）

目标设备的 `arch/arm64/configs/<vendor>_<device>_defconfig` **必须**开启以下选项：

```kconfig
# --- UEFI 引导与早期帧缓冲 ---
CONFIG_EFI=y
CONFIG_EFI_STUB=y
CONFIG_EFIVAR_FS=y
CONFIG_DMI=y
CONFIG_DRM_SIMPLEDRM=y
CONFIG_RTC_DRV_EFI=y

# --- 存储、动态 super、EROFS 安装器与容器文件系统 ---
CONFIG_BLK_DEV_DM=y
CONFIG_DM_LINEAR=y
CONFIG_FUSE_FS=y
CONFIG_OVERLAY_FS=y
CONFIG_EROFS_FS=y
CONFIG_EROFS_FS_ZIP_DEFLATE=y
CONFIG_EROFS_FS_ZIP_ZSTD=y
CONFIG_VFAT_FS=y
CONFIG_EXT4_FS=y
CONFIG_EXFAT_FS=m
CONFIG_NTFS3_FS=m
CONFIG_ZRAM=y

# --- Android / Waydroid Binder IPC ---
# Linux 7.4+（上游已用 Rust Binder 替代旧 C Binder，内置 binderfs）：
CONFIG_RUST=y
CONFIG_ANDROID_BINDER_IPC_RUST=y
CONFIG_ANDROID_BINDER_DEVICES="binder,hwbinder,vndbinder"
# （若使用 7.4 之前的主线 C Binder 内核，则改为开启：
#  CONFIG_ANDROID_BINDER_IPC=y 与 CONFIG_ANDROID_BINDERFS=y）

# --- Android 内存、PSI、DMA-BUF 与 LXC Cgroups/Namespaces ---
CONFIG_PSI=y
CONFIG_MEMFD_CREATE=y
CONFIG_DMABUF_HEAPS=y
CONFIG_DMABUF_HEAPS_SYSTEM=y
CONFIG_NAMESPACES=y
CONFIG_UTS_NS=y
CONFIG_IPC_NS=y
CONFIG_PID_NS=y
CONFIG_NET_NS=y
CONFIG_USER_NS=y
CONFIG_CGROUPS=y
CONFIG_CGROUP_PIDS=y
CONFIG_CGROUP_FREEZER=y
CONFIG_CGROUP_DEVICE=y
CONFIG_CGROUP_CPUACCT=y
CONFIG_CGROUP_PERF=y
CONFIG_CGROUP_BPF=y

# --- Waydroid LXC 网桥、蜂窝独立 rmnet0 veth 与 USB 共享网络 NAT ---
CONFIG_BRIDGE=m
CONFIG_VETH=m
CONFIG_NETFILTER=y
CONFIG_NF_TABLES=y
CONFIG_NFT_NAT=m
CONFIG_NFT_MASQ=m
CONFIG_NFT_CT=m

# --- Linux/Android 共享 USB 复合设备 (RNDIS + ACM + ADB/MTP/PTP FunctionFS) ---
CONFIG_USB_GADGET=y
CONFIG_USB_CONFIGFS=y
CONFIG_USB_CONFIGFS_SERIAL=y
CONFIG_USB_CONFIGFS_ACM=y
CONFIG_USB_CONFIGFS_NCM=y
CONFIG_USB_CONFIGFS_RNDIS=y
CONFIG_USB_CONFIGFS_MASS_STORAGE=y
CONFIG_USB_CONFIGFS_F_FS=y

# --- 硬件桥接依赖（马达、V4L2 硬解、高通 QRTR） ---
CONFIG_INPUT_FF_MEMLESS=y
CONFIG_V4L2_MEM2MEM_DEV=y
CONFIG_QRTR=y
CONFIG_QRTR_SMD=y
CONFIG_QRTR_TUN=y
```

#### 2.4 编译内核并核对版本号

```bash
make O=out ARCH=arm64 LLVM=1 LOCALVERSION="" <vendor>_<device>_defconfig
make O=out ARCH=arm64 LLVM=1 LOCALVERSION="" -j$(nproc) \
  <vendor>/<soc>-<vendor>-<device>.dtb Image modules
cat out/include/config/kernel.release
```

推荐内核启动参数（`/etc/kernel/cmdline`）：
```text
efi=noruntime acpi=off root=LABEL=archlinux rw systemd.gpt_auto=0 quiet loglevel=3 vt.global_cursor_default=0 msm.fbdev=0 drm_kms_helper.fbdev_emulation=0 mem_sleep_default=s2idle clk_ignore_unused pd_ignore_unused regulator_ignore_unused arm-smmu.disable_bypass=0 pstore.compress=none oops=panic panic=15 deferred_probe_timeout=15
```
> 非高通平台按需去掉 `msm.fbdev=0` / `arm-smmu.disable_bypass=0`；使用 EDK2 + DTB 引导 Android GPT 设备时务必保留 `efi=noruntime acpi=off systemd.gpt_auto=0`。

---

### 第三阶段：主线 Arch Linux 硬件适配与交叉编译

在接入 Android / Robot Shell 之前，先确保**纯主线 Arch Linux（`aarch64`）**下的每一项硬件都已独立验证通过。

#### 3.1 创建 `<vendor>-<device>-config` 配置包

以 [`moto-blanc-dev/moto-blanc-config`](https://github.com/moto-blanc-dev/moto-blanc-config) 为模板适配：

1. **原厂固件分区只读挂载（`<dev>-mount-fw` + `<dev>-fw-mount.service`）**：
   - 自动检测当前 A/B 槽位（`qbootctl -c` 或 `androidboot.slot_suffix`），以 `ro,noload,nosuid,nodev,noexec` 只读挂载原厂 `modem_<slot>`、`bluetooth_<slot>`、`dsp_<slot>` 至 `/mnt/fw_*`，并通过软链接将所需固件映射到 `/usr/lib/firmware/`。
   - **切勿在软件包中再分发原厂闭源固件**，始终在运行时从设备保留的原厂分区只读挂载。
2. **`super:esp` 挂载脚本（`<dev>-mount-esp` + `<dev>-efi-mount.service`）**：
   - 在 4096 B 物理扇区的 UFS 设备上，`dm-linear` 无法直接挂载 512 B 扇区的 FAT32 ESP，因此脚本需解析 `super` 的 LP 元数据并通过 `losetup -b 512 -o <offset> --sizelimit <size>` 挂载至 `/efi`。
   - 配置 `/etc/mkinitcpio.d/linux-<vendor>-<device>.preset` 与 `/etc/kernel/uki.conf`，使内核更新时自动生成 `/efi/EFI/Linux/arch-linux-<vendor>-<device>.efi`（UKI）。
3. **音频（`alsa-ucm-conf-<vendor>-<device>`）与 PipeWire**：
   - 编写 ALSA UCM2 配置文件（`HiFi.conf` 覆盖扬声器/听筒/麦克风/耳机，`VoiceCall.conf` 覆盖蜂窝语音通话）以及 WirePlumber 路由规则。
4. **相机与 Udev 规则**：
   - 为每颗摄像头在 `/usr/share/libcamera/ipa/simple/` 下提供 SoftISP 调优 `.yaml`。
   - 在 `/usr/lib/udev/rules.d/99-<dev>-hw.rules` 中为 V4L2 M2M 硬解/硬编节点创建稳定软链接（`/dev/video-dec0`、`/dev/video-enc0`），并配置背光权限与触控 `WL_OUTPUT` 属性。
5. **蜂窝、传感器与指纹**：
   - 高通平台启用 `qrtr`、`rmtfs`、`tqftpserv`、`qbootctl-mark-successful`、`ModemManager`（含 QMAP 修复的 `modemmanager-qmap`）、`81voltd`（VoLTE/VoNR IMS）、`android-apns-conf` 与自动 APN 服务，以及 `hexagonrpcd-adsp-sensorspd`。
   - 若设备指纹有对应开源用户态驱动（如 Goodix QTEE 对应的 [`libgoodix-qtee`](https://github.com/moto-blanc-dev/libgoodix-qtee) 或其他 `libfprint` 驱动），打包 `libfprint-<vendor>-<device>`。

#### 3.2 `x86_64` 主机零 QEMU 交叉编译 `aarch64` 软件包（`pkgbuilds`）

克隆 [`moto-blanc-dev/pkgbuilds`](https://github.com/moto-blanc-dev/pkgbuilds)：

1. 用宿主 `pacman` 拉取一份 Arch Linux Ports `aarch64` sysroot（包含 `wlroots`、`pipewire`、`mesa`、`qt6`、`systemd`、`libpam`、`libfprint` 等开发头文件与库）。
2. 在 `cross/build-all.sh` 的 `TARGETS` 中替换为你的设备包（`linux-<vendor>-<device>`、`<vendor>-<device>-config`、GPU/指纹包等）。
3. 执行全量交叉编译：
   ```bash
   ./cross/gen-cross-env.sh /path/to/sysroot-aarch64 ./build-cross
   ./cross/build-all.sh /path/to/sysroot-aarch64 ./out-aarch64
   ```

#### 3.3 第三阶段验收门禁（接入 Android 前逐项确认）

在 `userdata` 启动 Arch Linux 并通过 SSH 验证：
- **显示与 GPU**：`modetest` 列出正确的面板分辨率与刷新率；`eglinfo` / `vulkaninfo` 确认为硬件 GPU（非 `llvmpipe`）。
- **触控与按键**：`evtest` 输出准确的触控坐标与电源/音量键事件（折叠屏含 `SW_LID`）。
- **背光**：向 `/sys/class/backlight/<dev>/brightness` 写入可平滑调光与黑屏。
- **音频与相机**：`wpctl status` 正常显示扬声器与麦克风；`pw-dump | grep libcamera_input` 列出摄像头且 `gst-launch-1.0 pipewiresrc` 可正常出图（无 `-16 EBUSY`）。
- **无线与基带**：`nmcli dev wifi list` 正常扫描；`btmgmt info` 识别 `hci0`；`mmcli -L` 识别基带与 SIM 卡。
- **Binder**：`grep binder /proc/filesystems` 有输出且 `/dev/binderfs` 可正常挂载。

---

### 第四阶段：移植 Robot Shell 宿主组件（`robot-shell`）

Fork [`moto-blanc-dev/robot-shell`](https://github.com/moto-blanc-dev/robot-shell)。宿主组件绝大部分已硬件解耦，以下是需要按新设备修改的精确文件清单：

#### 4.1 `native/robot-wm/`（Wayland 硬件宿主合成器）

1. **显示配置（`native/robot-wm/src/output.c` 中的 `configure_blanc_profile()`）**：
   - 匹配内核 DRM 连接器名称（查看 `/sys/class/drm/card*-*`，单屏设备通常为 `DSI-1`，折叠双屏通常为 `DSI-1` + `DSI-2`）。
   - **强制要求**：`configured_scale` 必须保持 **`1.0f`**（1:1 物理像素），以保证 Waydroid `hwcomposer` 与 Android `SurfaceFlinger` 原生分辨率渲染与零像素偏移触控。
   - 填入对应的 `configured_transform`（`WL_OUTPUT_TRANSFORM_NORMAL` / `_90` / `_180` / `_270`）、旋转后的挖孔坐标 `cutout = {.x, .y, .w, .h}` 以及 `backlight_dir`（`/sys/class/backlight/<你的面板>`）。
   - **单屏设备**：将主屏绑定到 `display_id = 0`、`layout_x = 0`、`layout_y = 0`、`power_mode = ROBOT_DPMS_ON` 即可。
   - **折叠双屏设备**：内屏绑定 `display_id = 0` 位于场景 `(0, 0)`（`app_id="waydroid.display.0"`），外屏绑定 `display_id = 1` 位于隔离坐标 `(4096, 0)`（`app_id="waydroid.display.1"`）。
2. **触控路由（`native/robot-wm/src/input.c`）**：
   - 单屏设备无需复杂区分，直接路由至唯一活动输出。
   - 折叠双屏设备通过 udev `WL_OUTPUT`（或在 `input.c` 中匹配 `ID_PATH` / 设备名）将内外屏触控芯片分别绑定到 `display_id = 0` 和 `display_id = 1`。
3. **霍尔折叠开关（`native/robot-wm/src/fold.c`）**：
   - 折叠屏：更新霍尔输入设备路径（如 `/dev/input/by-path/platform-gpio-keys-event`）与开关码（`SW_LID` / `SW_MACHINE_COVER`）。
   - 非折叠屏：无需霍尔传感器，`robot-wm` 始终保持在 `display_id = 0`。

#### 4.2 `native/robot-linux-compositor/`

**零改动直接复用。** `robot-linux-compositor` 是完全设备无关的无头 Wayland + 按需 XWayland 合成器，通过 `/run/robot-bridge/linux-wm.sock` 将原生 Linux 窗口以零拷贝 DMA-BUF 呈现给 Android `LinuxHost`。

#### 4.3 `bridge/`（`robot-linux-bridge`、`robot-bt-hci`、`robot-usb-mgr`、`robot-fcitx-ime`）

| 源码文件 | 新设备适配项 |
| --- | --- |
| `bridge/src/bridge.h`、`bridge_dbus.c`、`bridge_sys.c` | 修改默认显示 ID/输出名/宽高/刷新率、备用 `/sys/class/backlight/*` 路径、闪光灯 `/sys/class/leds/*` 路径、默认主机名及折叠配置文件路径（若为折叠屏）。 |
| `bridge/src/bridge_hal.c` 与 `bridge_ssc.c` | 电池自动扫描 `/sys/class/power_supply/*`；传感器在高通 SSC（`AF_QIPCRTR`）不可用时自动回退至标准 Linux IIO（`/sys/bus/iio/devices/iio:device*`）与 `iio-sensor-proxy`；马达自动扫描内部 `EV_FF`/`FF_RUMBLE` 设备。非高通基带由标准 ModemManager D-Bus 接管通话/短信/定位。 |
| `bridge/src/bridge_camera.c` | **无需修改** — 只要 PipeWire + `libcamera` 正确枚举 `libcamera_input.*` 节点即可工作。 |
| `bridge/src/bt_hci_proxy.c` | **无需修改** — 独占代理 `hci0` `HCI_CHANNEL_USER`（Android 接管期间自动运行时屏蔽 `bluetooth.service`）。 |
| `bridge/src/fcitx_ime_daemon.cpp` | **无需修改** — 基于 `libime` + `fcitx5` 词库提供 `/run/robot-bridge/ime.sock`。 |
| `bridge/src/usb_mgr.c` | 更新 `DEFAULT_GADGET_DIR`（`/sys/kernel/config/usb_gadget/<dev>`）、USB VID/PID 与厂商/产品字符串，核对 `/sys/class/udc/*` 与 `/sys/class/typec/port0`。 |
| `bridge/data/waydroid-bridge.lxc` 与 `98-robot-shell-hardware.rules` | 调整可选 bind-mount：V4L2 M2M 硬解/硬编节点（`/dev/video-dec0`、`/dev/video-enc0`）、`/dev/dma_heap/system`、NFC 字符设备（如 `/dev/st21nfc` 或 `/dev/nxp-nci`；无 NFC 则删去）及用户主目录路径。 |

#### 4.4 `packaging/`（Waydroid 属性与会话脚本）

1. **`packaging/etc/robot-shell/waydroid-<device>.prop`**：
   ```properties
   persist.waydroid.multi_windows=false
   persist.waydroid.cursor_on_subsurface=false
   persist.waydroid.uevent=true
   persist.waydroid.suspend=false
   ro.surface_flinger.supports_background_blur=1
   ro.sf.lcd_density=<目标设备DPI>             # 如 420 / 440 / 480
   ro.hardware.hwcomposer=blanc               # 与你的 HWC2.4 HAL 名称对应
   ro.hardware.gralloc=minigbm_gbm_mesa
   gralloc.gbm.device=/dev/dri/renderD128
   ro.hardware.egl=mesa
   ro.hardware.vulkan=<vulkan_icd>            # freedreno (Adreno) | panfrost (Mali) | broadcom | intel | radeon
   ro.audio.flinger_standbytime_ms=30000
   waydroid.stub_sensors_hal=false
   ```
2. **`packaging/bin/robot-shell-session`**：将启动前背光唤醒循环路径改为 `/sys/class/backlight/<你的面板>`。
3. **`packaging/bin/robot-waydroid-configure`**：务必保留完整的 **停止容器 → `waydroid init -f` → 清理 `package_cache` → 写入 `waydroid-bridge.lxc` 与 `waydroid-<dev>.prop` → 校验 → 重启容器** 流程。
   > **关键避坑**：绝不可在 Waydroid 容器运行状态下直接执行 `waydroid init -f`。上游 `waydroid init` 会清空自定义 LXC include 与属性覆盖并在返回前立刻拉起容器，导致 Android 以默认 `gralloc=gbm` 且无 `/run/robot-bridge` 的状态启动，使 `SurfaceFlinger` 陷入无限 `SIGABRT` 崩溃循环。

---

### 第五阶段：安卓构建与适配（LineageOS 23.2 / Android 16 QPR2）

Robot Shell 在 Waydroid LXC 中运行完全从源码编译的 **LineageOS 23.2（`user` 版，支持标准版与 NikGapps Stock 版）**。编译主机建议：`x86_64` Linux，≥ 16 核 CPU，≥ 32～64 GB 内存，可用磁盘 ≥ 350 GB，`ccache` 100 GB。

#### 5.1 同步 LineageOS 23.2 + Waydroid + 4 个独立系统应用

```bash
mkdir -p lineage-23.2 && cd lineage-23.2
repo init -u https://github.com/LineageOS/android.git -b lineage-23.2 --git-lfs
mkdir -p .repo/local_manifests
cp /path/to/lineage-23.2-moto-blanc-patches/local_manifests/*.xml .repo/local_manifests/
repo sync -c -j$(nproc) --force-sync --no-clone-bundle --no-tags
```

其中 `local_manifests/03-moto-blanc-apps.xml` 会自动拉取 4 个独立开发的 Robot Shell Android 系统应用（`LinuxHost`、`LinuxServices`、`ArchPackages`、`LinuxPolkitAgent`），它们**100% 设备无关**，无需修改即可编译使用。

#### 5.2 应用 Waydroid 基础补丁与 Robot Shell 补丁集

```bash
# 1. 先应用 Waydroid 上游 LineageOS 23.2 基础补丁
./vendor/extra/waydroid-patches/apply-patches.sh

# 2. 应用 Robot Shell 参考补丁集（13 个仓库共 71 份补丁）
/path/to/lineage-23.2-moto-blanc-patches/scripts/apply-patches.sh "$(pwd)"
```

#### 5.3 13 个 AOSP 补丁仓库的复用与定制清单

##### A. 必须按新设备定制的部分

1. **`device/waydroid/waydroid/`**：
   - **`waydroid_arm64_only/BoardConfig.mk`**：
     - 将 `BOARD_MESA3D_GALLIUM_DRIVERS` 与 `BOARD_MESA3D_VULKAN_DRIVERS` 改为目标 GPU 驱动（高通 Adreno 用 `freedreno`，ARM Mali 用 `panfrost`，保留 `llvmpipe`/`zink` 备用）。
     - 将 `BUILD_FINGERPRINT` 替换为目标设备原厂已认证的 Android 指纹。
   - **`waydroid_arm64_only/lineage_waydroid_arm64_only.mk`**：
     - 更新 `PRODUCT_GMS_CLIENTID_BASE` 与 `PRODUCT_BUILD_PROP_OVERRIDES`（`DeviceName`、`SystemDevice`、`DeviceProduct`、`SystemName`、`BuildDesc`、`BuildFingerprint`）。
   - **显示与折叠配置文件（`configs/`）**：
     - `configs/display_port_0.xml`（折叠屏含 `display_port_1.xml`）：填写显示端口配置。
     - `configs/input-port-associations.xml`：关联触控输入设备与显示端口 `0`（折叠屏加 `1`）。
     - `configs/device_state_configuration.xml` 与 `configs/display_layout_configuration.xml`：折叠屏按新设备调整折叠/展开状态；**直板单屏设备直接移除这两个文件及相关折叠 Overlay**。
   - **资源 Overlay（`overlay/`）**：
     - `overlay/frameworks/base/core/res/res/values/config.xml`：修改前摄挖孔 SVG（`config_mainBuiltInDisplayCutout`）、屏幕圆角、侧边/屏下指纹坐标（`config_sfps_sensor_locations`）以及折叠状态表（仅折叠屏）。
     - `overlay/frameworks/base/packages/SystemUI/res/values/dimens.xml`：状态栏高度/挖孔边距、电源键与指纹提示位置偏移。
     - `overlay/packages/apps/Launcher3/res/xml/device_profiles.xml`：适配目标屏幕尺寸的桌面网格。
   - **HAL 开关（`device.mk`、`manifest.xml`、`configs/init.waydroid.vendor.rc`）**：
     - 按实际硬件增删 HAL（如将 `android.hardware.nfc-service.st` + `libnfc-hal-st.conf` 替换为 NXP NFC 或移除；无 V4L2 M2M 硬解时移除 `android.hardware.media.c2-service.blanc`；暂无指纹驱动时移除 `android.hardware.biometrics.fingerprint-service.blanc`）。

2. **`hardware/waydroid/`**：
   - **`hwcomposer_blanc/BlancHwc2.h` 与 `BlancHwc2.cpp`**（原生 HWC 2.4）：
     - 将 `kNumDisplays` 设为 `1`（直板单屏）或 `2`（折叠双屏）。
     - 更新 `kDisplaySpecs[]` 中的 `.width`、`.height`、`.widthMm`、`.heightMm`、`.edidProductId`、`.name` 与 `.touchPipePath`（单屏保留 `/dev/input/wl_touch_events`，双屏配两条 FIFO）。
     - 更新 `kRefreshPeriodNs`（60 Hz 为 `16666666`、90 Hz 为 `11111111`、120 Hz 为 `8333333`）与 `kDisplayDpiMilli`（`DPI * 1000`）。
   - **`fingerprint/BlancFingerprint.cpp`**：更新 `sensorLocationX`、`sensorLocationY`、`sensorRadius`（若为屏下指纹则调整 `FingerprintSensorType`）。
   - **`codec2/media_codecs_c2.xml`**：仅声明目标 SoC V4L2 M2M 实际支持的视频编解码规格（H.264/HEVC/VP9/AV1、最高分辨率、位深）。
   - **其余所有 Robot Shell AIDL HAL**（`audio`、`bluetooth`、`camera`、`gatekeeper`、`gnss`、`radio`、`sensors`、`thermal`、`usb`、`vibrator`）：均通过标准 `/run/robot-bridge/*.sock` 与宿主通信，跨设备几乎零改动即可工作。

3. **`external/mesa3d/`**：
   - 若 Waydroid 自带的 `external/mesa3d` 已支持目标 GPU，可跳过 `blanc` 的 Adreno 829 补丁。
   - 若为较新 GPU（如 Adreno Gen8 / 新一代 Mali），参考 `0001-blanc-freedreno-add-mainline-MSM-Adreno-829-chip-IDs.patch` 补充对应的芯片 ID 定义。

4. **`external/v4l2_codec2/`**：
   - 高通 Iris/Venus 状态型 V4L2 M2M 可沿用并按需调整像素格式；其他 SoC 按驱动能力适配，或跳过本仓库改用 Android 内置软件 Codec2。

5. **`frameworks/base/` 与 `frameworks/native/`**：
   - `frameworks/base/core/java/android/view/DisplayCutout.java`：将 `blanc` 的内外屏默认挖孔尺寸替换为新设备参数（单屏可直接依赖 `config_mainBuiltInDisplayCutout`）。
   - `frameworks/base/libs/WindowManager/Shell/.../DesktopStateImpl.kt`：按需调整桌面窗口模式的屏幕宽度门槛。
   - `frameworks/native/services/inputflinger/reader/EventHub.cpp`：单屏保留 1 条 Wayland 触控 FIFO，双屏保留 2 条并按端口隔离。
   - 其余 `frameworks/base` 补丁（PAM/Gatekeeper 锁屏认证、`RobotBridgeSyncService`、UDC/OTG `StubVolume`、`LinuxHost` 窗口标题与图标、VINTF 启动检查）**全部可直接复用**。

##### B. 无需修改直接复用的仓库

- `packages/modules/Wifi`（`BlancWifiBridge` → 宿主 NetworkManager + 热点 SoftAP）
- `packages/modules/Connectivity`（`BlancNetworkBridge` → Wi-Fi/蜂窝网络状态镜像与 `rmnet0`）
- `packages/inputmethods/LatinIME`（通过 `ime.sock` 接入 Fcitx5/LibIME 中文拼音输入）
- `packages/apps/Launcher3`（`LinuxHost` 任务名/图标显示与任务栏排版）
- `hardware/interfaces`（电池健康 HAL → `hal.sock`、`libminradio` 编译修复）
- `vendor/lineage`（移除 LineageOS 自带 OTA `Updater`）与 `vendor/extra`（启用 `vendor.hwcomposer-2-4`）

完成适配后，建议对每个改动的仓库执行 `git format-patch`，统一归档到你的 `lineage-23.2-<vendor>-<device>-patches` 仓库以保证可复现构建。

#### 5.4 配置正式签名密钥并编译标准版 / GApps `user` 镜像

1. 参考 [LineageOS 签名指南](https://wiki.lineageos.org/signing_builds) 在 `vendor/lineage-priv/keys/` 生成正式签名密钥（`keys.mk` 设置 `PRODUCT_DEFAULT_DEV_CERTIFICATE := vendor/lineage-priv/keys/releasekey`）。
2. 开启 `ccache` 并分别编译标准版与 GApps 版：
   ```bash
   export USE_CCACHE=1
   export CCACHE_EXEC=$(command -v ccache)
   export CCACHE_DIR=/path/to/ccache
   ccache -M 100G

   # 编译标准版 (Vanilla, user)
   /path/to/scripts/build-lineage.sh \
     --tree "$(pwd)" \
     --variant vanilla \
     --out-dir ./release-images

   # 编译 GApps Stock 版 (内置 NikGapps Stock 16 arm64, user)
   /path/to/scripts/build-lineage.sh \
     --tree "$(pwd)" \
     --variant gapps \
     --gapps-zip /path/to/NikGapps-stock-arm64-16-*.zip \
     --out-dir ./release-images
   ```
   脚本底层执行 `lunch lineage_waydroid_arm64_only-bp4a-user && mka systemimage vendorimage`，并将 `system.img`、`vendor.img` 与 `robot-lineage-version.txt` 打包为 `lineage-23.2-<vendor>-<device>-<variant>-<date>.tar.zst` 及 `.sha256` 校验文件。

#### 5.5 真机首次启动 Robot Shell 联调

将编译产物 `system.img`、`vendor.img`、`robot-lineage-version.txt` 复制到设备 `/usr/share/waydroid-extra/images/`，安装交叉编译好的 `robot-shell*` 软件包后执行：
```bash
sudo /usr/bin/robot-waydroid-configure --force --no-restart
sudo systemctl enable --now robot-bt-hci.service robot-usb-mgr.service robot-waydroid-init.service waydroid-container.service robot-dm.service
```
重启后通过 USB-C SSH（`172.16.42.1`）实时观察 `journalctl -u robot-dm -u waydroid-container` 与 `sudo waydroid shell logcat -b main,system,crash`。

---

### 第六阶段：触屏 QML 安装器、`super` 打包与线刷包制作

在手动部署验证 Robot Shell 全部功能通过后，Fork [`moto-blanc-dev/moto-blanc-installer`](https://github.com/moto-blanc-dev/moto-blanc-installer) 制作一键线刷与机内触屏安装体验：

1. **更新 `manifest.json`**：
   - 填写新设备的 `device`、`device_name`、`repositories`、`pacman_keys`、`base_packages`（替换为新设备的内核、配置、UCM2、GPU、指纹包）、`base_services`，以及 `desktops[].android_variants[]` 中托管好的标准版/GApps 版 `lineage-23.2-<dev>-*.tar.zst` 下载直链与 SHA-256。
2. **更新 `tools/build-installer-images.sh`**：
   - 将 `KERNEL_DTB` 指向新设备 `.dtb`。
   - 更新 `LIVE_PKGS` 与固件裁剪白名单，保留新设备所需的内核、GPU 与 Wi-Fi 固件。
   - 更新 `CMDLINE` 为已验证的内核启动参数（带 `<dev>.installer=1`）。
   - 将 **`SUPER_SIZE_BYTES`** 设为第零阶段获取的**精确原厂 `super` 字节大小**，`SUPER_GROUP_BYTES` 留约 6 MiB 元数据与 1 MiB 对齐余量。
   - 在 `x86_64` 主机上零 QEMU 生成稀疏 `super` 镜像：
     ```bash
     sudo ./tools/build-installer-images.sh \
       --local-repo /path/to/out-aarch64 \
       --kernel-out /path/to/linux-<vendor>-<device>/out \
       --sysroot    /path/to/sysroot-aarch64 \
       --work-dir   /tmp/<device>-installer-work \
       --out-dir    ./flasher-out
     ```
     产物 `super-<vendor>-<device>-installer.simg` 内包含：
     - `esp`（512 MiB FAT32，512 B 扇区）：`systemd-boot` + 最低优先级安装器 UKI `/EFI/Linux/zzz-<dev>-installer.efi`（`SORT_KEY=zzz-installer`）
     - `installer`（只读 zstd 压缩 EROFS）：由静态 C `initramfs`（`overlayfs` + `tmpfs`）引导的最小化 Qt6/QML 触屏安装系统
3. **准备 `vbmeta` 与线刷脚本**：
   - 使用 `avbtool make_vbmeta_image --flags 3 --rollback_index 0` 生成 `vbmeta_disabled_rb0.img`，同时为最新官方底包的 `rollback_index` 生成备用镜像（参照 [linux/install.md](install.md) 记录防回滚位矩阵）。
   - 打包 `boot_edk2.img`、`super-<dev>-installer.simg`、`vbmeta_disabled_*.img`、`SHA256SUMS.txt` 与带机型/解锁校验的 `flash_installer.{sh,bat}`。

---

### 第七阶段：全链路验收清单与常见排错

#### 全链路验收清单

- [ ] **EDK2 与引导**：开机 Logo 正向清晰；`systemd-boot` 默认引导 Arch Linux UKI，底部保留 EROFS 安装器条目；物理按键选择正常。
- [ ] **显示与触控**：原生分辨率与刷新率（`scale=1.0`），触控坐标零偏移，亮度调节与息屏黑屏正常（折叠屏内外屏自动切换无闪屏）。
- [ ] **GPU 与媒体**：Android 界面走硬件 Mesa/Turnip/Panfrost 渲染（`dumpsys SurfaceFlinger` 确认非软解）；硬件视频解码正常（或平滑回退软件解码）。
- [ ] **认证与权限**：锁屏 PIN 通过 `auth.sock` 验证 Linux PAM 密码；指纹录入与解锁正常（若硬件支持）；Linux 提权操作正常唤起 `LinuxPolkitAgent`。
- [ ] **原生 Linux 桌面应用**：`LinuxHost` 正确枚举 `.desktop` 应用并通过 DMA-BUF 在 Android WMS 中流畅显示 Wayland / XWayland 窗口；`ArchPackages` 与 `LinuxServices` 正常工作。
- [ ] **通信能力**：Wi-Fi 与热点（`BlancWifiBridge`）、蓝牙音频/HID（`bt-hci.sock`）、4G/5G 蜂窝数据（`rmnet0`）、语音通话（`callaudiod`）、短信与 GNSS 定位。
- [ ] **外设能力**：多摄通过 PipeWire 正常出图且无 `-16 EBUSY`、闪光灯可控、传感器与自动旋转正常、USB 复合模式切换 ADB/MTP/PTP/共享网络时始终保留宿主 `rndis.usb0`、USB OTG U 盘在 Linux 与 Android 两侧同时可读写。

#### 常见移植排错对照表

| 故障现象 | 常见根因 | 解决方法 |
| --- | --- | --- |
| EDK2 在进入 `systemd-boot` 前卡死或重启 | `MemoryMapLib.c` 与 TZ/Gunyah/PIL 重叠，或 `DBI_Dump` 仍为 `NoHob` | 对照 `xbl_config.elf` 与 `live.dts` 复查；将保护空洞标为 `MEM_RES` / `Reserv` |
| `UFSDxe` 报链路或 Gear 初始化错误 | 原厂 ABL 跳转前已关停 UFS，而 `UFSDxe` 的 `skip_init` 仍为 `1` | 修补 `UFSDxe` 的 `skip_init` 分支以执行完整 UFS 冷启动初始化 |
| Linux 无法挂载 `super:esp` 或启动失败 | 4096 B UFS 扇区直接挂载 512 B FAT32，或缺少 `DM_LINEAR` / `EROFS` | 使用 `losetup -b 512` 挂载 `super:esp`（参考 `blanc-mount-esp`），核对内核 defconfig |
| Linux 7.4+ 上 Waydroid 无法启动容器 | 上游 Linux 7.4 已移除旧 C Binder 选项 | 开启 `CONFIG_RUST=y` 与 `CONFIG_ANDROID_BINDER_IPC_RUST=y` |
| 升级 Android 镜像后 `SurfaceFlinger` 无限 `SIGABRT` | 容器运行时直接执行了 `waydroid init -f`，清空了 `waydroid_base.prop` 与 LXC include | 始终通过 `robot-waydroid-configure` 更新（先停容器 → `init` → 重写并校验配置 → 再启动） |
| Android 画面发虚或触控坐标偏移 | `robot-wm` 输出 `scale != 1.0`，或 `BlancHwc2` 尺寸与 `robot-wm` 不一致 | 强制锁定 `configured_scale = 1.0f`，确保 `BlancHwc2` 宽高/方向与 `robot-wm` 1:1 对齐 |
| 相机报 `-16 EBUSY` 无法打开 | HAL 或桥接进程内直接加载了 `libcamera.so` / 打开 `/dev/media0` 与 WirePlumber 抢占 | 统一经由 PipeWire `libcamera_input.*`（`camera.sock`）采集视频帧 |
| Android 蓝牙开关无法打开 | 宿主 `bluetooth.service`（或 WirePlumber D-Bus 拉起）抢占 `hci0` | 确保 `robot-bt-hci.service` 在 `waydroid-container.service` 之前启动并运行时屏蔽 `bluetooth.service` |
| 镜像新增硬件特性后 Android 未生效 | `/var/lib/waydroid/data/system/package_cache` 残留旧缓存 | 容器停止状态下清空 `package_cache`（`robot-waydroid-configure` 已自动处理） |
