#!/usr/bin/env bash
# rustyfiles for Arch Linux: installs the package inside this file and makes rustyfiles your file manager.
#   bash rustyfiles-arch-installer.run              install, and take over from the current file manager
#   bash rustyfiles-arch-installer.run --no-default install only
#   bash rustyfiles-arch-installer.run --uninstall  give the place back and remove the package
# Run it as yourself: only pacman is run with sudo, which asks for your password.
set -euo pipefail
PACKAGE='@PACKAGE@'
SHA256='@SHA256@'

die() { printf 'error: %s\n' "$*" >&2; exit 1; }
[[ $EUID -ne 0 ]] || die "run this as yourself, not as root or with sudo"
command -v pacman >/dev/null || die "this installer is for Arch Linux and its relatives (pacman was not found)"

# The running copies of this user that are not the program now installed: one per line. A replaced program goes on running from its
# deleted file, "/usr/bin/rustyfiles (deleted)".
old_copies() {
    local pid exe
    for pid in $(pgrep -u "$EUID" -x rustyfiles || true); do
        exe="$(readlink "/proc/$pid/exe" || true)"
        if [[ -n $exe && $exe != /usr/bin/rustyfiles ]]; then echo "$pid"; fi
    done
}

# rustyfiles stays in the background when its last window closes, and every later start is handed to that copy. Without this an
# update changes nothing until the next sign-in: the old program answers. It is asked first, as a copy of files would be cut short.
stop_old_copy() {
    local pids answer=n
    pids="$(old_copies)"
    [[ -n $pids ]] || return 0
    echo
    echo "The old rustyfiles is still running in the background, and opens your windows until it is stopped."
    echo "If it is copying or moving files, let that finish first."
    read -r -p "Stop it now? Its windows close. [Y/n] " answer || answer=n
    if [[ ! $answer =~ ^[Nn] ]]; then
        # shellcheck disable=SC2086 # one process id per word
        kill $pids 2>/dev/null || true
        for _ in {1..25}; do
            if [[ -z $(old_copies) ]]; then echo "The old rustyfiles has stopped."; return 0; fi
            sleep 0.2
        done
    fi
    echo "warning: the old rustyfiles is still running. Log out and back in to use the new one." >&2
}

default=1
case "${1:-}" in
    '') ;;
    --no-default) default=0 ;;
    --uninstall)
        pacman -Q rustyfiles >/dev/null 2>&1 || die "rustyfiles is not installed"
        rustyfiles-default off
        sudo pacman -R rustyfiles
        exit 0 ;;
    *) die "unknown option $1 (--no-default or --uninstall)" ;;
esac
[[ $(uname -m) == x86_64 ]] || die "this package is for x86_64"

dir="$(mktemp -d)"
trap 'rm -rf "$dir"' EXIT
start="$(awk '/^__PACKAGE_BELOW__$/ { print NR + 1; exit }' "$0")"
tail -n "+$start" "$0" > "$dir/$PACKAGE"
printf '%s  %s\n' "$SHA256" "$dir/$PACKAGE" | sha256sum -c --status || die "this file is damaged: copy it again"

# (pacman reads the package as another user)
chmod 755 "$dir"
sudo pacman -U "$dir/$PACKAGE"
# Plasma's Trash and network folders reach a program that is not KDE's own through kio-fuse.
# kio-extras is KDE's part for SMB shares; gvfs-smb is the one rustyfiles signs in to a share with a password through.
extra=(gvfs-smb)
if command -v plasmashell >/dev/null; then extra+=(kio-fuse kio-extras); fi
missing=()
for name in "${extra[@]}"; do pacman -Q "$name" >/dev/null 2>&1 || missing+=("$name"); done
if [[ ${#missing[@]} -gt 0 ]]; then
    echo "Adding ${missing[*]}, for network folders (SMB)$(command -v plasmashell >/dev/null && echo " and the Trash")."
    sudo pacman -S --needed --asdeps "${missing[@]}" ||
        echo "warning: not installed. Add them later with: sudo pacman -S ${missing[*]}" >&2
fi
stop_old_copy
if [[ $default == 1 ]]; then rustyfiles-default on; fi
echo "Done. To undo everything: bash $0 --uninstall"
exit 0
__PACKAGE_BELOW__
