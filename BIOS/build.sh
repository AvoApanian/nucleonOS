#!/bin/sh
# Build BIOS 32 bits. Besoin : nasm, g++ (-m32), ld, objcopy. Test : ./build.sh run
set -e
cd "$(dirname "$0")"
mkdir -p build
CXXFLAGS="-m32 -ffreestanding -fno-pie -fno-exceptions -fno-rtti -fno-stack-protector -fno-threadsafe-statics -fno-asynchronous-unwind-tables -mno-sse -mno-mmx -O2"

objs=""
for f in kernel/main.cpp kernel/ACPI/*.cpp driver/*/*.cpp; do
    o="build/$(basename "$f" .cpp).o"
    g++ $CXXFLAGS -c "$f" -o "$o"
    objs="$objs $o"
done
nasm -f elf32 kernel/start.asm -o build/start.o
ld -m elf_i386 -T kernel/linker.ld build/start.o $objs -o build/kernel.elf
objcopy -O binary build/kernel.elf build/kernel.bin

nasm -f bin bootloader/stage2.asm -o build/stage2.bin
S2=$(( ($(wc -c < build/stage2.bin) + 511) / 512 ))
K=$(( ($(wc -c < build/kernel.bin) + 511) / 512 ))
# lecture INT 13h en un seul appel, a partir de 0x10000
[ "$K" -le 127 ] || { echo "kernel > 127 secteurs : boot.asm doit lire en plusieurs fois"; exit 1; }
printf 'STAGE2_SECTORS equ %s\nKERNEL_SECTORS equ %s\nKERNEL_LBA equ %s\n' $S2 $K $((1 + S2)) > build/config.inc
nasm -f bin -I build/ bootloader/boot.asm -o build/boot.bin

dd if=/dev/zero of=build/os.img bs=512 count=2880 status=none
dd if=build/boot.bin of=build/os.img conv=notrunc status=none
dd if=build/stage2.bin of=build/os.img bs=512 seek=1 conv=notrunc status=none
dd if=build/kernel.bin of=build/os.img bs=512 seek=$((1 + S2)) conv=notrunc status=none
echo "OK : build/os.img ($K secteurs kernel)"
[ "$1" = run ] && qemu-system-i386 -drive format=raw,file=build/os.img || true
