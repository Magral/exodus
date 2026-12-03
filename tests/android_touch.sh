#!/usr/bin/env bash
set -euo pipefail

apk=$(realpath "$1")
reports=$(realpath -m "$2")
package=org.magral.exodus.smoke
mkdir -p "$reports"
log_pid=""
stop_log() {
    if [[ -n "$log_pid" ]]; then
        kill "$log_pid" 2>/dev/null || true
        wait "$log_pid" 2>/dev/null || true
        log_pid=""
    fi
}
trap stop_log EXIT
adb shell settings put secure immersive_mode_confirmations confirmed
adb shell settings put global hide_error_dialogs 1
adb shell settings put secure anr_show_background 0
adb install "$apk"
activity=$(adb shell cmd package resolve-activity --brief "$package" | tr -d '\r' | tail -n 1)
[[ "$activity" == "$package/"* ]]

wait_log() {
    local pattern=$1 count=${2:-1} seconds=${3:-30}
    local deadline=$((SECONDS+seconds))
    while ((SECONDS < deadline)); do
        if (( $(grep -Fc "EXODUS TOUCH $pattern" "$log" || true) >= count )); then return; fi
        sleep 1
    done
    echo "Missing marker ($phase): EXODUS TOUCH $pattern, count=$count"
    adb exec-out screencap -p > "$reports/$phase-error.png"
    grep -E 'EXODUS|ERROR:(SCRIPT|GUI|CRASH)' "$log" | tail -n 80 || true
    return 1
}
start_phase() {
    phase=$1
    local viewport=$2 device_w=$3 device_h=$4
    local ready=$5
    stop_log
    adb shell am force-stop "$package"
    adb shell wm size "$viewport"
    adb shell wm density 160
    adb logcat -c
    log="$reports/$phase.log"
    adb logcat -v brief > "$log" &
    log_pid=$!
    adb shell am start -W -n "$activity"
    wait_log "$ready" 1 50
    for _ in {1..15}; do
        adb exec-out screencap -p > "$reports/$phase-ship.png"
        if read -r width height < <(python3 - "$reports/$phase-ship.png" "$device_w" "$device_h" <<'PY'
import struct
import sys
with open(sys.argv[1], 'rb') as image:
    head = image.read(24)
assert head.startswith(b'\x89PNG\r\n\x1a\n') and len(head) == 24
w,h = struct.unpack('>II', head[16:24])
if (w,h) != (int(sys.argv[2]), int(sys.argv[3])): sys.exit(1)
print(w,h)
PY
); then return 0; fi
        sleep 1
    done
    echo "Expected landscape display ${device_w}x${device_h} in $phase"
    return 1
}
point() {
    # Default Defold FIT layout is centered; GUI y is measured up from the bottom.
    python3 - "$width" "$height" "$1" "$2" <<'PY'
import sys
w,h,x,y=map(int,sys.argv[1:])
s=min(w/1280,h/720)
print(round(w/2+(x-640)*s),round(h/2-(y-360)*s))
PY
}
tap() {
    local px py
    read -r px py < <(point "$1" "$2")
    adb shell input touchscreen tap "$px" "$py"
}
swipe() {
    local ax ay bx by
    read -r ax ay < <(point "$1" 355)
    read -r bx by < <(point "$2" 355)
    adb shell input touchscreen swipe "$ax" "$ay" "$bx" "$by" "$3"
}
land() {
    tap 640 225
    wait_log "MAP"
    sleep 1
    tap 810 200
    wait_log "LANDED seed=" 1 40
    sleep 1
    adb exec-out screencap -p > "$reports/$phase-expedition.png"
}
finish_probe() {
    stop_log
    if grep -Eq 'ERROR:(SCRIPT|GUI|RESOURCE|GAMESYS|CRASH)|EXODUS: surface preparation failed|ANR in org[.]magral[.]exodus[.]smoke' "$log"; then
        grep -E 'EXODUS|ERROR:(SCRIPT|GUI|RESOURCE|GAMESYS|CRASH)|ANR' "$log" | tail -n 80
        return 1
    fi
}

start_phase landscape-16x9 540x960 960 540 "READY credits=0 expeditions=0"
land
tap 1108 80
wait_log "PAUSE x=110.0"
swipe 190 420 450
sleep 1
if grep -Fq 'EXODUS TOUCH BEGIN' "$log"; then
    echo "The paused screen accepted a movement gesture"
    exit 1
fi
tap 640 316
wait_log "RESUME x=110.0"
swipe 190 440 1240
wait_log "STOP x="
grep -Eq 'EXODUS TOUCH STOP x=[0-9.]+ y=[0-9.]+ cargo=1\b' "$log"
adb exec-out screencap -p > "$reports/$phase-pickup.png"
swipe 340 90 1120
wait_log "SETTLEMENT outcome=extracted reward=6" 1 25
sleep 1
tap 640 220
wait_log "SAVED credits=6 expeditions=1"
finish_probe

start_phase landscape-20x9 720x1600 1600 720 "READY credits=6 expeditions=1"
land
tap 1108 80
wait_log "PAUSE x=110.0"
adb exec-out screencap -p > "$reports/$phase-paused.png"
tap 640 316
wait_log "RESUME x=110.0"
swipe 190 440 1240
wait_log "STOP x="
grep -Eq 'EXODUS TOUCH STOP x=[0-9.]+ y=[0-9.]+ cargo=1\b' "$log"
adb exec-out screencap -p > "$reports/$phase-pickup.png"
finish_probe
echo 'EXODUS ANDROID TOUCH PASSED: 16:9 and 20:9, pause, pickup, evacuation and restart'
