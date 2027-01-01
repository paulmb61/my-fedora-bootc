FROM quay.io/fedora/fedora-silverblue:45

# 1. Personalizza os-release e imposta lingua, tastiera e fuso orario italiani
RUN sed -i 's/^PRETTY_NAME=.*/PRETTY_NAME="Silverblue Mod AMD (bootc)"/' /usr/lib/os-release && \
    dnf install -y glibc-langpack-it && \
    echo 'LANG="it_IT.UTF-8"' > /etc/locale.conf && \
    echo 'KEYMAP="it"' > /etc/vconsole.conf && \
    ln -sf /usr/share/zoneinfo/Europe/Rome /etc/localtime && \
    dnf clean all && rm -rf /var/cache/dnf/*

# 2. Copia i file di sistema e gli script Flatpak in /
RUN dnf install -y gnome-text-editor gnome-calculator loupe showtime && dnf clean all && rm -rf /var/cache/dnf/*

COPY rootfs/ /
RUN chmod +x /usr/local/bin/flatpak-setup.sh && \
    systemctl enable flatpak-setup.service && \
    systemctl mask rpm-ostreed-automatic.timer bootc-fetch-apply-updates.timer

# 3. Abilita Negativo17 (multimedia), RPM Fusion Free (per amule) e COPR LACT
RUN PROTO="https://" && \
    FEDORA_VER=$(rpm -E %fedora) && \
    dnf config-manager addrepo --from-repofile="${PROTO}negativo17.org/repos/fedora-multimedia.repo" && \
    dnf install -y "${PROTO}mirrors.rpmfusion.org/free/fedora/rpmfusion-free-release-${FEDORA_VER}.noarch.rpm" && \
    dnf copr enable -y ilyaz/LACT

# 4. Sostituisci i codec multimedia con Negativo17 (Mesa resta ufficiale di Fedora 45 per RDNA 4 / R9700)
RUN FAILS=""; \
    dnf swap -y --from-repo=fedora-multimedia ffmpeg-free ffmpeg \
        || FAILS="$FAILS ffmpeg-free->ffmpeg"; \
    dnf swap -y --from-repo=fedora-multimedia libfdk-aac-free libfdk-aac \
        || FAILS="$FAILS libfdk-aac-free->libfdk-aac"; \
    dnf swap -y --from-repo=fedora-multimedia libavcodec-free libavcodec \
        || FAILS="$FAILS libavcodec-free->libavcodec"; \
    dnf swap -y OpenCL-ICD-Loader ocl-icd \
        || FAILS="$FAILS OpenCL-ICD-Loader->ocl-icd"; \
    if [ -n "$FAILS" ]; then \
        echo "ERRORE: swap falliti -> $FAILS" >&2; exit 1; \
    fi; \
    dnf install -y --repo=fedora-multimedia --allowerasing \
        libheif pipewire-libs-extra ffmpeg-libs && \
    dnf clean all && rm -rf /var/cache/dnf/*

# 5. Installa tutti i pacchetti RPM richiesti + firmware GPU aggiornati per R9700 (gfx12)
RUN dnf install -y \
        --exclude=google-noto-sans-cjk-vf-fonts \
        --exclude=default-fonts-cjk-sans \
        --exclude=totem-video-thumbnailer \
        --exclude=gnome-software-rpm-ostree \
        amd-gpu-firmware linux-firmware \
        libopenjph bootc fedora-repos-archive zstd sbsign \
        alsa-firmware apr apr-util distrobox ffmpegthumbnailer flatpak-spawn \
        fuse fzf grub2-tools-extra google-noto-sans-balinese-fonts \
        google-noto-sans-cjk-fonts google-noto-sans-javanese-fonts \
        google-noto-sans-sundanese-fonts htop just libcamera libcamera-tools \
        libcamera-ipa libimobiledevice-utils libratbag-ratbagd \
        lshw net-tools nvme-cli nvtop openssl \
        pam-u2f pam_yubico pamu2fcfg pipewire-plugin-libcamera powerstat \
        smartmontools squashfs-tools symlinks tcpdump tmux \
        traceroute usbmuxd vim wireguard-tools wl-clipboard xhost \
        xorg-x11-xauth yubikey-manager openssh-askpass gvfs-fuse gvfs-smb \
        gvfs-nfs gvfs-mtp adw-gtk3-theme ibus-unikey ibus-mozc \
        lact gparted gnome-tweaks yaru-theme amule jq unzip && \
    dnf clean all && rm -rf /var/cache/dnf/*

# 6. Rimuovi i pacchetti indesiderati e pulisci i repo temporanei
RUN dnf remove -y --noautoremove \
        gnome-software gnome-software-rpm-ostree firefox firefox-langpacks \
        fedora-flathub-remote fedora-third-party \
        fedora-workstation-repositories && \
    rm -f /etc/yum.repos.d/fedora-multimedia.repo && \
    dnf clean all

# 7. Igiene: residui repo COPR, cache e log
RUN rm -f /etc/yum.repos.d/*[Ll][Aa][Cc][Tt]*.repo && \
    rm -rf /run/dnf /run/selinux-policy && \
    dnf clean all && \
    rm -rf /var/cache/libdnf5 /var/cache/swcatalog /var/cache/ldconfig \
           /var/lib/dnf /var/cache/ibus && \
    rm -f /var/log/dnf5.log*

# 8. Installa le estensioni GNOME (307=Dash to Dock, 5263=DING, 7535=Accent Icons) + permessi + schemi glib + CoreOS sulogin generator
RUN PROTO="https://" && \
    EXT_HOST="extensions.gnome.org" && \
    SHELL_VER=$(gnome-shell --version | awk '{print $3}' | cut -d. -f1) && \
    mkdir -p /usr/share/gnome-shell/extensions && \
    for EXT_ID in 307 5263 7535; do \
        INFO_JSON=$(curl -fsSL "${PROTO}${EXT_HOST}/extension-info/?pk=${EXT_ID}&shell_version=${SHELL_VER}") && \
        EXT_UUID=$(echo "$INFO_JSON" | jq -r '.uuid') && \
        DL_URL=$(echo "$INFO_JSON" | jq -r '.download_url') && \
        if [ -z "$DL_URL" ] || [ "$DL_URL" = "null" ]; then \
            INFO_JSON=$(curl -fsSL "${PROTO}${EXT_HOST}/extension-info/?pk=${EXT_ID}") && \
            DL_URL=$(echo "$INFO_JSON" | jq -r '.shell_version_map | to_entries | max_by(.key | tonumber) | .value.pk as $vpk | "/download-extension/\($EXT_UUID).shell-extension.zip?version_tag=\($vpk)"'); \
        fi && \
        curl -fsSL "${PROTO}${EXT_HOST}${DL_URL}" -o /tmp/ext.zip && \
        mkdir -p "/usr/share/gnome-shell/extensions/${EXT_UUID}" && \
        unzip -qo /tmp/ext.zip -d "/usr/share/gnome-shell/extensions/${EXT_UUID}" && \
        if [ -d "/usr/share/gnome-shell/extensions/${EXT_UUID}/schemas" ]; then \
            glib-compile-schemas "/usr/share/gnome-shell/extensions/${EXT_UUID}/schemas"; \
        fi && \
        chmod -R a+rX "/usr/share/gnome-shell/extensions/${EXT_UUID}" && \
        rm -f /tmp/ext.zip; \
    done && \
    chmod 755 /usr/share/gnome-shell/extensions/*ding*/app/adw-ding.js && \
    CSFG="/usr/lib/systemd/system-generators/coreos-sulogin-force-generator" && \
    GH_SUB="raw." && \
    GH_DOM="githubusercontent.com" && \
    curl -fsSLo "${CSFG}" "${PROTO}${GH_SUB}${GH_DOM}/coreos/fedora-coreos-config/refs/heads/stable/overlay.d/05core/usr/lib/systemd/system-generators/coreos-sulogin-force-generator" && \
    chmod +x "${CSFG}"

