#!/bin/bash

set -euo pipefail

USB="${1:-}"
MODE="${2:-}"
MODE="${MODE^^}"

if [ -t 1 ]; then
    BOLD=$'\e[1m' DIM=$'\e[2m' RED=$'\e[31m' GREEN=$'\e[32m'
    YELLOW=$'\e[33m' CYAN=$'\e[36m' RESET=$'\e[0m'
else
    BOLD="" DIM="" RED="" GREEN="" YELLOW="" CYAN="" RESET=""
fi

FRAMES=('|' '/' '-' '\')

ok()    { printf '\r\e[K  %s[ OK ]%s %s\n' "$GREEN" "$RESET" "$1"; }
fail()  { printf '\r\e[K  %s[FAIL]%s %s\n' "$RED" "$RESET" "$1" >&2; exit 1; }
field() { printf '  %s%-10s%s %s\n' "$DIM" "$1" "$RESET" "$2"; }

banner() {
    local line
    echo
    while IFS= read -r line; do
        printf '%s%s%s\n' "$CYAN$BOLD" "$line" "$RESET"
        sleep 0.06
    done <<'EOF'
   _  _         _                 ___  ___
  | \| |_  _ __| |___ ___ _ _    / _ \/ __|
  | .` | || / _| / -_) _ \ ' \  | (_) \__ \
  |_|\_|\_,_\__|_\___\___/_||_|  \___/|___/
EOF
    printf '  %sUSB Flash Utility%s\n\n' "$DIM" "$RESET"
}

spin() {
    local pid=$1 msg=$2 i=0
    while kill -0 "$pid" 2>/dev/null; do
        printf '\r  %s[ %s  ]%s %s' "$CYAN" "${FRAMES[i++ % 4]}" "$RESET" "$msg"
        sleep 0.1
    done
}

draw_bar() {
    local done_bytes=$1 total=$2 frame=$3 width=30
    local pct=$(( done_bytes * 100 / total ))
    local fill=$(( pct * width / 100 ))
    local bar rest
    printf -v bar '%*s' "$fill" ''
    printf -v rest '%*s' "$(( width - fill ))" ''
    bar=${bar// /#}
    rest=${rest// /.}
    printf '\r\e[K  %s %s[%s%s]%s %3d%%  %d/%d MiB' \
        "$frame" "$CYAN" "$bar" "$rest" "$RESET" "$pct" \
        "$(( done_bytes / 1048576 ))" "$(( total / 1048576 ))"
}

usage() {
    echo
    echo "  Usage: $0 <device> <BIOS|UEFI>"
    echo "  Example: $0 /dev/sdX UEFI"
    echo
    exit 1
}

[ -n "$USB" ] && [ -n "$MODE" ] || usage

case "$MODE" in
    BIOS) IMAGE="runable/BIOSRun/os.img";   TITLE="NucleonOS BIOS 32-bit" ;;
    UEFI) IMAGE="runable/UEFIRun/esp.img";  TITLE="NucleonOS UEFI x86_64" ;;
    *)    printf '\n  Invalid mode: %s\n' "$MODE"; usage ;;
esac

banner

if [ ! -b "$USB" ]; then
    lsblk
    echo
    fail "$USB is not a block device"
fi

[ "$(lsblk -dno TYPE "$USB")" = "disk" ] || fail "$USB is not a whole disk (use /dev/sdX, not /dev/sdX1)"

if lsblk -nro MOUNTPOINT "$USB" | grep -xE '/|/home|/boot|/boot/efi|\[SWAP\]' >/dev/null; then
    fail "$USB holds your running system, aborting"
fi

[ -f "$IMAGE" ] || fail "Image not found: $IMAGE"

SIZE=$(stat -c %s "$IMAGE")
[ "$SIZE" -gt 0 ] || fail "Image is empty: $IMAGE"
[ "$SIZE" -le "$(lsblk -bdno SIZE "$USB")" ] || fail "Image is larger than $USB"

field "Build"  "$TITLE"
field "Image"  "$IMAGE ($(numfmt --to=iec "$SIZE"))"
field "Target" "$USB"
echo
lsblk -o NAME,SIZE,MODEL,MOUNTPOINT "$USB" | sed 's/^/    /'
echo
printf '  %sWARNING:%s all data on %s will be erased.\n\n' "$YELLOW$BOLD" "$RESET" "$USB"

read -r -p "  Type 'yes' to continue: " CONFIRM
if [ "$CONFIRM" != "yes" ]; then
    printf '\n  Aborted. Nothing was written.\n\n'
    exit 0
fi

sudo -v
echo

for part in $(lsblk -lnpo NAME "$USB"); do
    if findmnt -rn -S "$part" >/dev/null; then
        sudo umount "$part" || fail "Could not unmount $part"
    fi
done
ok "Partitions unmounted"

LOG=$(mktemp)

cleanup() {
    printf '\e[?25h'
    rm -f "$LOG"
}

abort() {
    sudo pkill -f "of=$USB bs=4M" 2>/dev/null || true
    printf '\n\n  %sInterrupted.%s The USB drive is incomplete.\n\n' "$RED" "$RESET"
    exit 130
}

trap cleanup EXIT
trap abort INT TERM
printf '\e[?25l'

sudo env LC_ALL=C dd if="$IMAGE" of="$USB" bs=4M iflag=fullblock oflag=direct \
    conv=fsync status=progress 2>"$LOG" &
DD_PID=$!

i=0
while kill -0 "$DD_PID" 2>/dev/null; do
    written=$(tail -c 300 "$LOG" | tr '\r' '\n' | awk '/bytes.*copied/ {n=$1} END {print n+0}')
    [ "$written" -le "$SIZE" ] || written=$SIZE
    draw_bar "$written" "$SIZE" "${FRAMES[i++ % 4]}"
    sleep 0.2
done

if ! wait "$DD_PID"; then
    echo
    cat "$LOG" >&2
    fail "Write failed"
fi

draw_bar "$SIZE" "$SIZE" " "
echo
ok "Image written"

sync &
SYNC_PID=$!
spin "$SYNC_PID" "Flushing buffers..."
wait "$SYNC_PID" || fail "Sync failed"
ok "Buffers flushed"

printf '\n  %sDone.%s %s is ready on %s.\n\n' "$GREEN$BOLD" "$RESET" "$TITLE" "$USB"