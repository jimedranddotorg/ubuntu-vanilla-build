---
name: ubuntu-popos-installers-and-security
description: Operate, customize, and validate the 7-step Unofficial CLI/TUI Offline Installer (scripts/cli-installer/install-system), Ubuntu and Pop!_OS Calamares configurations (scripts/calamares/ and scripts/calamares-popos/), openSUSE-style Btrfs subvolumes with Snapper, post-install SELinux migration (scripts/ubuntu-selinux-migrate), and Cloud/VM/Removable disk image builds.
---

# Offline Installers, Btrfs/Snapper, SELinux Migration & Disk Images (`ubuntu-vanilla-build`)

Manage target installation workflows, post-install SELinux migration, and disk image builders in `ubuntu-vanilla-build`.

## 1. Unofficial 7-Step CLI/TUI Offline Installer (`scripts/cli-installer/install-system`)

Installed at `/usr/local/bin/install-system` on every Ubuntu and Pop!_OS Live ISO:
- **7-Step Guided Wizard**: `<Back>` navigation at every step and Summary step-jump editing (Steps 2–6) across both `whiptail`/`dialog` TUI (with Ubuntu orange or Pop!_OS cyan theme) and plain CLI mode.
- **Storage & Btrfs**:
  - Automatic GPT (`1 MiB bios_grub [amd64] + 512 MiB ESP + 4 GiB swap + root`) or Manual (`cfdisk`).
  - Supports `ext4`, `btrfs`, `xfs`, `f2fs` plus **openSUSE-style Btrfs subvolumes (`@`, `@home`, `@snapshots`, `@var_log`, `@var_cache`) + Snapper**.
- **User, Shell & Bootloader**:
  - Login shell picker (`bash`, `zsh`, `fish`), Netplan configuration (`NetworkManager` or `systemd-networkd`), `update-initramfs -c -k all`, and GRUB (`x86_64-efi` + `i386-pc` on `amd64`; `arm64-efi` on `arm64`; `--bootloader-id=ubuntu` vs `--bootloader-id=pop`).

## 2. Calamares Graphical Installer (`scripts/calamares/` & `scripts/calamares-popos/`)

- Included on `desktop` Live ISOs (except `--desktop=cosmic`, which uses `install-system`).
- Mirrors the exact partition, locale (`i18n/SUPPORTED`), unpackfs (`/cdrom/casper/filesystem.squashfs`), bootloader, and live-package cleanup steps of `install-system`.

## 3. Post-Install AppArmor → SELinux Migration (`scripts/ubuntu-selinux-migrate`)

- Installed at `/usr/local/bin/ubuntu-selinux-migrate` on every Ubuntu ISO and disk image (Pop!_OS builds remain untouched).
- Built Ubuntu images ship with standard **AppArmor** enabled so live boot (`casper`), `NetworkManager`, and desktop sessions work out of the box.
- On an installed Ubuntu system, running `sudo ubuntu-selinux-migrate` updates packages, installs `selinux-basics`, `selinux-policy-default`, `selinux-utils`, `policycoreutils`, `checkpolicy`, `setools`, and `auditd`, writes `/etc/default/grub.d/60-selinux.cfg` (`apparmor=0 security=selinux`), disables AppArmor, and touches `/.autorelabel` for first-boot permissive relabeling (`--enforcing`, `--status`, `--revert`).

## 4. Validation Rules After Editing

1. Keep `SUPPORTED_LOCALES` in `scripts/cli-installer/install-system` synced with `scripts/calamares/i18n/SUPPORTED` and `scripts/calamares-popos/i18n/SUPPORTED`.
2. Keep every config key in `scripts/build.cfg.example` allowed in `load_config_file()` in `scripts/lib/common.sh`.
3. Run syntax and static analysis checks:
   ```bash
   bash -n start-here.sh scripts/lib/*.sh scripts/build*.sh scripts/cli-installer/install-system scripts/popos-migrate-branding scripts/ubuntu-selinux-migrate
   shellcheck -x -P scripts start-here.sh scripts/build*.sh scripts/cli-installer/install-system scripts/popos-migrate-branding scripts/ubuntu-selinux-migrate
   shellcheck -s bash -e SC2034 -x -P scripts/lib scripts/lib/*.sh
   ```
