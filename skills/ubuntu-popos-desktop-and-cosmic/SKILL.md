---
name: ubuntu-popos-desktop-and-cosmic
description: Customize desktop environments (gnome, cosmic, kde-plasma, xfce, mate, cinnamon, budgie, lxqt, lxde), Pop!_OS repositories and upgrade-safe APT pinning, popos-migrate-branding, Snap-blocking rules, browsers (Helium default, Brave, LibreWolf, Mozilla Firefox, Pop Firefox), Pacstall, and build hooks in ubuntu-vanilla-build.
---

# Desktop Environments, Pop!_OS COSMIC, Browsers & Hooks (`ubuntu-vanilla-build`)

Configure desktop stacks, Pop!_OS repository pinning, Snap-blocking rules, third-party browsers, and build hooks in `ubuntu-vanilla-build`.

## Snap-Free Guarantee (`block_snapd`)

Every Ubuntu and Pop!_OS image blocks `snapd`, `gnome-software-plugin-snap`, and `plasma-discover-backend-snap` via `/etc/apt/preferences.d/no-snap.pref` (`Pin-Priority: -1`) and pre-configures **Flatpak + Flathub** (`gnome-software-plugin-flatpak` or `plasma-discover-backend-flatpak`).

## Desktop Environments (`--desktop=`)

- **`gnome`**: `vanilla-gnome-desktop` + `gnome-console` (`--no-install-recommends` by default, or enable recommends via `TARGET_GNOME_INSTALL_RECOMMENDS=1`).
- **`cosmic`** (**Pop!_OS builders only**): Full System76 COSMIC desktop stack (`pop-de-cosmic`, `cosmic-*`, `pop-pipewire`, `pop-theme`, `pop-wallpapers`, `system76-power`, `system76-scheduler`) without `pop-server`/`dracut` or `pop-installer`. Uses `/usr/local/bin/install-system` with GRUB (512 MB ESP).
- **`kde-plasma`**: `kde-standard` (default), `kde-plasma-desktop`, or `kde-full` (`--kde=`); SDDM with Breeze theme.
- **`xfce`**, **`mate`** (`--mate=full|core`, `--mate-extras`), **`cinnamon`**, **`budgie`**, **`lxde`**: Uses `lightdm` + `slick-greeter`, `pipewire-pulse`, and `wireplumber`.
- **`lxqt`**: `lxqt` + `sddm` + `xorg`.

## Pop!_OS Architecture & `popos-migrate-branding`

- Pop!_OS builds (`scripts/build-popos*.sh`) combine standard Ubuntu `base-files` and `ubuntu.sources` with `https://apt.pop-os.org/` (`release`, `proprietary`, `release-ubuntu`).
- `/etc/apt/preferences.d/pop-os-release` pins Pop!_OS aesthetic, COSMIC, System76 kernel/driver, and native app packages to `1001` while blocking intrusive Ubuntu-replacing packages (`pop-default-settings*`, `pop-server`, `pop-desktop`, `systemd*`, `dracut*` from `o=pop-os-release`) at `-1`.
- Every Pop!_OS build installs `/usr/local/bin/popos-migrate-branding` (`scripts/popos-migrate-branding`) so users can switch `/etc/os-release`, `/etc/lsb-release`, `/etc/issue`, and MOTD to Pop!_OS identity via `dpkg-divert` (`--status`, `--revert`, `--skip-upgrade`).

## Browsers, Pacstall & Build Hooks

- **Browsers** (desktop profile):
  - **Helium** (`helium-bin` via `helium.list`) is enabled by default (`--no-helium` to skip).
  - **Brave** (`--brave=none|release|origin`), **LibreWolf** (`--librewolf`), **Mozilla Firefox** (`packages.mozilla.org` deb822 `.sources`, `--firefox`, `--firefox-esr`, `--thunderbird`), and **Pop!_OS Firefox** (`--firefox-popos` on Pop!_OS builders).
- **Pacstall**: Enabled by default on `desktop`/`cli` (`--no-pacstall` to skip; off by default on `tiny`).
- **Build Hooks (`scripts/hooks/`)**:
  - `scripts/hooks/pre-chroot/*.sh`: Runs on host after `debootstrap` (receives `$WORKSPACE_CHROOT`).
  - `scripts/hooks/chroot/*.sh`: Runs inside chroot after `customize_image`.
