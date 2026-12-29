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

COPY docker/run-vnc.sh /usr/local/bin/run-vnc

RUN chmod +x /usr/local/bin/run-vnc

CMD ["bash"]
