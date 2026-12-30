FROM debian:bookworm

ENV DEBIAN_FRONTEND=noninteractive

RUN apt-get update && apt-get install -y \
    build-essential \
    g++-multilib \
    gcc-multilib \
    binutils \
    nasm \
    make \
    qemu-system-x86 \
    ovmf \
    dosfstools \
    mtools \
    coreutils \
    findutils \
    bash \
    novnc \
    websockify \
    python3 \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /src

RUN ln -s /usr/share/novnc/utils/novnc_proxy /usr/local/bin/novnc_proxy

COPY docker/run-qemu.sh /usr/local/bin/run-qemu
COPY docker/run-vnc.sh /usr/local/bin/run-vnc

RUN chmod +x /usr/local/bin/run-vnc /usr/local/bin/run-qemu

CMD ["bash"]