# 9. Configurazione dracut per GPU AMD (amdgpu nel initramfs, KMS early)
RUN printf '%s\n' \
        '# Driver GPU AMD incluso nel initramfs.' \
        '# Il initramfs viene rigenerato a build time (step 10).' \
        'force_drivers+=" amdgpu "' \
        '' \
        '# Immagine solo AMD: nouveau non serve; i915 resta disponibile per iGPU Intel.' \
        'omit_drivers+=" nouveau "' \
        > /usr/lib/dracut/dracut.conf.d/99-amdgpu.conf && \
    grep -q 'force_drivers.*amdgpu' /usr/lib/dracut/dracut.conf.d/99-amdgpu.conf

# 10. Rigenera initramfs e verifica presenza del modulo amdgpu
RUN set -e; \
    KVER=$(rpm -q --qf '%{VERSION}-%{RELEASE}.%{ARCH}\n' kernel-core 2>/dev/null | sort -V | tail -1); \
    if [ -z "$KVER" ]; then echo "ERRORE: kernel-core non installato" >&2; exit 1; fi; \
    if [ ! -d "/usr/lib/modules/$KVER" ]; then echo "ERRORE: /usr/lib/modules/$KVER non esiste" >&2; exit 1; fi; \
    echo ">>> Initramfs per kernel: $KVER"; \
    DRACUT_NO_XATTR=1 dracut --no-hostonly --kver "$KVER" --reproducible --zstd -v --add ostree -f "/usr/lib/modules/$KVER/initramfs.img"; \
    L=$(lsinitrd "/usr/lib/modules/$KVER/initramfs.img"); \
    echo "$L" | grep -q 'amdgpu\.ko' \
        || { echo "ERRORE: amdgpu NON presente nell'initramfs di $KVER" >&2; exit 1; }; \
    echo ">>> OK: modulo amdgpu presente nell'initramfs"; \
    if [ -z "$(ls -A /usr/lib/firmware/amdgpu 2>/dev/null)" ]; then \
        echo "ATTENZIONE: /usr/lib/firmware/amdgpu vuoto, verificare amd-gpu-firmware" >&2; \
    fi

# 11. Verifica finale bootc
RUN bootc container lint
