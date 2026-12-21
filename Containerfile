FROM quay.io/fedora/fedora-bootc:45

# 1. Installa l'ambiente desktop GNOME (equivalente a Silverblue)
RUN dnf group install -y --nobest workstation-product-environment && \
    dnf clean all

# 2. Imposta l'avvio grafico con GDM
RUN systemctl enable gdm.service && \
    systemctl set-default graphical.target

# 3. Copia eventuali configurazioni personalizzate (es. systemd units, /etc)
COPY rootfs/ /

# 4. Verifica che l'immagine sia valida e avviabile secondo gli standard bootc
RUN bootc container lint
