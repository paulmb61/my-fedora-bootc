FROM quay.io/fedora-ostree-desktops/silverblue:45

# 1. Personalizza os-release
RUN sed -i 's/^PRETTY_NAME=.*/PRETTY_NAME="Silverblue Mod (bootc)"/' /usr/lib/os-release

# 2. Copia i file di sistema e gli script Flatpak in /
COPY rootfs/ /
RUN chmod +x /usr/local/bin/flatpak-setup.sh && \
    systemctl enable flatpak-setup.service && \
    systemctl mask rpm-ostreed-automatic.timer bootc-fetch-apply-updates.timer

# 3. Abilita Negativo17 (multimedia), RPM Fusion Free (per amule) e i COPR
RUN PROTO="https://" && \
    FEDORA_VER=$(rpm -E %fedora) && \
    dnf config-manager addrepo --from-repofile="${PROTO}negativo17.org/repos/fedora-multimedia.repo" && \
    dnf install -y "${PROTO}mirrors.rpmfusion.org/free/fedora/rpmfusion-free-release-${FEDORA_VER}.noarch.rpm" && \
    dnf copr enable -y ilyaz/LACT && \
    dnf copr enable -y ublue-os/packages && \
    dnf copr enable -y ublue-os/staging

# 4. Sostituisci i pacchetti multimedia (Mesa, VA-API, FFmpeg) con Negativo17
RUN dnf swap -y --from-repo=fedora-multimedia ffmpeg-free ffmpeg && \
    dnf swap -y --from-repo=fedora-multimedia libfdk-aac-free libfdk-aac || true && \
    dnf swap -y --from-repo=fedora-multimedia libavcodec-free libavcodec || true && \
    dnf swap -y fedora OpenCL-ICD-Loader ocl-icd || true && \
    dnf install -y --repo=fedora-multimedia --allowerasing --skip-unavailable \
        libva mesa-dri-drivers mesa-filesystem mesa-libEGL mesa-libGL mesa-libgbm \
        mesa-va-drivers mesa-vulkan-drivers libheif intel-vaapi-driver \
        libva-intel-media-driver intel-gmmlib intel-mediasdk libva-utils \
        pipewire-libs-extra heif-pixbuf-loader ffmpeg-libs

# 5. Installa tutti i pacchetti RPM richiesti
RUN dnf install -y --skip-unavailable \
        --exclude=google-noto-sans-cjk-vf-fonts \
        --exclude=default-fonts-cjk-sans \
        --exclude=totem-video-thumbnailer \
        --exclude=gnome-software-rpm-ostree \
        libopenjph bootc ublue-os-udev-rules fedora-repos-archive zstd sbsign \
        alsa-firmware apr apr-util distrobox ffmpegthumbnailer flatpak-spawn \
        fuse fzf grub2-tools-extra google-noto-sans-balinese-fonts \
        google-noto-sans-cjk-fonts google-noto-sans-javanese-fonts \
        google-noto-sans-sundanese-fonts htop just libcamera libcamera-tools \
        libcamera-gstreamer libcamera-ipa libimobiledevice-utils libratbag-ratbagd \
        lshw net-tools nvme-cli nvtop openrgb-udev-rules openssl oversteer-udev \
        pam-u2f pam_yubico pamu2fcfg pipewire-plugin-libcamera powerstat \
        smartmontools solaar-udev squashfs-tools symlinks tcpdump tmux \
        traceroute usbmuxd vim wireguard-tools wl-clipboard xhost \
        xorg-x11-xauth yubikey-manager openssh-askpass gvfs-fuse gvfs-smb \
        gvfs-nfs gvfs-mtp adw-gtk3-theme ibus-unikey ibus-mozc \
        lact gparted gnome-tweaks yaru-theme amule jq unzip

# 6. Rimuovi i pacchetti indesiderati e pulisci i repo temporanei
RUN dnf remove -y --noautoremove \
        gnome-software gnome-software-rpm-ostree firefox firefox-langpacks \
        totem-video-thumbnailer fedora-flathub-remote fedora-third-party \
        fedora-workstation-repositories && \
    dnf copr disable -y ublue-os/packages && \
    dnf copr disable -y ublue-os/staging && \
    rm -f /etc/yum.repos.d/fedora-multimedia.repo && \
    dnf clean all

# 7. Installa le estensioni GNOME + permessi DING + CoreOS sulogin generator
RUN PROTO="https://" && \
    EXT_HOST="extensions.gnome.org" && \
    SHELL_VER=$(gnome-shell --version | awk '{print $3}' | cut -d. -f1) && \
    mkdir -p /usr/share/gnome-shell/extensions && \
    for EXT_UUID in \
        "$(printf '%s@%s' 'dash-to-dock' 'https://gmail.com')" \
        "$(printf '%s@%s' 'gtk4-ding' 'https://gitlab.com')" \
        "$(printf '%s@%s' 'accent-icons' 'https://github.com')"; do \
        INFO_JSON=$(curl -fsSL "${PROTO}${EXT_HOST}/extension-info/?uuid=${EXT_UUID}&shell_version=${SHELL_VER}") && \
        DL_URL=$(echo "$INFO_JSON" | jq -r '.download_url') && \
        curl -fsSL "${PROTO}${EXT_HOST}${DL_URL}" -o /tmp/ext.zip && \
        mkdir -p "/usr/share/gnome-shell/extensions/${EXT_UUID}" && \
        unzip -q /tmp/ext.zip -d "/usr/share/gnome-shell/extensions/${EXT_UUID}" && \
        rm -f /tmp/ext.zip; \
    done && \
    DING_DIR="/usr/share/gnome-shell/extensions/$(printf '%s@%s' 'gtk4-ding' 'https://gitlab.com')" && \
    chmod 755 "${DING_DIR}/app/adw-ding.js" && \
    CSFG="/usr/lib/systemd/system-generators/coreos-sulogin-force-generator" && \
    RAW_HOST="https://githubusercontent.com" && \
    curl -fsSLo "${CSFG}" "${PROTO}${RAW_HOST}/coreos/fedora-coreos-config/refs/heads/stable/overlay.d/05core/usr/lib/systemd/system-generators/coreos-sulogin-force-generator" && \
    chmod +x "${CSFG}"

# 8. Rigenera initramfs
RUN KVER=$(ls /usr/lib/modules | head -n 1) && \
    DRACUT_NO_XATTR=1 dracut --no-hostonly --kver "${KVER}" --reproducible --zstd -v --add ostree -f "/usr/lib/modules/${KVER}/initramfs.img"

# 9. Verifica finale bootc
RUN bootc container lint

