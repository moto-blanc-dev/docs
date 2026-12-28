#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

if ! command -v fastboot >/dev/null 2>&1; then
  echo "ERROR: 'fastboot' not found in PATH. Install Android SDK Platform-Tools." >&2
  exit 1
fi

REQUIRED_IMAGES=(
  avb_pkmd.bin
  vbmeta_disabled.img
  vbmeta_system.img
  boot.img
  recovery.img
)

for img in "${REQUIRED_IMAGES[@]}"; do
  if [ ! -f "$img" ]; then
    echo "ERROR: Missing required file: $SCRIPT_DIR/$img" >&2
    exit 1
  fi
done

if [ "${1:-}" != "--skip-verify" ] && [ -f "SHA256SUMS.txt" ]; then
  echo "==> Verifying first-flash checksums..."
  for img in "${REQUIRED_IMAGES[@]}"; do
    if command -v sha256sum >/dev/null 2>&1; then
      grep -E "  ${img}\$" SHA256SUMS.txt | sha256sum -c -
    elif command -v shasum >/dev/null 2>&1; then
      grep -E "  ${img}\$" SHA256SUMS.txt | shasum -a 256 -c -
    fi
  done
fi

echo "==> Checking fastboot device..."
if ! fastboot devices | grep -q 'fastboot'; then
  echo "ERROR: No fastboot device detected. Boot into bootloader fastboot mode first." >&2
  exit 1
fi

SLOT_RAW="$(fastboot getvar current-slot 2>&1 || true)"
SLOT="$(printf '%s\n' "$SLOT_RAW" | awk -F': ' '/current-slot:/ {print $2}' | tr -d '\r ' | tail -n1)"
if [ "$SLOT" != "a" ] && [ "$SLOT" != "b" ]; then
  echo "ERROR: Could not determine active slot (got: '${SLOT:-empty}')." >&2
  exit 1
fi
OTHER_SLOT=$([ "$SLOT" = "a" ] && echo "b" || echo "a")
echo "==> Active slot: _${SLOT} (inactive slot: _${OTHER_SLOT})"

echo "==> Flashing avb_custom_key (avb_pkmd.bin)..."
fastboot flash avb_custom_key avb_pkmd.bin

echo "==> Flashing vbmeta (flags=3) to BOTH slots (_${SLOT} and _${OTHER_SLOT}) so A/B sideload slot switch boots cleanly..."
fastboot --disable-verity --disable-verification flash "vbmeta_${SLOT}" vbmeta_disabled.img
fastboot --disable-verity --disable-verification flash "vbmeta_${OTHER_SLOT}" vbmeta_disabled.img

echo "==> Flashing vbmeta_system, GKI 6.12 boot, and touch-enabled PixelOS 17 recovery to slot _${SLOT}..."
fastboot flash "vbmeta_system_${SLOT}" vbmeta_system.img
fastboot flash "boot_${SLOT}" boot.img
fastboot flash "recovery_${SLOT}" recovery.img

echo "==> Rebooting into PixelOS 17 Recovery..."
fastboot reboot recovery
echo "==> Done! In PixelOS Recovery (touch enabled):"
echo "    1. First-time clean install ONLY: Factory reset -> Format data/factory reset"
echo "    2. Apply update -> Apply from ADB"
echo "    3. Run: adb sideload PixelOS_blanc-17.2-20261228-1122.zip"
echo "    4. Choose No on add-ons prompt, then Reboot system now"
