---
name: ubuntu-popos-tiny-core-mode
description: Build and operate the Tiny Core-inspired ultra-minimal CLI profile (--profile=tiny) for Ubuntu and Pop!_OS (amd64 and arm64) using dpkg path-exclude stripping, toram RAM boot, tce-load/tc-pkg on-demand APT packages, tce-ab, and filetool mydata.tgz persistence.
---

# Tiny Core-Style Ubuntu & Pop!_OS CLI Mode (`--profile=tiny`)

Build and operate ultra-compact Ubuntu and Pop!_OS CLI ISOs and disk images (`scripts/lib/tiny.sh`) across `amd64` and `arm64`.

## Building Locally

```bash
# Ubuntu 24.04 Tiny CLI ISO (amd64, xz compressed, toram + standard live entries)
./scripts/build.sh --advanced --no-interactive --release=noble --arch=amd64 --profile=tiny --kernel=generic -

# Pop!_OS 24.04 Tiny CLI ISO (arm64 UEFI)
./scripts/build-popos.sh --advanced --no-interactive --release=noble --arch=arm64 --profile=tiny --kernel=generic -

# Ubuntu Tiny Removable USB image (8 GB default, min 4 GB)
./scripts/build-removable.sh --advanced --no-interactive --release=noble --arch=amd64 --profile=tiny --disk-size=8 -
```

## Size-Stripping Architecture (`scripts/lib/tiny.sh`)

- **APT & `dpkg` Exclusions**: Skips `ubuntu-standard`, `linux-firmware` (at build time via `--no-install-recommends`), `man-db`, and `info`; enforces `APT::Install-Recommends "false"` and `/etc/dpkg/dpkg.cfg.d/01-tiny-nodoc` `path-exclude` rules for `/usr/share/man/*`, `/usr/share/doc/*` (retaining `copyright`), `/usr/share/info/*`, and `/var/lib/apt/lists/*`.
- **Initramfs & SquashFS Compression**: Compresses `initrd` and `filesystem.squashfs` with `xz` (`-Xbcj x86` on `amd64`, `-Xbcj arm` on `arm64`).
- **Dual GRUB Entries**: Provides both **Standard Live Mode** and **Tiny Core RAM Mode (`boot=casper toram`)**.

## Runtime Tools Inside the Booted System

- **`tce-load` (`tc-pkg`)**:
  - `tce-load -wi <pkg...>`: Runs `apt-get update` if lists are empty, downloads and installs `.deb` packages into persistent `tce/optional` (or `/var/cache/tce/optional`), records `<pkg>` in `/etc/tce/onboot.lst`, and clears `/var/lib/apt/lists/*` in `toram` mode.
  - `tce-load -w <pkg...>` / `-i <pkg...>` / `-s <query>` / `-l`: Download-only, offline cache install, search, and list.
  - `tce-load --firmware`: Installs `linux-firmware` on demand for Wi-Fi/GPU hardware.
  - `tce-load --clean-ram`: Purges APT lists and cache from RAM.
- **`tce-ab`**: Interactive terminal application browser.
- **`filetool` (`filetool.sh`) + `uvb-tiny-restore.service`**:
  - Backs up paths listed in `/opt/.filetool.lst` (excluding `/opt/.xfiletool.lst`) into `mydata.tgz` on any partition labeled `TCE`, `PERSIST`, or `writable` (`sudo filetool -b`).
  - Automatically restores `mydata.tgz` and replays cached `tce/optional/*.deb` packages on boot.
- **MOTD**: `/etc/profile.d/98-uvb-tiny-motd.sh` displays boot mode (`RAM [toram]`, `Live Media`, or `Disk`), kernel, RAM usage, rootfs usage, IPv4, and quick commands.
