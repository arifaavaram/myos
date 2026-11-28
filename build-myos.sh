#!/usr/bin/env bash
# build-myos.sh - builds a bootable personal-use OS ISO (Debian + XFCE)
# Run on Debian/Ubuntu with ~50 GB free disk and internet. Usage: ./build-myos.sh
set -euo pipefail

OS_NAME="MyOS"
DEBIAN_RELEASE="trixie"     # Debian 13; change if you prefer another release
LIVE_USER="me"

echo "==> Installing build tools"
sudo apt update
sudo apt install -y live-build debootstrap squashfs-tools xorriso \
  grub-pc-bin grub-efi-amd64-bin mtools isolinux syslinux-utils qemu-system-x86

mkdir -p "$HOME/$OS_NAME-build" && cd "$HOME/$OS_NAME-build"
sudo lb clean --purge 2>/dev/null || true

echo "==> Configuring"
lb config \
  --distribution "$DEBIAN_RELEASE" \
  --architectures amd64 \
  --archive-areas "main contrib non-free-firmware" \
  --bootloaders "syslinux,grub-efi" \
  --binary-images iso-hybrid \
  --debian-installer live \
  --iso-volume "$OS_NAME" \
  --iso-application "$OS_NAME" \
  --bootappend-live "boot=live components username=$LIVE_USER hostname=$OS_NAME locales=en_CA.UTF-8 keyboard-layouts=us"

echo "==> Package list"
mkdir -p config/package-lists
cat > config/package-lists/myos.list.chroot <<'EOF'
# Desktop
task-xfce-desktop
lightdm
xfce4-goodies
# Kernel, firmware, drivers
linux-image-amd64
firmware-linux
firmware-iwlwifi
firmware-realtek
firmware-misc-nonfree
# Networking
network-manager
network-manager-gnome
openssh-client
curl
wget
ufw
# Audio / Bluetooth / printing
pipewire-audio
pavucontrol
bluez
blueman
cups
system-config-printer
# Everyday apps
firefox-esr
libreoffice
thunderbird
vlc
gimp
evince
file-roller
gparted
# Tools
sudo
git
vim
nano
htop
build-essential
python3
python3-pip
unzip
zip
rsync
# Filesystems
ntfs-3g
exfatprogs
dosfstools
btrfs-progs
# Fonts
fonts-noto
fonts-dejavu
EOF

echo "==> Branding (os-release, hostname) via hook"
mkdir -p config/hooks/normal
cat > config/hooks/normal/0100-branding.hook.chroot <<EOF
#!/bin/sh
set -e
sed -i 's/^PRETTY_NAME=.*/PRETTY_NAME="$OS_NAME"/' /etc/os-release
sed -i 's/^NAME=.*/NAME="$OS_NAME"/' /etc/os-release
echo "$OS_NAME" > /etc/hostname
systemctl enable NetworkManager || true
systemctl enable ufw || true
ufw default deny incoming || true
ufw default allow outgoing || true
EOF
chmod +x config/hooks/normal/0100-branding.hook.chroot

echo "==> Building (this takes a while)"
sudo lb build

ISO=$(ls -1 *.iso | head -n1)
echo "==> Done: $PWD/$ISO"
echo "Test:  qemu-system-x86_64 -m 4G -enable-kvm -cdrom $ISO"
echo "USB:   sudo dd if=$ISO of=/dev/sdX bs=4M status=progress oflag=sync   (double-check sdX!)"
