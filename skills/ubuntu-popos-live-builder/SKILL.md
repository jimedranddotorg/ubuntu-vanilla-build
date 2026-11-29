---
name: ubuntu-popos-live-builder
description: Build, customize, resume, and verify Snap-free Vanilla Ubuntu and Pop!_OS Live ISOs, Cloud disk images (.img), VM images (.img + qcow2/vdi/vmdk/vhdx), and removable USB images (.img) locally on a user's machine (Linux or macOS via OrbStack/Docker/Lima) using ~/Git/ubuntu-vanilla-build (start-here.sh and scripts/build*.sh). Use whenever the user wants to build an Ubuntu or Pop!_OS ISO or disk image locally.
---

# Ubuntu & Pop!_OS Vanilla Local Builder (`ubuntu-vanilla-build`)

Drive **local-machine builds** of Snap-free Vanilla Ubuntu (`noble` 24.04 LTS, `resolute` 26.04 LTS, `devel`) and Pop!_OS (`noble`, `resolute`) Live ISOs, Cloud `.img` disk images, VM images (`qcow2`, `vdi`, `vmdk`, `vhdx`), and removable USB images across `amd64` and `arm64`.

## Sibling Specialist Skills

Load the matching companion skill when a request enters its branch:
- **Desktops, COSMIC, Pop!_OS Aesthetic, Browsers, Pacstall, Hooks**: [`ubuntu-popos-desktop-and-cosmic`](../ubuntu-popos-desktop-and-cosmic/SKILL.md)
- **Tiny Core-style CLI (`--profile=tiny`)**: [`ubuntu-popos-tiny-core-mode`](../ubuntu-popos-tiny-core-mode/SKILL.md)
- **Installers (`install-system`, `calamares`), Btrfs/Snapper, SELinux Migration (`ubuntu-selinux-migrate`), Disk Exports**: [`ubuntu-popos-installers-and-security`](../ubuntu-popos-installers-and-security/SKILL.md)

## Local Build Execution Workflow

### 1. Host & Storage Preflight (Read-Only First)
Check host OS, architecture, free disk space, and RAM before launching a build:

```bash
uname -s -m
cat /etc/os-release 2>/dev/null | grep -E '^(ID|ID_LIKE|PRETTY_NAME)=' || true
df -h / /var/cache "$HOME"
```

- **Disk space baseline**:
  - Live ISO: `>= 20 GB` free (`desktop`), `>= 12 GB` (`cli`), `>= 6 GB` (`tiny`).
  - Cloud / VM / Removable disk images: `>= 20 GB + disk_size_gb`.
- **Supported hosts**:
  - **Ubuntu / Debian Linux**: Native `debootstrap` + chroot build (`start-here.sh` installs missing host dependencies automatically).
  - **macOS (Intel `x86_64` & Apple Silicon `arm64`)**: Run `./start-here.sh` with OrbStack, Docker Desktop, Colima, or Lima; it automatically dispatches into a privileged Linux container/VM and writes finished artifacts to `~/ubuntu-vanilla-build-out` (or `UVB_OUTPUT_DIR`).
  - **Cross-architecture (`--arch=amd64|arm64`)**: Automatically uses `qemu-aarch64-static` or `qemu-x86_64-static` when target arch differs from host arch.

### 2. Choose Entrypoint & Flags

| Distro | Live ISO | Cloud `.img` | VM Image (`.img` + `qcow2`/`vdi`/`vmdk`/`vhdx`) | Removable USB `.img` |
| --- | --- | --- | --- | --- |
| **Ubuntu** | `scripts/build.sh` | `scripts/build-img.sh` | `scripts/build-vm.sh` | `scripts/build-removable.sh` |
| **Pop!_OS** | `scripts/build-popos.sh` | `scripts/build-popos-img.sh` | `scripts/build-popos-vm.sh` | `scripts/build-popos-removable.sh` |

Always inspect `./scripts/<builder>.sh --help` when checking exact flag names.

Common local build recipes:

```bash
# Guided interactive launcher (CLI or --ui=tui)
./start-here.sh

# Ubuntu 24.04 Vanilla GNOME Live ISO (amd64, Snap-free, Helium + Flatpak + Pacstall)
./scripts/build.sh --advanced --no-interactive --release=noble --arch=amd64 --profile=desktop --desktop=gnome --kernel=generic -

# Pop!_OS 24.04 COSMIC Desktop Live ISO (amd64, System76 kernel)
./scripts/build-popos.sh --advanced --no-interactive --release=noble --arch=amd64 --profile=desktop --desktop=cosmic --kernel=system76 -

# Pop!_OS 26.04 XFCE VM image with QCOW2 + VDI exports
./scripts/build-popos-vm.sh --advanced --no-interactive --release=resolute --arch=amd64 --desktop=xfce --formats=qcow2,vdi -

# Tiny Core-style Ubuntu CLI ISO (ultra-small, toram RAM mode + tce-load + filetool)
./scripts/build.sh --advanced --no-interactive --release=noble --arch=amd64 --profile=tiny --kernel=generic -
```

### 3. Long Builds, GNU `screen` & Resuming Stages
- Pass `--screen` (or `./start-here.sh --multi-build` when `>= 2x` disk space is free) to run builds in detached GNU `screen` sessions logging to `~/uvb-logs/`.
- Pass `--advanced` to preserve the chroot workspace and persistent APT cache (`~/.cache/ubuntu-vanilla-build/apt-cache`) and resume from a specific stage:
  ```bash
  # Stage order: setup_host -> debootstrap -> run_chroot -> build_iso (or build_disk_image)
  ./scripts/build.sh --advanced --config=scripts/build.cfg run_chroot - build_iso
  ```

### 4. Local Verification (Completion Criteria)
Verify every generated image locally:

```bash
sha256sum -c <artifact>.sha256
qemu-system-x86_64 -cdrom <output>.iso -m 4096 -enable-kvm
```
