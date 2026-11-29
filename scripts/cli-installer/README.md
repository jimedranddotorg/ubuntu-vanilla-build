# Unofficial CLI Installer

A self-contained Bash installer (`scripts/cli-installer/install-system`) that mirrors the Calamares module sequence (`scripts/calamares/settings.conf`) from a terminal for Ubuntu and Pop!_OS ISOs.

Every ISO built by `scripts/build.sh` and `scripts/build-popos.sh` installs this script at `/usr/local/bin/install-system`.

## Usage on a Live ISO

Run from a TTY or terminal on the booted live media:

```bash
sudo install-system [--tui | --cli | --no-color | --help]
```

To test a newer copy directly from a checkout:

```bash
chmod +x scripts/cli-installer/install-system
sudo ./scripts/cli-installer/install-system
```

At startup, the installer launches directly into the `whiptail`/`dialog` TUI wizard (with high-contrast Ubuntu or Pop!_OS theming, `<Back>` navigation, and a live installation gauge) or lets you switch to clean, structured CLI prompts.

## Navigation & Wizard Flow

- **7-Step Guided Wizard**:
  1. **Welcome & Interface** (`TUI` or `CLI`)
  2. **Language & Locale** (curated common UTF-8 locales up front + instant search/filter across all 100 locales from `scripts/calamares/i18n/SUPPORTED`)
  3. **Keyboard Layout** (auto-suggests layout from chosen locale; supports any XKB `layout` or `layout:variant`)
  4. **Timezone** (auto-detects current/country timezone and groups cities by geographic region)
  5. **Disk & Partitions** (select target drive first, then choose automatic GPT layout or manual `cfdisk` partitioning)
  6. **User Account & Hostname** (auto-suggests username from full name; validates hostname and password)
  7. **Review & Summary** (inspect all settings, jump back to edit any individual step, or confirm disk write)
- **Step Back Anywhere**: Choose `<Back>` in TUI dialogs or type `back` (`b`) at any CLI prompt to return to the previous step without losing your entries.

- **Locale & keyboard**: curated UTF-8 list synced with `scripts/calamares/i18n/SUPPORTED` and XKB layout configuration.
- **Timezone**: tries NTP via `timedatectl` when online, falls back offline.
- **Partitioning**:
  - *Erase disk (fixed default)*: GPT with 1 MiB `bios_grub` (`amd64` only) + 512 MiB FAT32 ESP + 4 GiB swap + selectable root (`/`) filesystem (`ext4`, `btrfs`, `xfs`, `ext3`, `ext2`, etc., depending on installed `mkfs.*` tools).
  - *Manual*: optionally launches `cfdisk`, then asks you to pick the root (`/`) partition (format as any available root filesystem or keep existing), EFI System Partition (`/boot/efi`), and optional swap partition.
- **Bootloader**: detects `amd64` vs `arm64` and Ubuntu (`--bootloader-id=ubuntu`) vs Pop!_OS (`--bootloader-id=pop`). Installs both UEFI (`x86_64-efi` / `arm64-efi`) and legacy BIOS (`i386-pc` on `amd64`).
- **Network**: writes Netplan config for NetworkManager if installed, or `systemd-networkd` DHCP otherwise.
- **Cleanup & Completion**: purges live-only packages (`calamares`, `casper`, etc.), removes `/usr/local/bin/install-system` and live-only SSH/banner files from the installed target, and prompts you to either **Restart Now** or **Continue Testing / Exploring** in the live session.

## Scope Limits

- **No LUKS encryption**: use Calamares on desktop ISOs if you need automated LUKS2 full-disk encryption.
- **No GeoIP / unattended mode**: every step asks on the TTY.
