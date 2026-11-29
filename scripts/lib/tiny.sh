#!/bin/bash
# Tiny Core-inspired CLI profile (--profile=tiny) for Ubuntu and Pop!_OS:
# - Aggressive dpkg/APT size stripping (no docs/manpages/info, no recommends,
#   linux-firmware skipped at build time and unblocked for on-demand install)
# - On-demand package loader (/usr/local/bin/tce-load & /usr/local/bin/tce-ab)
# - Persistence backup/restore utility (/usr/local/bin/filetool & filetool.sh)
# - Auto-restore systemd unit (uvb-tiny-restore.service)
# - Tiny Core-style status MOTD banner (/etc/profile.d/98-uvb-tiny-motd.sh)

function is_tiny_profile() {
    [[ "${TARGET_IMAGE_PROFILE:-desktop}" == "tiny" ]]
}

function is_cli_like_profile() {
    [[ "${TARGET_IMAGE_PROFILE:-desktop}" == "cli" || "${TARGET_IMAGE_PROFILE:-desktop}" == "tiny" ]]
}

function configure_tiny_chroot_policies() {
    is_tiny_profile || return 0
    echo "=====> Tiny profile: configuring dpkg nodoc exclusions, no-recommends APT policy, and build-time firmware block ..."

    install -d /etc/dpkg/dpkg.cfg.d /etc/apt/apt.conf.d /etc/apt/preferences.d /etc/initramfs-tools/conf.d

    cat <<'EOF' > /etc/dpkg/dpkg.cfg.d/01-uvb-tiny-nodoc
# Managed by ubuntu-vanilla-build (--profile=tiny)
path-exclude=/usr/share/man/*
path-exclude=/usr/share/groff/*
path-exclude=/usr/share/info/*
path-exclude=/usr/share/lintian/*
path-exclude=/usr/share/linda/*
path-exclude=/usr/share/doc/*
path-include=/usr/share/doc/*/copyright
EOF

    cat <<'EOF' > /etc/apt/apt.conf.d/99-uvb-tiny-norecommends
// Managed by ubuntu-vanilla-build (--profile=tiny)
APT::Install-Recommends "false";
APT::Install-Suggests "false";
EOF

    cat <<'EOF' > /etc/apt/preferences.d/tiny-nofirmware-build.pref
# Build-time block for --profile=tiny to keep the base image ultra-compact.
# Removed in finish_up so 'tce-load --firmware' or 'apt install linux-firmware' works at runtime.
Package: linux-firmware intel-microcode amd64-microcode man-db manpages manpages-dev info popularity-contest
Pin: release *
Pin-Priority: -1
EOF

    cat <<'EOF' > /etc/initramfs-tools/conf.d/uvb-tiny-xz.conf
COMPRESS=xz
EOF
}

function unblock_tiny_build_pins() {
    rm -f /etc/apt/preferences.d/tiny-nofirmware-build.pref
}

