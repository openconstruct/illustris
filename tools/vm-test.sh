#!/bin/sh
# Boot the live ISO in QEMU/KVM (UEFI) and run tools/live-checks.sh on the serial console.
# Usage: tools/vm-test.sh [ISO] [RAM_MB]     (no root needed; needs qemu-system-x86_64, ovmf, 7z)
# EXTRA_APPEND="..." adds kernel parameters (try a fix before rebuilding).
set -e
root=$(cd "$(dirname "$0")/.." && pwd)
iso=${1:-$root/build/illustris-dogfood-amd64.hybrid.iso}
ram=${2:-4096}
work=$(mktemp -d "${TMPDIR:-/tmp}/illustris-vm.XXXXXX"); trap 'kill $qpid 2>/dev/null; rm -rf "$work"' EXIT
7z e -y -o"$work" "$iso" 'live/vmlinuz-*' 'live/initrd.img-*' boot/grub/grub.cfg >/dev/null
k=$(ls "$work"/vmlinuz-* | head -1); i=$(ls "$work"/initrd.img-* | head -1)
# Boot with the ISO's own default live entry, minus quiet/findiso, plus a serial console.
append=$(awk '$1=="linux" && /boot=live/ {$1=$2=""; print; exit}' "$work/grub.cfg" | sed 's/findiso=[^ ]*//; s/\bquiet\b//; s/  */ /g; s/^ //; s/ $//')
[ -n "$append" ] || { echo "no live entry in grub.cfg" >&2; exit 1; }
echo "== append: $append"
append="$append ${EXTRA_APPEND:-} console=tty0 console=ttyS0,115200"
qemu-system-x86_64 -enable-kvm -cpu host -m "$ram" -smp 2 -machine q35 \
  -drive if=pflash,format=raw,readonly=on,file=/usr/share/OVMF/OVMF_CODE_4M.fd \
  -cdrom "$iso" -kernel "$k" -initrd "$i" -append "$append" \
  -display none -serial unix:"$work/serial.sock",server=on,wait=off \
  -nic user,model=virtio-net-pci -monitor none >"$work/qemu.log" 2>&1 &
qpid=$!
# Give the desktop session time to start before checking it.
python3 -I "$root/tools/vm-serial.py" "$work/serial.sock" "$root/tools/live-checks.sh" | tee "$work/out"
wait $qpid 2>/dev/null || true
p=$(grep -c '^PASS' "$work/out" || true); f=$(grep -c '^FAIL' "$work/out" || true)
echo "== $p passed, $f failed ($(basename "$iso"), ${ram} MB)"
[ "$f" = 0 ]
