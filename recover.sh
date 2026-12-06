#!/usr/bin/env bash

set -o errexit
set -o nounset
set -o pipefail

function yesno() {
    local prompt="$1"

    while true; do
        read -rp "$prompt [y/n] " yn < /dev/tty
        case $yn in
            [Yy]* ) echo "y"; return;;
            [Nn]* ) echo "n"; return;;
            * ) echo "Please answer yes or no.";;
        esac
    done
}

# select_from_list "Prompt text" item1 item2 item3 ...
# Prints the selected item to stdout. Menu and prompts go to stderr.
select_from_list() {
    local prompt="$1"
    shift
    local items=("$@")
    local selection

    if [ "${#items[@]}" -eq 0 ]; then
        echo "No items provided for selection" >&2
        return 1
    fi

    echo -e "\n$prompt\n" >&2
    for i in "${!items[@]}"; do
        printf "%d) %s\n" $((i + 1)) "${items[i]}" >&2
    done

    while true; do
        echo "" >&2
        read -rp "Enter a number (1-${#items[@]}): " selection < /dev/tty
        if [[ "$selection" =~ ^[0-9]+$ ]] && ((selection >= 1 && selection <= ${#items[@]})); then
            printf '%s\n' "${items[selection - 1]}"
            return 0
        fi
        echo "Invalid selection. Please enter a number between 1 and ${#items[@]}." >&2
    done
}

cleanup() {
    # unmount anything under /mnt
    sudo umount -R /mnt 2>/dev/null || true

    # export ZFS pools
    if command -v zpool >/dev/null; then
        for pool in $(zpool list -H -o name 2>/dev/null); do
            sudo zpool export -f "$pool" || true
        done
    fi

    # close LUKS
    if [ -e /dev/mapper/cryptroot ]; then
        sudo cryptsetup close cryptroot
    fi

    # make sure nothing is left
    sudo udevadm settle
}

cleanup

BOOTDISK=$(readlink -f /dev/disk/by-label/NIXBOOT)
reformat_boot=$(yesno "Reformat boot?")
if [[ $reformat_boot == "y" ]]; then
    sudo mkfs.fat -F 32 "$BOOTDISK" -n NIXBOOT
fi

echo "Importing zpool"

LUKS_DISK=$(sudo blkid -t LABEL=NIXLUKS -o device | head -n1 || true)
if [[ -z "$LUKS_DISK" ]]; then
    # -l prompts for passphrase if needed
    sudo zpool import -f -l zroot
else
    # if it isn't already mounted
    if [[ ! -e "/dev/mapper/cryptroot" ]]; then
        # prompt for yubikey unlock
        if sudo systemd-cryptsetup attach cryptroot "$LUKS_DISK" - "fido2-device=auto,token-timeout=60"; then
            echo "Unlocked with FIDO2"
        else
            echo "FIDO2 unlock failed or unavailable, falling back to passphrase" >&2
            sudo cryptsetup open "$LUKS_DISK" cryptroot
        fi
    fi

    # -l prompts for passphrase if needed
    sudo zpool import -d /dev/mapper -f -l zroot
fi

reformat_nix=$(yesno "Reformat nix?")
if [[ $reformat_nix == "y" ]]; then
    sudo zfs destroy -r zroot/nix

    sudo zfs create -o mountpoint=legacy zroot/nix
    sudo mkdir -p /mnt/nix
    sudo mount -t zfs zroot/nix /mnt/nix
fi

echo "Mounting Disks"

sudo mount --mkdir -t zfs zroot/root /mnt
sudo mount --mkdir "$BOOTDISK" /mnt/boot
# uncomment to use separate home dataset
# sudo mount --mkdir -t zfs zroot/home /mnt/home
sudo mount --mkdir -t zfs zroot/nix /mnt/nix
sudo mount --mkdir -t zfs zroot/persist /mnt/persist
sudo mount --mkdir -t zfs zroot/cache /mnt/cache

# restore from local generation / remote repo
restore_type=$(select_from_list "Restore from:" "Local Generation" "Remote Repository")

if [[ $restore_type == "Local Generation" ]]; then
    profiles_dir="/mnt/nix/var/nix/profiles"

    # get list of generations and prompt user
    mapfile -t generations < <(sudo nix-env --list-generations --profile "$profiles_dir/system" | tac)
    sel=$(select_from_list "Available generations:" "${generations[@]}") || exit 1
    gen_num=$(awk '{print $1}' <<<"$sel") # ignore leading space
    generation_dir="$profiles_dir/system-${gen_num}-link"

    echo "Re-installing NixOS"
    sudo nixos-install --no-root-password --option extra-experimental-features "pipe-operators" --system "$generation_dir"
else
    # Get repo to install from
    read -rp "Enter flake URL (default: github:iynaix/dotfiles): " repo < /dev/tty
    repo="${repo:-github:iynaix/dotfiles}"

    # QOL for iynaix os
    if [[ $repo == "github:iynaix/dotfiles" ]]; then
        hosts=("desktop" "framework" "xps" "vm")
        host=$(select_from_list "Available hosts:" "${hosts[@]}")
    else
        read -rp "Which host to install?" host < /dev/tty
    fi

    # Get git rev
    read -rp "Enter git rev for flake (default: main): " git_rev < /dev/tty

    echo "Re-installing NixOS"
    sudo nixos-install --no-root-password --option extra-experimental-features "pipe-operators" --flake "$repo/${git_rev:-main}#$host" --option tarball-ttl 0
fi

# mark zroot as clean
cleanup

echo "Installation complete. It is now safe to reboot."
