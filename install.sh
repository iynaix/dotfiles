#!/usr/bin/env bash

set -o errexit
set -o nounset
set -o pipefail

yesno() {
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
    # turn off swap on this disk
    sudo swapoff "$SWAP_DISK" 2>/dev/null || true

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

    # Make sure no stray mounts from the disk remain
    for part in "$DISK"*; do
      sudo umount "$part" 2>/dev/null || true
    done

    # make sure nothing is left
    sudo udevadm settle
}

setup_luks_with_yubikey() {
    # see modules/security/luks.nix for the nix config for LUKS
    cat << 'EOF'
LUKS must also be enabled within host config with
"boot.initrd.luks.devices.cryptroot = { ... }"

NOTE: This setup assumes the use of multiple yubikeys to serve as a backup. It does not generate a recovery key.

EOF
    # ask for passphrase and reuse it
    read -rsp "LUKS passphrase: " LUKS_PASS < /dev/tty; echo

    KEYFILE=$(mktemp -p /dev/shm)   # RAM-backed, never hits disk
    chmod 600 "$KEYFILE"
    printf '%s' "$LUKS_PASS" > "$KEYFILE"
    trap 'shred -u "$KEYFILE" 2>/dev/null || rm -f "$KEYFILE"' EXIT

    sudo cryptsetup luksFormat -q --type luks2 --label NIXLUKS --key-file "$KEYFILE" "$ZFS_DISK"

    REQUIRE_CLIENT_PIN=$(yesno "Require client pin?")
    case "$REQUIRE_CLIENT_PIN" in
        y) REQUIRE_CLIENT_PIN=yes ;;
        n) REQUIRE_CLIENT_PIN=no ;;
    esac

    # loop prompt to enroll YubiKeys
    while [[ "$(yesno "Add another YubiKey?")" == "y" ]]; do
        echo "Insert the next YubiKey and press Enter when ready..."
        read -r < /dev/tty
        if ! sudo systemd-cryptenroll \
                --unlock-key-file="$KEYFILE" \
                --fido2-device=auto \
                --fido2-with-client-pin="$REQUIRE_CLIENT_PIN" \
                "$ZFS_DISK"; then
            echo "Enrollment failed. Check the YubiKey and try again." >&2
        fi
    done

    sudo cryptsetup open --key-file "$KEYFILE" "$ZFS_DISK" cryptroot

    REMOVE_PASSWORD_SLOT=$(yesno "Remove the password keyslot? (YubiKey-only unlock, no passphrase fallback)")

    if [[ "$REMOVE_PASSWORD_SLOT" == "y" ]]; then
        # safety check: make sure at least one FIDO2 token is enrolled
        if ! sudo cryptsetup luksDump "$ZFS_DISK" | grep -q "systemd-fido2"; then
            echo "No FIDO2 token found on $ZFS_DISK, refusing to remove the password." >&2
        else
            echo "Removing password keyslot..."
            if sudo systemd-cryptenroll --unlock-key-file="$KEYFILE" \
                --wipe-slot=password "$ZFS_DISK"; then
                echo "Password slot removed."
            else
                echo "Failed to remove the password slot." >&2
            fi
        fi
    fi

    ZFS_DISK="/dev/mapper/cryptroot"
}

cat << Introduction
The *ENTIRE* disk will be formatted with a 1GB boot partition
(labelled NIXBOOT), 16GB of swap, and the rest allocated to ZFS.

The following ZFS datasets will be created:
    - zroot/root (mounted at / with blank snapshot)
    - zroot/nix (mounted at /nix)
    - zroot/persist (mounted at /persist)
    - zroot/cache (mounted at /cache)

** IMPORTANT **
This script assumes that the relevant "fileSystems" are declared within the
NixOS config to be installed. It does not create any hardware configuration
or modify the NixOS config to be installed in any way. If you have not done
so, you will need to add the necessary zfs options and filesystems before
proceeding or your install WILL NOT BOOT.

