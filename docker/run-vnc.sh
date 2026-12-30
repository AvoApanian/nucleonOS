#!/bin/bash
set -e

MODE="$1"

case "$MODE" in
	bios)
		echo "[BUILD] NucleonOS BIOS"
		make bios

		exec qemu-system-x86_64 \
			-drive file=runable/BIOSRun/os.img,format=raw \
			-vga std \
			-display vnc=0.0.0.0:1
		;;

	uefi)
		echo "[BUILD] NucleonOS UEFI"
		make uefi runable/UEFIRun/esp.img

		OVMF_CODE="/usr/share/OVMF/OVMF_CODE_4M.fd"
		OVMF_VARS_TEMPLATE="/usr/share/OVMF/OVMF_VARS_4M.fd"
		OVMF_VARS="runable/UEFIRun/OVMF_VARS.fd"

		rm -f "$OVMF_VARS"
		cp "$OVMF_VARS_TEMPLATE" "$OVMF_VARS"

		exec qemu-system-x86_64 \
			-machine pc \
			-drive if=pflash,format=raw,readonly=on,file="$OVMF_CODE" \
			-drive if=pflash,format=raw,file="$OVMF_VARS" \
			-drive file=runable/UEFIRun/esp.img,format=raw,if=ide \
			-boot menu=off \
			-vga std \
			-display vnc=0.0.0.0:1
		;;

	*)
		echo "Usage: run-vnc bios|uefi"
		exit 1
		;;
esac
