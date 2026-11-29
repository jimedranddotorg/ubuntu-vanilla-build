# Ubuntu Vanilla ISO & Image Builder (No Snap)

[![skills.sh](https://skills.sh/b/jimedranddotorg/ubuntu-vanilla-build)](https://skills.sh/jimedranddotorg/ubuntu-vanilla-build)

Build bootable Ubuntu or Pop!_OS live ISOs and ready-to-boot disk images from a minimal `debootstrap` base, with `snapd` and Snap store plugins blocked by APT pinning (`Pin-Priority: -1`).

> [!NOTE]
> This project is part of jimedrand.org, an independent open-source effort maintained by [jimed-rand](https://github.com/jimed-rand) and contributors.

---

## Output Targets

Eight builder scripts under `scripts/` share common modules in `scripts/lib/`. Launch any script directly or run `./start-here.sh` from the repository root:

| Output | Ubuntu Builder | Pop!_OS Builder | Notes |
| --- | --- | --- | --- |
| Live ISO | `scripts/build.sh` | `scripts/build-popos.sh` | Hybrid BIOS+UEFI (`amd64`) or UEFI (`arm64`); includes Calamares (desktop) and `/usr/local/bin/install-system` |
| Cloud disk `.img` | `scripts/build-img.sh` | `scripts/build-popos-img.sh` | Raw GPT disk image with `cloud-init`, `growpart`, and serial console |
| VM disk image | `scripts/build-vm.sh` | `scripts/build-popos-vm.sh` | Raw `.img` plus QCOW2, VDI, VMDK, and VHDX exports via `qemu-img` |
| Removable disk `.img` | `scripts/build-removable.sh` | `scripts/build-popos-removable.sh` | Ready to flash onto USB/SD/CF media; NoCloud `growpart` root resize |

Every artifact is written with `.sha1` and `.sha256` checksum files, named `${TARGET_NAME:-<distro>-<version>-<desktop|cli>[-<kind>]-<arch>-<yymmdd-hhmmss>}` in your home directory (override with `UVB_OUTPUT_DIR`).

---

## Supported Releases and Architectures

### Releases

| Codename | Version | Ubuntu Support | Pop!_OS Support | Kernel Metapackage Suffix |
| --- | --- | --- | --- | --- |
| `noble` | 24.04 LTS | Yes | Yes | `-hwe-24.04` |
| `resolute` | 26.04 LTS | Yes | Yes | `-hwe-26.04` |
| `devel` | Rolling dev | Yes | No | none (`linux-generic` / `linux-lowlatency`) |

`jammy` (22.04 LTS) and Ubiquity have been removed. Passing `--release=jammy` or `--installer=ubiquity` exits with an error.

### Architectures (`--arch=amd64|arm64`)

Interactive builds ask for the CPU architecture right after the release choice (defaulting to the host's native architecture):

- **`amd64`**: Builds with `archive.ubuntu.com` (or `apt.pop-os.org/ubuntu` for Pop!_OS). Supports hybrid BIOS+UEFI or UEFI-only firmware. On `arm64` hosts (including Apple Silicon Macs), cross-building `amd64` uses QEMU user emulation (`qemu-x86_64-static`).
- **`arm64`**: Uses `ports.ubuntu.com/ubuntu-ports/` for the Ubuntu base (including Pop!_OS `arm64`, since `apt.pop-os.org/ubuntu` publishes `amd64` only while Pop!_OS `release`/`proprietary`/`release-ubuntu` publish `arm64`). ARM64 builds are **UEFI-only** (`--firmware=hybrid` is rejected). On `amd64` hosts (including Intel Macs), cross-building `arm64` uses QEMU user emulation (`qemu-aarch64-static`).

---

## Quick Start

### Requirements
- **Linux**: Ubuntu 24.04+ or Debian 12+ (Debian hosts need `ubuntu-archive-keyring`).
- **macOS (Intel `x86_64` & Apple Silicon `arm64`)**: Run `./start-here.sh` with [OrbStack](https://orbstack.dev/), Docker Desktop, [Colima](https://github.com/abiosoft/colima), or [Lima](https://lima-vm.io/) installed. `start-here.sh` automatically launches a privileged native-architecture Linux container/VM (`linux/amd64` on Intel Macs, `linux/arm64` on Apple Silicon Macs), keeps the chroot workspace on a Linux volume, uses QEMU user emulation for cross-architecture builds, and writes finished artifacts to `~/ubuntu-vanilla-build-out` (or `UVB_OUTPUT_DIR`).
- **Disk space**: At least 20 GB free for an ISO build, or `20 GB + disk size` for disk images. Concurrent multi-build via GNU `screen` requires at least `2x` that free space.
- **Privileges**: `sudo` access on Linux (or run as `root`).

### Run interactively
```bash
./start-here.sh
```

`start-here.sh` asks for the interface mode (clean CLI prompts or `whiptail`/`dialog` TUI), checks available disk space, optionally queues multiple builds in detached GNU `screen` sessions when free space is at least `2x` the single-build requirement, installs missing host dependencies, and invokes the selected builder.

### Build in GitHub Actions
- **Build Ubuntu / Pop!_OS Image** (`.github/workflows/build-image.yml`): Trigger via `workflow_dispatch` to select distro, output artifact, release, architecture (`ubuntu-24.04` for `amd64`, native `ubuntu-24.04-arm` for `arm64`), profile (`desktop`, `cli`, or `tiny`), desktop, kernel, browsers (`helium` on by default, `brave_channel`, `firefox_variant`, `librewolf`, `thunderbird`), and disk options.
- **Build Tiny CLI Image (Ubuntu / Pop!_OS)** (`.github/workflows/build-tiny.yml`): Dedicated `workflow_dispatch` workflow for building `--profile=tiny` images, supporting single targets or parallel matrix builds across `distro=both` (`ubuntu` + `popos`) and `arch=both` (`amd64` + `arm64`).

To invoke a builder directly:
```bash
cd scripts/
./build.sh -                  # Ubuntu ISO
./build-popos.sh -            # Pop!_OS ISO
./build-vm.sh -               # Ubuntu VM image
./build-removable.sh -        # Ubuntu USB/SD raw image
```

---

## Profiles, Desktops, and Packages

### Profiles (`--profile=desktop|cli|tiny`)
- **`desktop`** (default): Installs a desktop environment, Plymouth, Flatpak + Flathub, vendor browser APT repositories, and Calamares (for ISOs).
- **`cli`**: Installs a text-console system with `netplan.io` + `systemd-networkd` (or NetworkManager via `--network=network-manager`), no display server, no GUI browsers or browser repos, and no Calamares. CLI ISOs boot to TTY1 and include `/usr/local/bin/install-system` for installing to disk.
- **`tiny`** (**Tiny Core-style CLI**): Ultra-stripped text-console variant for both Ubuntu and Pop!_OS:
  - **Hybrid Boot (RAM + Standard)**: Live ISOs include both a **Standard Live Mode** entry (low-RAM friendly) and a **Tiny Core RAM Mode (`toram`)** entry in GRUB (loads the compressed SquashFS completely into RAM so the boot medium can be unplugged), plus `/usr/local/bin/install-system` for installing to disk.
  - **Aggressive Size Stripping**: Skips `ubuntu-standard`, `linux-firmware` (at build time via `--no-install-recommends`), `man-db`, and `info`; enforces `APT::Install-Recommends "false"` and `dpkg` `path-exclude` rules for `/usr/share/man`, `/usr/share/doc` (retaining `copyright`), `/usr/share/info`, and `/var/lib/apt/lists`; and compresses `initrd` and SquashFS with `xz`.
  - **Tiny Core Utilities**:
    - `tce-load` (`tc-pkg`) & `tce-ab`: On-demand APT/cache application loader and interactive app browser (`tce-load -wi <pkg>`, `tce-load -w <pkg>`, `tce-load -i <pkg>`, `tce-load -s <query>`, `tce-load --firmware`, `tce-load --clean-ram`) with `/etc/tce/onboot.lst` tracking.
    - `filetool` (`filetool.sh`): Persistence backup & restore utility (`sudo filetool -b`, `sudo filetool -r`, `filetool -d`, `filetool -s`) that archives paths in `/opt/.filetool.lst` (excluding `/opt/.xfiletool.lst`) to `mydata.tgz` on a partition labeled `TCE`, `PERSIST`, or `writable`, paired with `uvb-tiny-restore.service` for automatic boot-time restore.
    - **Tiny Core-style Status MOTD**: Login banner showing boot mode (`RAM [toram]`, `Live Media`, or `Disk`), kernel, live RAM usage, rootfs usage, IPv4 address, and quick commands.

### Desktop choices
- `gnome` (`vanilla-gnome-desktop` + `gnome-console`; `--no-install-recommends` by default, or enable recommends via prompt/`TARGET_GNOME_INSTALL_RECOMMENDS=1`; includes `gnome-software-plugin-flatpak`)
- `cosmic` (**Pop!_OS only**: full Pop!_OS COSMIC desktop stack via `pop-de-cosmic`, `cosmic-*`, `pop-pipewire`, `pop-theme`, `pop-wallpapers`, `system76-power`, `system76-scheduler`; on ISOs it skips `pop-installer` and Calamares and ships `/usr/local/bin/install-system` with GRUB as the default bootloader and a 512 MB ESP. Users who want COSMIC should use the Pop!_OS builders)
- `xfce` (Xubuntu-equivalent functional stack without `xubuntu-*` branding, `lightdm` + `slick-greeter`, `pipewire-pulse` + `wireplumber`, `labwc`)
- `kde-plasma` (`kde-standard`, `kde-plasma-desktop`, or `kde-full` via `--kde=`; SDDM pinned to Breeze; Discover Flatpak backend)
- `mate` (`mate-desktop-environment` or `mate-desktop-environment-core` via `--mate=full|core`, optional `--mate-extras`; `lightdm` + `slick-greeter`)
- `cinnamon`, `budgie`, `lxde` (`lightdm` + `slick-greeter`)
- `lxqt` (`lxqt` + `sddm` + `xorg`)

### Browsers, Pacstall, and Optional Tools
- **Browser APT sources** (desktop profile):
  - Helium (`helium.list`, `--helium` / `--no-helium`, default pre-installed `helium-bin`)
  - Brave (`brave-browser-release.sources`, `--brave=none|release|origin`, default `none`)
  - LibreWolf (`repo.librewolf.net` `.list`, `--librewolf` / `--no-librewolf`)
  - Mozilla Firefox (`packages.mozilla.org` deb822 `.sources` + `ppa:mozillateam/ppa`, `--firefox`, `--firefox-esr`, `--thunderbird`)
  - Pop!_OS native Firefox deb (`--firefox-popos` on Pop!_OS builders; verified from `apt.pop-os.org`, >10 MB, no `snapd` dependency)
- **Pacstall**: Installed by default (`--no-pacstall` to skip) by adding the Chaotic PPR APT repository (`https://pacstall.dev/q/ppr`) and installing `pacstall` via `apt-get`.
- **Optional pre-installs** (default off unless cloud image): `--fwupd`, `--openssh-server` (regenerates unique host keys on first boot), `--cockpit` (from `-backports`), `--ubuntu-studio` (desktop only), and `--system76-driver` (Pop!_OS only).

### Security: AppArmor to SELinux Migration (Installed Ubuntu Systems)
- Built Ubuntu ISOs and disk images always ship with standard **AppArmor** enabled so `casper`, `NetworkManager`, and desktop services run cleanly out of the box.
- Every Ubuntu build includes `scripts/ubuntu-selinux-migrate` at `/usr/local/bin/ubuntu-selinux-migrate` (Pop!_OS builds remain untouched). After installing Ubuntu to disk and booting into the installed system, run:
  ```bash
  sudo ubuntu-selinux-migrate
  sudo reboot
  ```
  The script updates the system, installs `selinux-basics`, `selinux-policy-default`, `selinux-utils`, `policycoreutils`, `checkpolicy`, `setools`, and `auditd`, configures `/etc/default/grub.d/60-selinux.cfg` (`apparmor=0 security=selinux`), safely disables AppArmor, and touches `/.autorelabel` so the next boot relabels the persistent filesystem in `permissive` mode. Afterward you can check `sestatus`, switch to enforcing with `sudo ubuntu-selinux-migrate --enforcing`, inspect state with `--status`, or revert cleanly to AppArmor with `--revert`.

---

## Pop!_OS Notes

- Repositories come from `https://apt.pop-os.org/` (`release`, `proprietary`, `release-ubuntu`; `apt-origin.pop-os.org` fallback per suite; staging excluded) alongside standard Ubuntu `ubuntu.sources`.
- **Ubuntu-behaving base + Pop!_OS aesthetic**: Pop!_OS builds keep standard Ubuntu `base-files`, `ubuntu.sources`, and `ubuntu-standard` behavior so `sudo apt update && sudo apt upgrade` behaves cleanly like Ubuntu and never fails for end users. Pop!_OS aesthetic packages — `pop-plymouth-theme` (`plymouth-theme-pop-basic`), `grub-theme-pop` (`pop-grub` on both live ISOs and installed systems for `amd64` and `arm64`), `GRUB_DISTRIBUTOR="Pop!_OS"`, and `pop-theme` + `pop-wallpapers` (desktop profiles) — are pre-configured across every desktop choice and CLI builds.
- **Upgrade-safe APT pinning**: `/etc/apt/preferences.d/pop-os-release` elevates only Pop!_OS aesthetic, COSMIC, System76 kernel/driver, and native app packages (`Pin-Priority: 1001`) while pinning intrusive Ubuntu-replacing packages (`pop-default-settings*`, `pop-server`, `pop-desktop`, `pop-container-*`, `ubuntu-minimal`, `ubuntu-standard`, `systemd*`, `udev*`, `dracut*` from `o=pop-os-release`) to `-1`.
- **Post-upgrade OS-identity migration (`/usr/local/bin/popos-migrate-branding`)**: Every Pop!_OS image ships `scripts/popos-migrate-branding` at `/usr/local/bin/popos-migrate-branding` (also usable standalone on a plain Ubuntu 24.04/26.04 install). Run `sudo popos-migrate-branding` after `apt upgrade` to switch `/etc/os-release`, `/etc/lsb-release`, `/etc/issue`, and MOTD to Pop!_OS identity via `dpkg-divert` without installing `pop-default-settings` (supports `--skip-upgrade`, `--no-desktop-theme`, `--status`, and `--revert`).
- `linux-system76` (`--kernel=system76`, default on `amd64`) is `amd64`-only; `arm64` Pop!_OS builds use Ubuntu HWE `generic` or `lowlatency`.
- **COSMIC desktop (`--desktop=cosmic`)**: installs the full Pop!_OS COSMIC desktop stack without `pop-server`/`dracut`, `pop-installer`, or Calamares. Live ISOs use `/usr/local/bin/install-system` with GRUB (512 MB ESP) instead of `systemd-boot` or Calamares. On non-COSMIC `noble`/`resolute` builds, you can also install COSMIC afterward with `sudo apt update && sudo apt install cosmic-session greetd`.

---

## Unofficial CLI Installer (`/usr/local/bin/install-system`)

Every ISO ships `scripts/cli-installer/install-system` (titled **Unofficial CLI Installer**) at `/usr/local/bin/install-system`. It runs interactively on a TTY (either `whiptail`/`dialog` boxes or plain text prompts) and follows the Calamares module sequence in `scripts/calamares/settings.conf`:

1. Welcome & UI selection
2. Locale (`scripts/calamares/i18n/SUPPORTED` UTF-8 list) & keyboard layout
3. Timezone (attempts NTP sync via `timedatectl`, falls back offline)
4. Disk partitioning:
   - **Erase disk**: GPT with 1 MiB `bios_grub` (`amd64` only) + 512 MiB ESP + 4 GiB swap + ext4 root
   - **Manual**: launches `cfdisk` and lets you select partitions when multiple exist
5. User account & hostname
6. Unpack `/cdrom/casper/filesystem.squashfs`, configure `fstab`, locale, initramfs, GRUB (`x86_64-efi` + `i386-pc` on `amd64`; `arm64-efi` on `arm64`; `--bootloader-id=pop` on Pop!_OS), strip live packages, reboot.

LUKS encryption is not included in `install-system`; use Calamares on desktop ISOs if you want automated LUKS2 partitioning. See [scripts/cli-installer/README.md](scripts/cli-installer/README.md).

---

## Interface, GNU `screen`, and Advanced Mode

### UI and Logs
- `--ui=cli|tui`: Choose clean ANSI terminal prompts (default) or `whiptail`/`dialog` TUI menus.
- `--no-color` (or `NO_COLOR=1`): Disable all ANSI colors (auto-disabled when not on a TTY or `TERM=dumb`).

### GNU `screen` and Multi-Build
- Pass `--screen` to detach a single build into a GNU `screen` session (logs to `~/uvb-logs/`).
- Pass `--multi-build` to `start-here.sh` (or pick multi-build interactively) to queue multiple builds in parallel `screen` sessions with isolated workspaces and APT caches. Multi-build is enabled only when free disk space is at least `2x` the single-build requirement; otherwise only a single detached `screen` session or foreground run is offered.

### Advanced Mode (`--advanced`)
`--advanced` (or `ADVANCED_MODE=1`) enables:
1. **Config files**: Auto-loads `scripts/build*.cfg` or `--config=FILE` (see `scripts/build.cfg.example`), or generate one with `--generate-config`.
2. **Workspace preservation**: Keeps `<workspace>` intact on failure or Ctrl+C so individual stages (`setup_host`, `debootstrap`, `run_chroot`, `build_iso`, `build_disk_image`) can be re-run without re-bootstrapping.
3. **Persistent APT cache**: Bind-mounts `~/.cache/ubuntu-vanilla-build/apt-cache` (or `popos-vanilla-build`) into the chroot.
4. **Unattended builds**: `--no-interactive` combined with `--locale` and `--keyboard-layout`.

Configuration precedence: **CLI flags > config file > environment variables > interactive prompts > defaults**.

---

## Build Hooks (Modloader)

Place executable `*.sh` scripts in `scripts/hooks/pre-chroot/` (runs on host after `debootstrap` with `WORKSPACE_CHROOT`) or `scripts/hooks/chroot/` (runs inside chroot after `customize_image`). Scripts run in sorted filename order and receive all `TARGET_*` variables. Override the directory with `--hooks-dir=PATH`. See [scripts/hooks/README.md](scripts/hooks/README.md).

---

## Common CLI Examples

```bash
# Ubuntu 24.04 GNOME ISO (amd64)
./scripts/build.sh --release=noble --arch=amd64 --kernel=generic -

# Ubuntu rolling devel CLI-only ISO (arm64) using TUI
./scripts/build.sh --release=devel --arch=arm64 --profile=cli --kernel=generic --ui=tui -

# Pop!_OS 26.04 XFCE VM image with native Pop Firefox and QCOW2+VDI exports
./scripts/build-popos-vm.sh --release=resolute --arch=amd64 --kernel=system76 \
    --desktop=xfce --firefox-popos --formats=qcow2,vdi -

# Ubuntu 24.04 removable USB image (16 GB, hybrid BIOS+UEFI, baked user)
./scripts/build-removable.sh --release=noble --arch=amd64 --kernel=generic \
    --firmware=hybrid --disk-size=16 --user-mode=build --username=alice --password='secret' -

# Unattended build from config inside GNU screen
./scripts/build.sh --advanced --config=scripts/build.cfg --no-interactive --screen -
```

---

## Verification

Verify generated checksums and test boot images in QEMU:

```bash
sha256sum -c <artifact>.sha256
qemu-system-x86_64 -cdrom <ubuntu.iso> -m 4096 -enable-kvm
```

---

## Agent Skills for Local Machine Builds (`skills.sh`)

This repository ships 4 modular agent skills under `skills/` so coding agents (Claude Code, OpenCode, Codex, Cursor, Gemini CLI, etc.) can run and troubleshoot local builds directly on your machine:

| Skill | Purpose |
| --- | --- |
| [`ubuntu-popos-live-builder`](./skills/ubuntu-popos-live-builder/SKILL.md) | Root orchestrator for local host preflight, disk space checks, interactive/`--advanced` builds, macOS container/VM support, GNU `screen` queues, and QEMU verification. |
| [`ubuntu-popos-desktop-and-cosmic`](./skills/ubuntu-popos-desktop-and-cosmic/SKILL.md) | Configures DEs, Pop!_OS COSMIC, upgrade-safe Pop!_OS APT pinning, `popos-migrate-branding`, Snap-blocking rules, Helium/Brave/Firefox browsers, Pacstall, and build hooks. |
| [`ubuntu-popos-tiny-core-mode`](./skills/ubuntu-popos-tiny-core-mode/SKILL.md) | Builds and operates the Tiny Core-inspired `--profile=tiny` edition (`tce-load`, `tce-ab`, `filetool`, `toram` RAM boot). |
| [`ubuntu-popos-installers-and-security`](./skills/ubuntu-popos-installers-and-security/SKILL.md) | Configures `install-system`, `scripts/calamares*`, openSUSE-style Btrfs + Snapper, `ubuntu-selinux-migrate` (post-install AppArmor to SELinux migration), and disk image exports. |

Install all skills via `skills.sh`:
```bash
npx skills add jimedranddotorg/ubuntu-vanilla-build -g
```

---

## License

Licensed under **GNU General Public License v2.0**. See `LICENSE`.