function install_tiny_kernel() {
    local meta_pkg="${1:-$TARGET_KERNEL_PACKAGE}"
    echo "=====> Tiny profile: resolving kernel image & modules from '${meta_pkg}' (skipping linux-firmware & linux-headers) ..."

    # Walk up to 3 levels of Depends from $meta_pkg to find concrete versioned
    # linux-image-<abi> and linux-modules(-extra)-<abi> packages, avoiding the
    # top-level metapackage wrapper that hard-Depends on linux-firmware and linux-headers.
    local -a queue=("$meta_pkg")
    local -a seen=()
    local -a k_pkgs=()
    local depth=0 cur dep s

    while (( depth < 4 && ${#queue[@]} > 0 )); do
        local -a next_queue=()
        for cur in "${queue[@]}"; do
            seen+=("$cur")
            while IFS= read -r dep; do
                [[ -n "$dep" ]] || continue
                if [[ "$dep" =~ ^linux-(image|modules|modules-extra)-[0-9] ]]; then
                    local already=0
                    for s in "${k_pkgs[@]+"${k_pkgs[@]}"}"; do
                        [[ "$s" == "$dep" ]] && { already=1; break; }
                    done
                    (( already == 0 )) && k_pkgs+=("$dep")
                elif [[ "$dep" =~ ^linux-(image|generic|lowlatency|system76|virtual) ]]; then
                    local visited=0
                    for s in "${seen[@]+"${seen[@]}"}" "${next_queue[@]+"${next_queue[@]}"}"; do
                        [[ "$s" == "$dep" ]] && { visited=1; break; }
                    done
                    (( visited == 0 )) && next_queue+=("$dep")
                fi
            done < <(apt-cache depends "$cur" 2>/dev/null | awk '/^[[:space:]]*Depends:/ {print $2}' | sed 's/^<//; s/>$//')
        done
        queue=("${next_queue[@]+"${next_queue[@]}"}")
        depth=$(( depth + 1 ))
    done

    if (( ${#k_pkgs[@]} > 0 )); then
        echo "=====> Tiny profile: installing resolved kernel packages: ${k_pkgs[*]}"
        apt-get install -y --no-install-recommends "${k_pkgs[@]}"
    else
        echo "  WARN  Could not resolve versioned linux-image-* from '${meta_pkg}'; unblocking firmware pin for fallback install." >&2
        unblock_tiny_build_pins
        apt-get install -y --no-install-recommends "$meta_pkg"
    fi

    if command -v update-initramfs >/dev/null 2>&1; then
        local k kver
        for k in /boot/vmlinuz-*; do
            [[ -e "$k" ]] || continue
            kver="${k##*/vmlinuz-}"
            if [[ ! -f "/boot/initrd.img-${kver}" ]]; then
                echo "=====> Tiny profile: generating initramfs for kernel ${kver} ..."
                update-initramfs -c -k "$kver" || update-initramfs -u -k "$kver" || true
            fi
        done
    fi
}

function install_tiny_core_suite() {
    is_tiny_profile || return 0
    echo "=====> Tiny profile: installing tce-load, tce-ab, filetool, and Tiny Core MOTD ..."

    install -d /usr/local/bin /etc/tce /var/cache/tce/optional /opt /etc/profile.d /etc/systemd/system

    if [[ ! -f /etc/tce/onboot.lst ]]; then
        cat <<'EOF' > /etc/tce/onboot.lst
# Packages listed here (one per line) are re-installed on boot when cached
# .deb files exist in the persistent tce/optional directory.
EOF
    fi

    if [[ ! -f /opt/.filetool.lst ]]; then
        cat <<'EOF' > /opt/.filetool.lst
# Paths relative to / to persist across reboots with 'sudo filetool -b'
home
opt/.filetool.lst
opt/.xfiletool.lst
etc/tce
etc/hostname
etc/hosts
etc/passwd
etc/group
etc/shadow
etc/gshadow
etc/sudoers.d
etc/netplan
etc/ssh
EOF
    fi

    if [[ ! -f /opt/.xfiletool.lst ]]; then
        cat <<'EOF' > /opt/.xfiletool.lst
.cache
Trash
*.tmp
*.swp
lost+found
EOF
    fi

    # 1) /usr/local/bin/tce-load
    cat <<'EOF' > /usr/local/bin/tce-load
#!/usr/bin/env bash
# tce-load — Tiny Core-inspired on-demand package loader for Ubuntu & Pop!_OS
set -euo pipefail

ONBOOT_LIST="/etc/tce/onboot.lst"
TCE_CACHE_DIR="/var/cache/tce/optional"

find_persist_tce_dir() {
    local dev mnt
    for label in TCE PERSIST casper-rw writable; do
        dev="$(blkid -L "$label" 2>/dev/null || true)"
        if [[ -n "$dev" ]]; then
            mnt="$(findmnt -rn -S "$dev" -o TARGET 2>/dev/null || true)"
            if [[ -n "$mnt" && -d "$mnt" ]]; then
                mkdir -p "$mnt/tce/optional" 2>/dev/null || true
                echo "$mnt/tce/optional"
                return 0
            fi
        fi
    done
    mkdir -p "$TCE_CACHE_DIR" 2>/dev/null || true
    echo "$TCE_CACHE_DIR"
}

need_root() {
    if [[ "$(id -u)" -ne 0 ]]; then
        exec sudo "$0" "$@"
    fi
}

ensure_apt_lists() {
    if ! find /var/lib/apt/lists -maxdepth 1 -type f \( -name '*Packages*' -o -name '*InRelease*' \) 2>/dev/null | grep -q .; then
        echo "==> Refreshing APT package lists (on-demand) ..."
        apt-get update
    fi
}

record_onboot() {
    local pkg="$1"
    install -d /etc/tce
    touch "$ONBOOT_LIST"
    if ! grep -qxF "$pkg" "$ONBOOT_LIST" 2>/dev/null; then
        echo "$pkg" >> "$ONBOOT_LIST"
    fi
}

usage() {
    cat <<'HELP'
tce-load — Tiny Core-style On-Demand Package Loader (APT + Local Cache)

USAGE
  tce-load -wi <pkg...>       Download & install package(s) on-demand (records in onboot.lst)
  tce-load -w  <pkg...>       Download package .deb(s) into tce/optional cache only
  tce-load -i  <pkg...>       Install package(s) offline from cached tce/optional .deb(s)
  tce-load -s  <query>        Search available packages in APT repositories
  tce-load -l                 List onboot.lst packages and cached .deb archives
  tce-load --firmware         Install linux-firmware for bare-metal Wi-Fi/GPU hardware
  tce-load --clean-ram        Remove /var/lib/apt/lists & apt cache to reclaim RAM

ALIASES
  tce-load install <pkg...>   Same as -wi
  tce-load download <pkg...>  Same as -w
  tce-load search <query>     Same as -s
  tce-load list               Same as -l
HELP
}

if [[ $# -eq 0 ]]; then
    usage
    exit 0
fi

mode="$1"
shift

case "$mode" in
    -h|--help|help)
        usage
        ;;
    -s|search)
        [[ $# -ge 1 ]] || { echo "Usage: tce-load -s <search-term>" >&2; exit 1; }
        if ! find /var/lib/apt/lists -maxdepth 1 -type f -name '*Packages*' 2>/dev/null | grep -q .; then
            need_root -s "$@"
            ensure_apt_lists
        fi
        apt-cache search -- "$*"
        ;;
    -l|list)
        cache_dir="$(find_persist_tce_dir)"
        echo "=== /etc/tce/onboot.lst ==="
        if [[ -f "$ONBOOT_LIST" ]]; then
            grep -vE '^[[:space:]]*(#|$)' "$ONBOOT_LIST" || echo "  (empty)"
        else
            echo "  (none)"
        fi
        echo
        echo "=== Cached .deb packages (${cache_dir}) ==="
        ls -1 "$cache_dir"/*.deb 2>/dev/null || echo "  (no cached .deb files)"
        ;;
    -w|download)
        [[ $# -ge 1 ]] || { echo "Usage: tce-load -w <pkg...>" >&2; exit 1; }
        need_root -w "$@"
        ensure_apt_lists
        cache_dir="$(find_persist_tce_dir)"
        echo "==> Downloading $* (and dependencies) to ${cache_dir} ..."
        apt-get install --download-only --no-install-recommends -y \
            -o Dir::Cache::archives="$cache_dir" "$@"
        for p in "$@"; do
            record_onboot "$p"
        done
        echo "==> Cached in ${cache_dir} and added to ${ONBOOT_LIST}."
        ;;
    -i|load)
        [[ $# -ge 1 ]] || { echo "Usage: tce-load -i <pkg...>" >&2; exit 1; }
        need_root -i "$@"
        cache_dir="$(find_persist_tce_dir)"
        shopt -s nullglob
        debs=("$cache_dir"/*.deb)
        if (( ${#debs[@]} == 0 )); then
            echo "No cached .deb files in ${cache_dir}. Use 'tce-load -wi $*' to fetch and install." >&2
            exit 1
        fi
        dpkg -i "${debs[@]}" || apt-get install -f -y --no-install-recommends
        ;;
    -wi|-iw|install)
        [[ $# -ge 1 ]] || { echo "Usage: tce-load -wi <pkg...>" >&2; exit 1; }
        need_root -wi "$@"
        ensure_apt_lists
        cache_dir="$(find_persist_tce_dir)"
        apt-get install --no-install-recommends -y \
            -o Dir::Cache::archives="$cache_dir" "$@"
        for p in "$@"; do
            record_onboot "$p"
        done
        if grep -qw 'toram' /proc/cmdline 2>/dev/null; then
            rm -rf /var/lib/apt/lists/*
            echo "==> RAM mode (toram): cleared /var/lib/apt/lists to reclaim memory."
        fi
        ;;
    --firmware)
        need_root --firmware
        ensure_apt_lists
        echo "==> Installing linux-firmware (this may take a moment) ..."
        apt-get install --no-install-recommends -y linux-firmware
        record_onboot "linux-firmware"
        ;;
    --clean-ram)
        need_root --clean-ram
        apt-get clean
        rm -rf /var/lib/apt/lists/*
        echo "==> Cleared APT lists and package cache from RAM."
        ;;
    *)
        echo "Unknown option '$mode'. Run 'tce-load --help' for usage." >&2
        exit 1
        ;;
esac
EOF
    chmod 0755 /usr/local/bin/tce-load
    ln -sf /usr/local/bin/tce-load /usr/local/bin/tc-pkg

    # 2) /usr/local/bin/tce-ab (Interactive App Browser)
    cat <<'EOF' > /usr/local/bin/tce-ab
#!/usr/bin/env bash
# tce-ab — Tiny Core-inspired interactive App Browser for Ubuntu & Pop!_OS
set -euo pipefail

while true; do
    printf '\n=== tce-ab: Tiny CLI Application Browser ===\n'
    printf '  1) Search packages (tce-load -s)\n'
    printf '  2) Install package on-demand (tce-load -wi)\n'
    printf '  3) Download package to cache only (tce-load -w)\n'
    printf '  4) Inspect package details (apt-cache show)\n'
    printf '  5) List onboot.lst & cached packages (tce-load -l)\n'
    printf '  6) Install linux-firmware for Wi-Fi/GPU hardware\n'
    printf '  7) Reclaim RAM (clear APT lists & cache)\n'
    printf '  q) Quit\n'
    read -r -p "Select [1-7, q]: " choice || exit 0
    case "${choice,,}" in
        1|s)
            read -r -p "Search query: " q || continue
            [[ -n "$q" ]] && tce-load -s "$q" | ${PAGER:-less -R}
            ;;
        2|i)
            read -r -p "Package name(s) to install: " pkgs || continue
            # shellcheck disable=SC2086
            [[ -n "$pkgs" ]] && tce-load -wi $pkgs
            ;;
        3|w)
            read -r -p "Package name(s) to download: " pkgs || continue
            # shellcheck disable=SC2086
            [[ -n "$pkgs" ]] && tce-load -w $pkgs
            ;;
        4|p)
            read -r -p "Package name to inspect: " pkg || continue
            [[ -n "$pkg" ]] && apt-cache show "$pkg" | ${PAGER:-less -R}
            ;;
        5|l)
            tce-load -l
            ;;
        6|f)
            tce-load --firmware
            ;;
        7|c)
            tce-load --clean-ram
            ;;
        q|quit|exit)
            exit 0
            ;;
        *)
            echo "Invalid selection '$choice'."
            ;;
    esac
done
EOF
    chmod 0755 /usr/local/bin/tce-ab

    # 3) /usr/local/bin/filetool (and symlink /usr/local/bin/filetool.sh)
    cat <<'EOF' > /usr/local/bin/filetool
#!/usr/bin/env bash
# filetool — Tiny Core-inspired persistence backup/restore tool (mydata.tgz)
set -euo pipefail

FILETOOL_LST="/opt/.filetool.lst"
XFILETOOL_LST="/opt/.xfiletool.lst"
ARCHIVE_NAME="mydata.tgz"

need_root() {
    if [[ "$(id -u)" -ne 0 ]]; then
        exec sudo "$0" "$@"
    fi
}

detect_persist_target() {
    local arg="${1:-}"
    if [[ -n "$arg" ]]; then
        if [[ -d "$arg" ]]; then
            echo "$arg"
            return 0
        elif [[ -b "$arg" ]]; then
            local mnt
            mnt="$(findmnt -rn -S "$arg" -o TARGET 2>/dev/null || true)"
            if [[ -z "$mnt" ]]; then
                mnt="/mnt/tce"
                mkdir -p "$mnt"
                mount "$arg" "$mnt"
            fi
            echo "$mnt"
            return 0
        fi
    fi

    local label dev mnt
    for label in TCE PERSIST casper-rw writable; do
        dev="$(blkid -L "$label" 2>/dev/null || true)"
        if [[ -n "$dev" && -b "$dev" ]]; then
            mnt="$(findmnt -rn -S "$dev" -o TARGET 2>/dev/null || true)"
            if [[ -z "$mnt" ]]; then
                mnt="/mnt/tce"
                mkdir -p "$mnt"
                mount "$dev" "$mnt" 2>/dev/null || continue
            fi
            echo "$mnt"
            return 0
        fi
    done

    if mountpoint -q /mnt/tce 2>/dev/null; then
        echo "/mnt/tce"
        return 0
    fi
    return 1
}

collect_valid_paths() {
    [[ -f "$FILETOOL_LST" ]] || return 0
    local line clean
    while IFS= read -r line || [[ -n "$line" ]]; do
        clean="${line#"${line%%[![:space:]]*}"}"
        clean="${clean%"${clean##*[![:space:]]}"}"
        clean="${clean#/}"
        [[ -z "$clean" || "$clean" == \#* ]] && continue
        if [[ -e "/$clean" ]]; then
            echo "$clean"
        fi
    done < "$FILETOOL_LST"
}

usage() {
    cat <<'HELP'
filetool (filetool.sh) — Tiny Core-style Persistence Backup & Restore

USAGE
  sudo filetool -b [dev|dir]   Back up paths in /opt/.filetool.lst to mydata.tgz
  sudo filetool -r [dev|dir]   Restore mydata.tgz to / and replay cached onboot.lst .debs
  filetool -d                  Dry-run: list files & size to be backed up
  filetool -s                  Show persistence partition status & configuration

FILES
  /opt/.filetool.lst           Included paths (relative to /)
  /opt/.xfiletool.lst          Exclude patterns
HELP
}

mode="${1:--s}"
shift || true

case "$mode" in
    -h|--help|help)
        usage
        ;;
    -d|--dry-run|dry-run)
        mapfile -t paths < <(collect_valid_paths)
        if (( ${#paths[@]} == 0 )); then
            echo "No valid paths found in ${FILETOOL_LST}."
            exit 0
        fi
        echo "=== Paths to back up from / (${FILETOOL_LST}) ==="
        for p in "${paths[@]}"; do
            echo "  /$p"
        done
        echo
        du -shc "${paths[@]/#//}" 2>/dev/null | tail -n 1 | awk '{print "Estimated uncompressed size: " $1}'
        ;;
    -s|--status|status)
        echo "=== Persistence Status ==="
        echo "Include list : ${FILETOOL_LST}"
        echo "Exclude list : ${XFILETOOL_LST}"
        if target_dir="$(detect_persist_target "${1:-}" 2>/dev/null)"; then
            echo "Target mount : ${target_dir}"
            if [[ -f "${target_dir}/${ARCHIVE_NAME}" ]]; then
                ls -lh "${target_dir}/${ARCHIVE_NAME}"
            else
                echo "Archive      : ${target_dir}/${ARCHIVE_NAME} (not created yet — run 'sudo filetool -b')"
            fi
        else
            echo "Target mount : No partition labeled TCE / PERSIST / writable detected."
            echo "               Pass a device or directory explicitly: sudo filetool -b /dev/sdX1"
        fi
        ;;
    -b|--backup|backup)
        need_root -b "$@"
        target_dir="$(detect_persist_target "${1:-}" || true)"
        if [[ -z "$target_dir" ]]; then
            echo "ERROR: No persistence partition (labeled TCE, PERSIST, or writable) found." >&2
            echo "Label a partition with 'sudo e2label /dev/sdX1 TCE' or pass a path: sudo filetool -b /mnt/usb" >&2
            exit 1
        fi
        mapfile -t paths < <(collect_valid_paths)
        if (( ${#paths[@]} == 0 )); then
            echo "ERROR: No valid paths to back up in ${FILETOOL_LST}." >&2
            exit 1
        fi
        exclude_args=()
        [[ -f "$XFILETOOL_LST" ]] && exclude_args=(--exclude-from="$XFILETOOL_LST")
        archive="${target_dir%/}/${ARCHIVE_NAME}"
        [[ -f "$archive" ]] && cp -f "$archive" "${archive}.bak" 2>/dev/null || true
        echo "==> Backing up ${#paths[@]} path(s) to ${archive} ..."
        tar -C / -czf "$archive" "${exclude_args[@]}" "${paths[@]}"
        sync
        ls -lh "$archive"
        echo "==> Backup complete."
        ;;
    -r|--restore|restore)
        auto_mode=0
        if [[ "${1:-}" == "--auto" ]]; then
            auto_mode=1
            shift
        fi
        need_root -r "$@"
        target_dir="$(detect_persist_target "${1:-}" || true)"
        if [[ -z "$target_dir" ]]; then
            [[ "$auto_mode" -eq 1 ]] && exit 0
            echo "ERROR: No persistence partition found." >&2
            exit 1
        fi
        archive="${target_dir%/}/${ARCHIVE_NAME}"
        if [[ -f "$archive" ]]; then
            echo "==> Restoring ${archive} into / ..."
            tar -C / -xzf "$archive" --overwrite
            echo "==> Restore complete."
        elif [[ "$auto_mode" -eq 0 ]]; then
            echo "No ${ARCHIVE_NAME} found at ${archive}." >&2
            exit 1
        fi
        if [[ -d "${target_dir%/}/tce/optional" ]]; then
            shopt -s nullglob
            debs=("${target_dir%/}/tce/optional"/*.deb)
            if (( ${#debs[@]} > 0 )); then
                echo "==> Replaying ${#debs[@]} cached package(s) from ${target_dir%/}/tce/optional ..."
                dpkg -i "${debs[@]}" >/dev/null 2>&1 || true
            fi
        fi
        ;;
    *)
        echo "Unknown option '$mode'. Run 'filetool --help' for usage." >&2
        exit 1
        ;;
esac
EOF
    chmod 0755 /usr/local/bin/filetool
    ln -sf /usr/local/bin/filetool /usr/local/bin/filetool.sh

    # 4) Auto-restore systemd service on boot if a TCE / PERSIST volume is attached
    cat <<'EOF' > /etc/systemd/system/uvb-tiny-restore.service
[Unit]
Description=Restore Tiny CLI persistence archive (mydata.tgz) and cached packages
After=local-fs.target
Before=systemd-user-sessions.service getty@tty1.service

[Service]
Type=oneshot
ExecStart=/usr/local/bin/filetool -r --auto
RemainAfterExit=yes

[Install]
WantedBy=multi-user.target
EOF
    systemctl enable uvb-tiny-restore.service >/dev/null 2>&1 || true

    # 5) Tiny Core-style status MOTD banner (/etc/profile.d/98-uvb-tiny-motd.sh)
    cat <<'EOF' > /etc/profile.d/98-uvb-tiny-motd.sh
# Tiny Core-inspired login status banner for --profile=tiny
if [ -t 1 ]; then
    _tc_distro="Ubuntu"
    [ -r /etc/os-release ] && _tc_distro="$(. /etc/os-release 2>/dev/null && printf '%s' "${PRETTY_NAME:-Ubuntu}")"
    _tc_kern="$(uname -r)"
    _tc_arch="$(uname -m)"
    _tc_boot="Disk"
    if grep -qw 'toram' /proc/cmdline 2>/dev/null; then
        _tc_boot="RAM (toram — Tiny Core mode)"
    elif grep -qw 'boot=casper' /proc/cmdline 2>/dev/null; then
        _tc_boot="Live Media (casper)"
    fi
    _tc_mem="$(awk '/^MemTotal:/ {t=$2} /^MemAvailable:/ {a=$2} END {if (t>0) printf "%d / %d MiB (%d%% used)", (t-a)/1024, t/1024, ((t-a)*100)/t}' /proc/meminfo 2>/dev/null)"
    _tc_root="$(df -h / 2>/dev/null | awk 'NR==2 {printf "%s / %s (%s)", $3, $2, $5}')"
    _tc_ip="$(hostname -I 2>/dev/null | awk '{print $1}')"

    printf '\n'
    printf '  \033[1;33m( -_•)╦̵̵̿╤─\033[0m  \033[1m%s — Tiny CLI Edition\033[0m\n' "$_tc_distro"
    printf '  \033[2m──────────────────────────────────────────────────────────────\033[0m\n'
    printf '   \033[1mBoot mode\033[0m : %s\n' "$_tc_boot"
    printf '   \033[1mKernel   \033[0m : %s (%s)\n' "$_tc_kern" "$_tc_arch"
    printf '   \033[1mMemory   \033[0m : %s\n' "${_tc_mem:-unknown}"
    printf '   \033[1mRoot FS  \033[0m : %s\n' "${_tc_root:-unknown}"
    [ -n "$_tc_ip" ] && printf '   \033[1mIPv4     \033[0m : %s\n' "$_tc_ip"
    printf '  \033[2m──────────────────────────────────────────────────────────────\033[0m\n'
    printf '   \033[1;32mtce-load -wi <pkg>\033[0m  Install app on-demand   \033[1;32mtce-ab\033[0m       App browser\n'
    printf '   \033[1;32mfiletool -b       \033[0m  Save state (mydata.tgz) \033[1;32mfiletool -s\033[0m  Backup status\n'
    if [ -f /cdrom/casper/filesystem.squashfs ] && grep -qw 'boot=casper' /proc/cmdline 2>/dev/null; then
        printf '   \033[1;36msudo install-system\033[0m Install Tiny CLI permanently to disk\n'
    fi
    printf '\n'
    unset _tc_distro _tc_kern _tc_arch _tc_boot _tc_mem _tc_root _tc_ip
fi
EOF
}

function strip_tiny_rootfs() {
    is_tiny_profile || return 0
    echo "=====> Tiny profile: stripping docs, manpages, info, locales, and APT lists for minimal footprint ..."

    unblock_tiny_build_pins

    apt-get autoremove --purge -y 2>/dev/null || true
    apt-get clean -y 2>/dev/null || true

    rm -rf \
        /usr/share/man/* \
        /usr/share/groff/* \
        /usr/share/info/* \
        /usr/share/lintian/* \
        /usr/share/linda/* \
        /var/cache/man/* \
        /var/lib/apt/lists/* \
        /var/log/*.log \
        /var/log/apt/* \
        /boot/*.bak \
        /boot/initrd.img-*.old-dkms 2>/dev/null || true

    # Remove documentation files while keeping copyright notices
    if [[ -d /usr/share/doc ]]; then
        find /usr/share/doc -type f ! -name 'copyright' -delete 2>/dev/null || true
        find /usr/share/doc -type l -delete 2>/dev/null || true
        find /usr/share/doc -mindepth 1 -type d -empty -delete 2>/dev/null || true
    fi
}
