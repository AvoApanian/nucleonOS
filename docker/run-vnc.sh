#!/bin/bash

set -e

MODE="$1"

if [ -z "$MODE" ]; then
	echo "Usage: run-vnc bios|uefi"
	exit 1
fi

case "$MODE" in
	bios)
		echo "[BUILD] NucleonOS BIOS"
		make bios

		IMAGE="runable/BIOSRun/os.img"

		qemu-system-x86_64 \
			-drive file="$IMAGE",format=raw \
			-display vnc=0.0.0.0:1
		;;

	uefi)
		echo "[BUILD] NucleonOS UEFI"
		make uefi runable/UEFIRun/esp.img

		OVMF_CODE="$(find /usr/share/OVMF /usr/share/edk2 \
			-type f -name 'OVMF_CODE*.fd' 2>/dev/null | head -n1)"

		OVMF_VARS_TEMPLATE="$(find /usr/share/OVMF /usr/share/edk2 \
			-type f -name 'OVMF_VARS*.fd' 2>/dev/null | head -n1)"

		if [ -z "$OVMF_CODE" ] || [ -z "$OVMF_VARS_TEMPLATE" ]; then
			echo "Erreur : OVMF introuvable."
			exit 1
		fi

		OVMF_VARS="runable/UEFIRun/OVMF_VARS.fd"

		if [ ! -f "$OVMF_VARS" ]; then
			cp "$OVMF_VARS_TEMPLATE" "$OVMF_VARS"
		fi

		qemu-system-x86_64 \
			-drive format=raw,file=runable/UEFIRun/esp.img \
			-drive if=pflash,format=raw,readonly=on,file="$OVMF_CODE" \
			-drive if=pflash,format=raw,file="$OVMF_VARS" \
			-boot menu=off \
			-display vnc=0.0.0.0:1
		;;

	*)
		echo "Mode invalide : $MODE"
		exit 1
		;;
esac
