<div align="center">

<pre>
 _  _         _                 ___  ___
| \| |_  _ __| |___ ___ _ _    / _ \/ __|
| .` | || / _| / -_) _ \ ' \  | (_) \__ \
|_|\_|\_,_\__|_\___\___/_||_|  \___/|___/
</pre>

**A hobby operating system for BIOS (32-bit) and UEFI (x86_64), designed with the goal of simulating a virtual universe based on the fundamental laws of quantum physics and astrophysics :)**

[Quick start](#quick-start) · [Commands](#commands) · [USB](#boot-on-real-hardware)

</div>

---

## Quick start

You need Git and Docker. The compiler, assembler, QEMU and OVMF all live inside the image.

```bash
git clone https://github.com/AvoApanian/nucleonOS.git
cd nucleonOS
chmod +x nucleonos

docker build -t nucleonos-dev .

./nucleonos build uefi
./nucleonos run uefi
```

No display, or QEMU won't open a window? Run it in your browser:

```bash
./nucleonos run-browser uefi
```

Open the URL printed in the terminal and leave the process running.

## Commands

```text
./nucleonos help                         list commands

./nucleonos build       <bios|uefi>      build a disk image
./nucleonos run         <bios|uefi>      boot in native QEMU
./nucleonos run-browser <bios|uefi>      boot in QEMU through noVNC

./nucleonos usb-list                     list block devices
./nucleonos usb-write   /dev/sdX <mode>  flash an image to a USB drive
```

| Mode   | Image                      |
|:-------|:---------------------------|
| `bios` | `runable/BIOSRun/os.img`   |
| `uefi` | `runable/UEFIRun/esp.img`  |

## Boot on real hardware

> [!CAUTION]
> Writing an image **erases the drive**. Check the device name twice.

USB writing is Linux only.

```bash
./nucleonos usb-list
./nucleonos usb-write /dev/sdX uefi
```

Target the whole disk (`/dev/sda`), never a partition (`/dev/sda1`).

Before writing, the script checks the mode, the device, mounted system partitions and the image size. Nothing is written until you type `yes`.

---

<div align="center">

Experimental project. Testing, feedback and contributions are welcome :)

</div>