Introduction

# ZFS "fileSystems" declarations can be referenced from modules/zfs.nix
# ZFS also requires the following options to be set within host config:
#   networking.hostId (can be generated using: head -c 8 /etc/machine-id)
#   boot.zfs.devNodes
#       "/dev/disk/by-id" for Intel CPUs
#       "/dev/disk/by-partuuid" for AMD CPUs / within VMs
# impermanence setup can be referenced from modules/impermanence.nix

# It is highly recommended to setup an initialPassword for root and your user(s)
# as a fallback so you will always be able to login / sudo using that initialPassword, e.g.
#
# users = {
#     mutableUsers = false;   # set to true if *NOT* using impermanence
#     users.root.initialPassword = "password";
#     users.YOUR_USERNAME.initialPassword = "password";
# }
#
# After initial login, you can then set new passwords for root and your user(s)
# using `users.YOUR_USERNAME.hashedPasswordFile = /persist/PATH_TO_HASHED_PASSWORD_FILE`
# read -s -p "" PASSWORD && mkpasswd -m sha-512 "$PASSWORD" | sudo tee /persist/PATH_TO_HASHED_PASSWORD_FILE

# NOTE: during rebuild, there will be warnings about setting multiple password options, this is expected :(
# (https://github.com/NixOS/nixpkgs/pull/287506#issuecomment-1950958990)
# see modules/security/users.nix for a fix to silence the warnings

# in a vm, special case
if [[ -b "/dev/vda" ]]; then
    DISK="/dev/vda"
else
    # listing with the standard lsblk to help with viewing partitions
    lsblk

    # Get the list of disks and prompt user
    mapfile -t disks < <(lsblk -ndo NAME,SIZE,MODEL)
    sel=$(select_from_list "Available disks:" "${disks[@]}") || exit 1
    DISK="/dev/${sel%% *}"
fi

# if disk contains "nvme", append "p" to partitions
if [[ "$DISK" =~ "nvme" ]]; then
    BOOT_DISK="${DISK}p3"
    SWAP_DISK="${DISK}p2"
    ZFS_DISK="${DISK}p1"
else
    BOOT_DISK="${DISK}3"
    SWAP_DISK="${DISK}2"
    ZFS_DISK="${DISK}1"
fi

echo "Boot Partition: $BOOT_DISK"
echo "SWAP Partition: $SWAP_DISK"
echo "ZFS Partition: $ZFS_DISK"

echo ""
do_format=$(yesno "This irreversibly formats the *ENTIRE* disk. Are you sure?")
if [[ $do_format == "n" ]]; then
    exit
fi

echo "Cleaning up previous state (if any)"
cleanup

echo "Creating partitions"
sudo wipefs -a "$DISK"
sudo sgdisk --clear "$DISK"

sudo sgdisk -n3:1M:+1G -t3:EF00 "$DISK"
sudo sgdisk -n2:0:+16G -t2:8200 "$DISK"
sudo sgdisk -n1:0:0 -t1:BF01 "$DISK"

# notify kernel of partition changes
sudo sgdisk -p "$DISK" > /dev/null
sleep 5

echo "Creating Swap"
sudo mkswap "$SWAP_DISK" --label "SWAP"
sudo swapon "$SWAP_DISK"

echo "Creating Boot Disk"
sudo mkfs.fat -F 32 "$BOOT_DISK" -n NIXBOOT

# setup encryption
ZFS_ENCRYPTION_OPTIONS=()
ENCRYPTION_TYPE=$(select_from_list "Select encryption type:" "LUKS + FIDO2 (Yubikey)" "ZFS Native" "None")

if [[ "$ENCRYPTION_TYPE" == *LUKS* ]]; then
    setup_luks_with_yubikey
elif [[ $ENCRYPTION_TYPE == "ZFS Native" ]]; then
    echo "Encryption must also be enabled within host config with boot.zfs.requestEncryptionCredentials = true"
    ZFS_ENCRYPTION_OPTIONS=(-O encryption=aes-256-gcm -O keyformat=passphrase -O keylocation=prompt)
