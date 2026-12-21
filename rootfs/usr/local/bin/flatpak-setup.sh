#!/usr/bin/bash
set -euo pipefail

# Aggiunge il remote Flathub a livello di sistema
flatpak remote-add --if-not-exists --system flathub https://flathub.org

# Installa i Flatpak di sistema richiesti
flatpak install --system --noninteractive --or-update flathub \
    org.gnome.seahorse.Application \
    org.gnome.TextEditor \
    org.gnome.Calculator \
    org.gnome.Loupe \
    org.gnome.Showtime \
    org.gnome.Papers \
    org.mozilla.firefox \
    io.github.kolunmi.Bazaar \
    com.ranfdev.DistroShelf \
    com.github.tchx84.Flatseal \
    org.videolan.VLC \
    org.avidemux.Avidemux \
    org.gimp.GIMP \
    ca.desrt.dconf-editor \
    io.gitlab.adhami3310.Impression \
    com.mattjakeman.ExtensionManager
