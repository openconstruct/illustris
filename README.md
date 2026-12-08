# Illustris OS

> [!CAUTION]
> **VERY ALPHA — DO NOT INSTALL.**
> This is a work-in-progress build tree, not a release. The installer **wipes the whole disk you
> pick**, boot security is incomplete, and things are known to be broken. There are no ISOs,
> no support and no upgrade path. Use it only in a VM, or on a machine you are prepared to erase.

Illustris OS is a Debian 13 (trixie) amd64 distribution with the Luxe desktop (X11/Openbox),
built with live-build. It produces one UEFI ISO: a live session (Luxe desktop, autologin) plus a
text-mode debian-installer.

## Layout

| Path | What |
| --- | --- |
| `build/auto/` | `config` holds every `lb config` option; `build` wraps `lb build` (umask 022, writes `build.log`). |
| `build/config/package-lists/illustris.list.chroot` | Package manifest. Recommends are off (`--apt-recommends false`), so every requirement is listed. |
| `build/config/packages.chroot/` | Luxe desktop `.deb`s. **Not in git** — see below. |
| `build/config/includes.chroot/` | Files placed in the image (system policy, third-party repo definitions, branding, installer scripts). |
| `build/config/hooks/normal/0*.hook.chroot` | Build-time hooks: locales, services, stable fallback kernel, theme defaults. |
| `build/config/includes.installer/preseed.cfg` | Installer preseed: GPT, 1 GiB ESP, 3 GiB rescue partition, XFS root, no swap. |
| `repos/` | Third-party APT repo manifest (`repos.tsv`) and the generator for their keyrings and `.sources` files. |
| `tools/` | VM test harness and the recommends audit. |

## Building

Requires a Debian 13 host with `live-build`, run as root.

1. Put the Luxe desktop `.deb`s in `build/config/packages.chroot/`. They are not in this
   repository; they will come from the Illustris apt repo once it exists.
2. Build:

```
cd build
sudo lb clean
sudo ./auto/build          # -> build/illustris-dogfood-amd64.hybrid.iso, log in build/build.log
```

`sudo lb clean --purge` also drops the package cache. Keep `build/config/` world-readable
(directories 755, files 644): live-build copies includes without preserving their modes.

Refreshing third-party repo keys: `repos/build-repos.sh build/config/includes.chroot`.

## Testing

```
tools/vm-test.sh [ISO] [RAM_MB]  # boots the ISO in QEMU/KVM (UEFI, no root), runs tools/live-checks.sh
tools/audit-recommends.sh        # lists recommends dropped by apt-recommends=false; review after each build
```

`vm-test.sh` boots with the ISO's own boot-menu parameters, prints PASS/FAIL per check, RAM used and
boot time, and exits non-zero on any failure. `EXTRA_APPEND="..."` adds kernel parameters, to try a
fix before rebuilding. Add a check to `tools/live-checks.sh` for every bug fixed.

Needs `qemu-system-x86_64`, `ovmf` and `7zip` (`7z`).

## What is implemented

- Kernel from trixie-backports (pinned for `linux-image-*` only); a stable Debian kernel is installed alongside as a fallback.
- systemd-boot as the boot manager on installed systems, with GRUB left installed as a fallback. `editor no`.
- XFS root (`noatime`), 1 GiB ESP, no disk swap; zram (RAM/4, zstd), `vm.page-cluster=0`.
- On-disk rescue: a 3 GiB `ILLRESCUE` partition holding the live Luxe system, with its own systemd-boot
  entry that boots even when the root filesystem is damaged. Rescue autologins as the installed admin;
  sudo/polkit need that admin's password (`illustris-rescue-sync` after changing it).
- No root password; the first user is the admin (sudo group).
- systemd-oomd, MGLRU, BFQ on rotational disks / none on flash, 256M journal, core dumps off.
- IPv6 off by default via kernel parameter `ipv6.disable=1`.
- unattended-upgrades limited to `trixie-security`, no auto-reboot or removals.
- TLP performance governor on AC; preload and full hugepages only with 4 GB+ RAM (`illustris-memgate.service`).
- LuxeDM display manager, Tokyo Night dark theme default, top-10 locales, all non-free firmware + microcode.
- 77 third-party APT repos shipped **disabled** (`Enabled: no`), each with its own keyring, for opt-in later.

## Known problems / not done

- **IPv6 fix not yet built or tested.** The `ipv6.disable=1` change is in the config but no ISO has
  been built with it; the installed-system part (`late.sh`) only runs during a real install.
- The "Install Illustris OS" launcher in the live session (kexec into the installer) is untested. Install from the boot menu.
- Secure Boot with systemd-boot is untested. No firmware password or disk encryption, so rescue protection is weak.
- The rescue system has no update mechanism yet.
- The 4 GB gate is automatic, not an installer question. IPv6 is not offered as an installer question either.
- `/etc/os-release` still says Debian (changing `ID` breaks shim/GRUB EFI paths).
- LuxeDM's welcome message still says "Welcome to Lumen".
- `shim-signed` and `grub-efi-amd64-signed` stay in the live image: removing them fires systemd-boot's
  trigger, which fails without an ESP.

## Third-party repos

Excluded because Debian 13's apt rejects their signing: Keybase, Dropbox, SoftMaker, Jagex
(SHA1-bound keys), VideoLAN libdvdcss (binary detached signature). Not included: PyTorch (pip,
not apt), Insomnia (empty repo), ROCm TheRock (unsigned nightlies).