else
    echo "No encryption selected."
fi

echo "Creating base zpool"
sudo zpool create -f \
    -o autotrim=on \
    -O compression=zstd \
    -O acltype=posixacl \
    -O xattr=sa \
    -O atime=off \
    -O mountpoint=none \
    "${ZFS_ENCRYPTION_OPTIONS[@]}" \
    zroot "$ZFS_DISK"

# NOTE: legacy mounts are used so they can be managed by fstab and swapped out via nixos configuration, e.g. for tmpfs
echo "Creating /"
sudo zfs create -o mountpoint=legacy zroot/root
sudo zfs snapshot zroot/root@blank
sudo mount -t zfs zroot/root /mnt

# uncomment to have separate /home dataset
# echo "Creating /home"
# sudo zfs create -o mountpoint=legacy zroot/home
# sudo zfs snapshot zroot/home@blank
# sudo mount --mkdir -t zfs zroot/home /mnt/home

# create the boot partition after creating root
echo "Mounting /boot (efi)"
sudo mount --mkdir "$BOOT_DISK" /mnt/boot

echo "Creating /nix"
sudo zfs create -o mountpoint=legacy zroot/nix
sudo mount --mkdir -t zfs zroot/nix /mnt/nix

echo "Creating /cache"
sudo zfs create -o mountpoint=legacy zroot/cache
sudo mount --mkdir -t zfs zroot/cache /mnt/cache

# handle persist, possibly from snapshot
restore_snapshot=$(yesno "Do you want to restore from a persist snapshot?")
if [[ $restore_snapshot == "y" ]]; then
    echo "Enter full path to snapshot: "
    read -r snapshot_file_path < /dev/tty
    echo

    echo "Creating /persist"
    # disable shellcheck (sudo doesn't affect redirects)
    # shellcheck disable=SC2024
    sudo zfs receive -o mountpoint=legacy zroot/persist < "$snapshot_file_path"

else
    echo "Creating /persist"
    sudo zfs create -o mountpoint=legacy zroot/persist
fi
sudo mount --mkdir -t zfs zroot/persist /mnt/persist

# get repo to install from
read -rp "Enter flake URL (default: github:iynaix/dotfiles): " repo < /dev/tty
repo="${repo:-github:iynaix/dotfiles}"

# only relevant for IynaixOS
if [[ $repo == "github:iynaix/dotfiles" ]]; then
    hosts=("desktop" "framework" "xps" "vm")
    host=$(select_from_list "Available hosts:" "${hosts[@]}")
else
    # non IynaixOS, prompt for host
    read -rp "Which host to install? " host < /dev/tty
fi

read -rp "Enter git rev for flake (default: main): " git_rev < /dev/tty

echo "Installing NixOS"
if [[ $repo == "github:iynaix/dotfiles" ]]; then
    # root password is irrelevant if initialPassword is set in the config
    sudo nixos-install --no-root-password --option extra-experimental-features "pipe-operators" --flake "$repo/${git_rev:-main}#$host" --option tarball-ttl 0
else
    sudo nixos-install --option extra-experimental-features "pipe-operators" --flake "$repo/${git_rev:-main}#$host" --option tarball-ttl 0
fi

# only relevant for IynaixOS
if [[ $repo == "github:iynaix/dotfiles" ]]; then
    echo "To setup secrets, run \"install-remote-secrets\" on the other host."

    IP_ADDR=$(ifconfig | awk '/inet / && !/127.0.0.1/ {print $2; exit}')
    echo "The IP address of this host is $IP_ADDR"

    echo "NOTE: Create / copy '~/.config/Yubico/u2f_keys' on initial boot, sudo will not function without it!"
fi

echo "Cleaning up"
cleanup

echo "Installation complete. It is now safe to reboot."
