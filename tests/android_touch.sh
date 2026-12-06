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

wait_marker() {
    local pattern=$1 count=$2 seconds=$3
    local deadline=$((SECONDS+seconds))
    while ((SECONDS < deadline)); do
        if (( $(grep -Fc "EXODUS TOUCH $pattern" "$log" || true) >= count )); then return; fi
        sleep 1
    done
    return 1
}
report_error() {
    echo "$phase: $*"
    adb exec-out screencap -p > "$reports/$phase-error.png"
    grep -E 'EXODUS|ERROR:(SCRIPT|GUI|CRASH)' "$log" | tail -n 80 || true
    adb shell dumpsys window displays > "$reports/$phase-window.txt" || true
    return 1
}
wait_log() {
    wait_marker "$1" "${2:-1}" "${3:-30}" || report_error "Missing marker: EXODUS TOUCH $1"
}
focused_game() {
    local windows focus
    # Android 35 reports mCurrentFocus on its display dump, not its window list.
    windows=$(adb shell dumpsys window displays) || return 1
    focus=$(grep -E 'mCurrentFocus[[:space:]]*=' <<< "$windows") || return 1
    [[ "$focus" == *"$package/"* ]]
}
launch_game() {
    local next
    next=$(grep -Fc "EXODUS TOUCH $phase_ready" "$log" || true)
    adb shell am start -W -n "$activity" || return 1
    wait_log "$phase_ready" "$((next+1))" 50
}
game_failed_or_started() {
    grep -Eq 'EXODUS TOUCH MAP|ERROR:(SCRIPT|GUI|RESOURCE|GAMESYS|CRASH)|Fatal signal|FATAL EXCEPTION|ANR in org[.]magral[.]exodus[.]smoke' "$log"
}
recover_launcher_anr() {
    # Only the disposable API 35 launcher is behind this dialog, not the game.
    [[ "$startup_recovered" == "false" ]] || return 1
    ! game_failed_or_started || return 1
    local windows
    windows=$(adb shell dumpsys window displays) || return 1
    grep -Fq 'Application Not Responding: com.android.launcher3}' <<< "$windows" || return 1
    local focused_app
    focused_app=$(grep -F "mFocusedApp=" <<< "$windows") || return 1
    [[ "$focused_app" == *" $package/"* ]] || return 1
    printf '%s\n' "$windows" > "$reports/$phase-launcher-anr-window.txt"
    adb exec-out screencap -p > "$reports/$phase-launcher-anr.png" || return 1
    startup_recovered=true
    echo "$phase: closing the unresponsive emulator launcher before the first map action"
    adb shell am force-stop com.android.launcher3 || return 1
}
recover_late_emulator_overlay() {
    # The fresh API 35 image can apply the Pixel 6 overlay after reporting boot complete.
    # Recover once before a successful map action, not after a crash or during gameplay.
    [[ "$startup_recovered" == "false" ]] || return 1
    ! adb shell pidof "$package" >/dev/null 2>&1 || return 1
    grep -Fq "onHandleForceStop: [$package]" "$log" || return 1
    grep -Fq '/product/overlay/EmulationPixel6/EmulationPixel6Overlay.apk' "$log" || return 1
    ! game_failed_or_started || return 1
    startup_recovered=true
    echo "$phase: Android applied the device overlay during startup; relaunching once"
    launch_game
}
capture_ship() {
    local device_w=$1 device_h=$2
    for _ in {1..15}; do
        if ! focused_game; then sleep 1; continue; fi
        adb exec-out screencap -p > "$reports/$phase-ship.png"
        if read -r width height < <(python3 - "$reports/$phase-ship.png" "$device_w" "$device_h" <<'PYPNG'
import struct
import sys
with open(sys.argv[1], 'rb') as image:
    head = image.read(24)
assert head.startswith(b'\x89PNG\r\n\x1a\n') and len(head) == 24
w,h = struct.unpack('>II', head[16:24])
if (w,h) != (int(sys.argv[2]), int(sys.argv[3])): sys.exit(1)
print(w,h)
PYPNG
); then return 0; fi
        sleep 1
    done
    return 1
}
wait_for_emulator_theme() {
    local deadline=$((SECONDS + 35)) prev="" now="" focus="" stable=0
    while ((SECONDS < deadline)); do
        now=$(adb shell cmd overlay list --user 0 | tr -d '\r' | LC_ALL=C sort)
        focus=$(adb shell dumpsys window displays | grep -m1 'mCurrentFocus=' || true)
        if [[ "$focus" == *'Application Not Responding: com.android.launcher3'* ]]; then
            adb shell am force-stop com.android.launcher3
            stable=0
        elif [[ -n "$now" && "$now" == "$prev" && "$focus" == *launcher* ]]; then
            stable=$((stable+1))
            if ((stable >= 4)); then return 0; fi
        else
            stable=0
        fi
        prev=$now
        sleep 1
    done
    printf '%s\n' "$now" > "$reports/$phase-emulator-overlays.txt"
    printf '%s\n' "$focus" > "$reports/$phase-emulator-focus.txt"
    echo "The fresh Android emulator theme did not settle before EXODUS launch"
    return 1
}
start_phase() {
    phase=$1
    local viewport=$2
    device_w=$3
    device_h=$4
    phase_ready=$5
    startup_recovered=false
    stop_log
    adb shell am force-stop "$package"
    adb shell wm size "$viewport"
    adb shell wm density 160
    if [[ "$phase" == "landscape-16x9" ]]; then wait_for_emulator_theme; else sleep 1; fi
    adb logcat -c
    log="$reports/$phase.log"
    adb logcat -v brief > "$log" &
    log_pid=$!
    launch_game
    if ! capture_ship "$device_w" "$device_h"; then
        { recover_launcher_anr || recover_late_emulator_overlay; } && capture_ship "$device_w" "$device_h" ||
            report_error "Expected focused EXODUS window at ${device_w}x${device_h}"
    fi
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
open_journal_orbit() {
    local target=$1
    local expected="JOURNAL ROUTE planet=1:2 target=$target"
    # The probe can log the new screen before the emulator has presented it.
    sleep .35
    focused_game || report_error "Lost game focus before opening the $target orbit"
    tap 826 113
    if ! wait_marker "$expected" 1 8; then
        focused_game || report_error "Lost game focus while opening the $target orbit"
        ! grep -Fq 'EXODUS TOUCH MAP' "$log" ||
            report_error "The notebook did not open the expected $target orbit"
        tap 826 113
        wait_log "$expected"
    fi
    wait_log "PLANET system=1 orbit=2 landable=true"
    sleep .35
}
land() {
    if focused_game; then tap 640 225; fi
    if ! wait_marker "MAP" 1 9; then
        if recover_launcher_anr || recover_late_emulator_overlay; then
            capture_ship "$device_w" "$device_h" || report_error "EXODUS did not regain focus"
            tap 640 225
        fi
        wait_log "MAP"
    fi
    sleep 1
    wait_log "PLANET system=1 orbit=4 landable=true"
    if [[ "$phase" == "landscape-16x9" ]]; then
        tap 190 465
        wait_log "PLANET system=2 orbit=1 landable=false"
        tap 426 465
        wait_log "PLANET system=2 orbit=2 landable=false"
        wait_log "ORBIT ART planet=2:2"
        adb exec-out screencap -p > "$reports/$phase-scan.png"
        tap 810 200
        sleep 1
        if grep -Fq 'EXODUS TOUCH LANDED' "$log"; then
            report_error "A scan-only planet accepted landing"
        fi
        tap 190 516
        wait_log "PLANET system=1 orbit=4 landable=true" 2
    fi
    adb exec-out screencap -p > "$reports/$phase-map.png"
    tap 810 200
    wait_log "LANDED seed=" 1 40
    wait_log "FAUNA TEXTURE preset=fauna slot=fauna"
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

start_phase landscape-16x9 540x960 960 540 "READY credits=0 expeditions=0 module=pulse"
tap 207 185
wait_log "SHIP MANIFEST credits=0 parts=0 archives=0 core=false echo=false membrane=false chart=false"
sleep .35
adb exec-out screencap -p > "$reports/$phase-manifest-empty.png"
tap 314 117
sleep .35
tap 475 308
wait_log "MODULE UNAVAILABLE id=resonator"
tap 805 308
wait_log "MODULE UNAVAILABLE id=focus"
tap 640 308
wait_log "MODULE UNAVAILABLE id=ring"
tap 640 369
wait_log "MODULE UNAVAILABLE id=chill"
if grep -Fq 'EXODUS TOUCH MODULE PURCHASE' "$log"; then
    report_error "A module was bought without enough credits"
fi
if grep -Fq 'EXODUS TOUCH VERSION CHECK' "$log"; then
    report_error "Version metadata was requested without a player action"
fi
tap 640 145
wait_log "VERSION CHECK requested"
wait_log "VERSION CHECK result=" 1 24
grep -Eq 'EXODUS TOUCH VERSION CHECK result=(available|current|unpublished|limited|network|unavailable)$' "$log" ||
    report_error "The version button did not report a valid metadata or network status"
adb exec-out screencap -p > "$reports/$phase-version-check.png"
tap 805 369
wait_log "MODULE SELECT id=arc"
adb exec-out screencap -p > "$reports/$phase-module.png"
land
wait_log "MODULE ACTIVE id=arc"
tap 1108 80
wait_log "PAUSE x=110.0"
tap 640 174
wait_log "FIELD AUDIO enabled=false"
tap 640 174
wait_log "FIELD AUDIO enabled=true"
swipe 190 420 450
sleep 1
if [[ "$(grep -Fc 'FIELD AUDIO enabled=false' "$log")" != 1 ]] || grep -Fq 'EXODUS TOUCH BEGIN' "$log"; then
    echo "The paused swipe moved the player or toggled audio"
    exit 1
fi
tap 640 316
wait_log "RESUME x=110.0"
swipe 190 440 1240
wait_log "STOP x="
grep -Eq 'EXODUS TOUCH STOP x=[0-9.]+ y=[0-9.]+ cargo=1\b' "$log"
adb exec-out screencap -p > "$reports/$phase-pickup.png"
swipe 340 90 1120
wait_log "EXTRACTION DISPLAY return"
wait_log "PAD ACTIVE biome=forest cargo=1"
wait_log "EXTRACTION DISPLAY docking"
wait_log "SETTLEMENT outcome=extracted reward=6" 1 25
wait_log "SAVED credits=6 expeditions=1"
tap 640 220
# Land on the icy route without restarting: the texture from Eridan IV must be replaced.
tap 640 225
wait_log "MAP" 2
tap 426 465
wait_log "PLANET system=1 orbit=2 landable=true"
wait_log "ORBIT ART planet=1:2"
adb exec-out screencap -p > "$reports/$phase-ice-map.png"
tap 810 200
wait_log "LANDED seed=" 2 40
grep -Eq 'EXODUS TOUCH LANDED seed=[0-9]+ planet=1:2 biome=frozen' "$log" ||
    report_error "Second landing was not on the frozen Eridan II"
wait_log "FAUNA TEXTURE preset=ice_fauna slot=fauna"
wait_log "ICE RADAR veins=3 hazards=10"
wait_log "ICE WEATHER banks=12"
wait_log "ICE BEACON x="
sleep 1
adb exec-out screencap -p > "$reports/$phase-ice-expedition.png"
# Exercise the guaranteed route after the terrain changed, not just its start screen.
swipe 190 440 1240
wait_log "STOP x=" 3
awk '/planet=1:2 biome=frozen/{ice=1} ice && /EXODUS TOUCH STOP x=.* cargo=1$/ { found=1 } END { exit !found }' "$log" ||
    report_error "The first resource on Eridan II was not collected"
wait_log "ICE RADAR remaining=2"
adb exec-out screencap -p > "$reports/$phase-ice-pickup.png"
# Return along the cleared corridor and recover the frozen world's different reward.
swipe 340 90 1320
wait_log "EXTRACTION DISPLAY return" 2
wait_log "PAD ACTIVE biome=frozen cargo=1"
wait_log "EXTRACTION DISPLAY docking" 2
wait_log "SETTLEMENT outcome=extracted reward=8" 1 25
adb exec-out screencap -p > "$reports/$phase-ice-extracted.png"
wait_log "SAVED credits=14 expeditions=2"
finish_probe

# Force-stop from the settlement screen without dismissing it.
start_phase landscape-20x9 720x1600 1600 720 "READY credits=14 expeditions=2 module=arc"
land
tap 1108 80
wait_log "PAUSE x=110.0"
adb exec-out screencap -p > "$reports/$phase-paused.png"
tap 640 316
wait_log "RESUME x=110.0"
swipe 190 440 1240
wait_log "STOP x="
pickup_pattern='EXODUS TOUCH STOP x=[0-9.]+ y=[0-9.]+ cargo=1\b'
if ! grep -Eq "$pickup_pattern" "$log"; then
    # A busy emulator can move east correctly but release before the pickup radius.
    # Only continue once from a verified approach along the intended row.
    awk '/EXODUS TOUCH STOP x=/ {
        split($0,fields,"STOP x="); split(fields[2],parts," ");
        x=parts[1]+0; y=substr(parts[2],3)+0;
        if (x>=180 && x<222 && y>=250 && y<=260 && parts[3]=="cargo=0") ok=1;
    } END { exit !ok }' "$log" || report_error "Unexpected 20:9 movement before pickup"
    swipe 190 440 550
    wait_log "STOP x=" 2
fi
grep -Eq "$pickup_pattern" "$log" || report_error "The first resource was not collected in 20:9"
# The terrain, not the HUD, extends beyond the old left boundary at x=80.
grep -Eq 'EXODUS TOUCH FIELD WIDTH 1[3-4][0-9][0-9]$' "$log" ||
    report_error "The 20:9 expedition did not widen the field"
edge_count=$(grep -Fc 'EXODUS TOUCH BEGIN x=' "$log" || true)
tap 54 355
wait_log "BEGIN x=" "$((edge_count+1))"
# Emulator cutout insets shift the physical-to-logical origin. Use the x
# from this actual touch rather than assuming a zero-inset screen.
edge_x=$(sed -n 's/.*EXODUS TOUCH BEGIN x=\([-0-9.]*\) y=.*/\1/p' "$log" | tail -1)
awk -v x="$edge_x" 'BEGIN { exit !(x != "" && x+0 < 80) }' ||
    report_error "The extra left strip did not receive the touch"
adb exec-out screencap -p > "$reports/$phase-pickup.png"
tap 1108 80
wait_log "CHECKPOINT cargo=1 x="
sleep 1
saved_x=$(awk -F 'x=' '/EXODUS TOUCH CHECKPOINT cargo=1 x=/ { value=$2 } END { print value }' "$log")
test -n "$saved_x"
finish_probe

start_phase landscape-20x9-restore 720x1600 1600 720 "READY credits=14 expeditions=3 module=arc"
wait_log "RESTORED cargo=1 x=$saved_x" 1 40
wait_log "PAUSE x=$saved_x"
adb exec-out screencap -p > "$reports/$phase-checkpoint.png"
tap 640 316
wait_log "RESUME x=$saved_x"
swipe 340 90 1320
wait_log "SETTLEMENT outcome=extracted reward=6" 1 25
wait_log "SAVED credits=20 expeditions=3"
wait_log "TERMINAL BACKUP saved=true"
finish_probe

# Reopen on the paid-out ship before starting the abandonment scenario.
# Do not send a map tap on the same animation frame as dismissing the results.
start_phase landscape-20x9-abandon 720x1600 1600 720 "READY credits=20 expeditions=3 module=arc"
grep -Fq 'EXODUS: bootstrap ready; state=SHIP' "$log" ||
    report_error "A paid-out expedition reopened instead of the ship"
land
swipe 190 440 1460
wait_log "STOP x="
# As in the 20:9 recovery route, a slow emulator can drop the swipe
# just before the guaranteed pickup. Extend only that verified approach.
for attempt in {1..2}; do
    if grep -Eq 'EXODUS TOUCH STOP x=.* cargo=[1-8]$' "$log"; then break; fi
    position=$(awk 'END { print int(x) } /EXODUS TOUCH STOP x=/ {
        sub(/.*STOP x=/, ""); x=$1
    }' "$log")
    ((position >= 195 && position < 245)) ||
        report_error "Unexpected position before abandonment pickup: $position"
    swipe 190 440 520
    wait_log "STOP x=" "$((attempt+1))"
done
tap 1108 80
wait_log "CHECKPOINT cargo="
grep -Eq "EXODUS TOUCH CHECKPOINT cargo=[1-8] x=" "$log" ||
    report_error "No unbanked cargo was present on the abandoned expedition"
adb exec-out screencap -p > "$reports/$phase-manifest.png"
tap 640 247
wait_log "ABANDON ARMED"
adb exec-out screencap -p > "$reports/$phase-confirm.png"
if grep -Fq 'EXODUS TOUCH SETTLEMENT outcome=abandoned' "$log"; then
    report_error "Abandonment occurred before confirmation"
fi
tap 640 247
wait_log "SETTLEMENT outcome=abandoned reward=0"
wait_log "SAVED credits=20 expeditions=4"
wait_log "TERMINAL BACKUP saved=true"
adb exec-out screencap -p > "$reports/$phase-abandoned.png"
finish_probe

start_phase landscape-20x9-after-abandon 720x1600 1600 720 "READY credits=20 expeditions=4 module=arc"
tap 207 185
wait_log "SHIP MANIFEST credits=20"
sleep .35
adb exec-out screencap -p > "$reports/$phase-manifest-after-abandon.png"
grep -Fq 'EXODUS: bootstrap ready; state=SHIP' "$log" ||
    report_error "A finished expedition was restored instead of the ship"
finish_probe
# The isolated smoke package has no real player data. Restart an empty
# test profile for the known first forest seed and play the optional ruin.
adb shell pm clear "$package" | grep -Fxq Success
start_phase landscape-16x9-ruins 540x960 960 540 "READY credits=0 expeditions=0 module=pulse"
land
wait_log "LANDED seed=75556465 planet=1:4 biome=forest"
wait_log "RUIN ANCHOR x=390 y=246"

# Android's emulator speed varies. End gestures on release and measure the
# actual last position rather than extending a blind swipe past the portal.
for attempt in {1..5}; do
    position=$(awk 'END { print int(x) } /EXODUS TOUCH STOP x=/ {
        sub(/.*STOP x=/, ""); x=$1
    }' "$log")
    if ((position >= 357 && position <= 415)); then break; fi
    if ((position == 0)); then position=110; fi
    distance=$((385-position))
    from=240 to=490
    if ((distance < 0)); then
        distance=$((-distance))
        from=490 to=240
    fi
    duration=$((distance*7))
    if ((duration < 350)); then duration=350; fi
    if ((duration > 1500)); then duration=1500; fi
    swipe "$from" "$to" "$duration"
    wait_log "STOP x=" "$attempt"
done
tap 640 80
wait_log "RUIN ROOM entry"
adb exec-out screencap -p > "$reports/$phase-entry.png"
tap 890 415
wait_log "RUIN ROOM hall"
adb exec-out screencap -p > "$reports/$phase-seal-closed.png"
tap 890 316
wait_log "RUIN ROOM hall" 2
if grep -Fq 'EXODUS TOUCH RUIN ROOM vault' "$log"; then
    report_error "Ruin vault opened with no relays"
fi
tap 890 452
wait_log "RUIN ROOM west"
tap 890 452
wait_log "RUIN ROOM west" 2
adb exec-out screencap -p > "$reports/$phase-west-powered.png"
tap 890 248
wait_log "RUIN ROOM hall" 3
tap 890 384
wait_log "RUIN ROOM east"
tap 890 452
wait_log "RUIN ROOM east" 2
adb exec-out screencap -p > "$reports/$phase-east-powered.png"
tap 890 248
wait_log "RUIN ROOM hall" 4
adb exec-out screencap -p > "$reports/$phase-seal-open.png"
tap 890 316
wait_log "RUIN ROOM vault"
tap 890 415
wait_log "RUIN ARCHIVE cargo=2 value=24"
adb exec-out screencap -p > "$reports/$phase-archive.png"
tap 640 123
wait_log "RUIN ANCHOR x=390 y=246" 2
# Extraction needs 1.5 s inside the pad, not merely crossing it.
# The same physical swipe can overshoot on a faster Android runner.
for _ in {1..5}; do
    position=$(awk 'END { print int(x) } /EXODUS TOUCH STOP x=/ {
        sub(/.*STOP x=/, ""); x=$1
    }' "$log")
    if ((position >= 79 && position <= 141)); then break; fi
    distance=$((110-position))
    from=240 to=490
    if ((distance < 0)); then
        distance=$((-distance))
        from=490 to=240
    fi
    duration=$((distance*7))
    if ((duration < 350)); then duration=350; fi
    if ((duration > 1500)); then duration=1500; fi
    stops=$(grep -Fc 'EXODUS TOUCH STOP x=' "$log" || true)
    swipe "$from" "$to" "$duration"
    wait_log "STOP x=" "$((stops+1))"
done
wait_log "PAD ACTIVE biome=forest cargo=2"
wait_log "SETTLEMENT outcome=extracted reward=24" 1 12
wait_log "SAVED credits=24 expeditions=1"
wait_log "TERMINAL BACKUP saved=true"
finish_probe

start_phase landscape-16x9-ruins-reopen 540x960 960 540 "READY credits=24 expeditions=1 module=pulse"
grep -Fq 'EXODUS: bootstrap ready; state=SHIP' "$log" ||
    report_error "The completed ruin expedition reopened instead of the ship"
tap 475 308
wait_log "MODULE PURCHASE id=resonator credits=6"
wait_log "MODULE SELECT id=resonator"
adb exec-out screencap -p > "$reports/$phase-resonator.png"
tap 475 369
wait_log "MODULE SELECT id=pulse"
tap 475 308
wait_log "MODULE SELECT id=resonator" 2
if [[ $(grep -Fc 'EXODUS TOUCH MODULE PURCHASE id=resonator' "$log") -ne 1 ]]; then
    report_error "Selecting an owned module charged credits again"
fi
finish_probe
start_phase landscape-16x9-resonator-reopen 540x960 960 540 "READY credits=6 expeditions=1 module=resonator"
finish_probe
open_eridan_ii_after_cold_start() {
    tap 640 225
    wait_log "MAP"
    wait_log "PLANET system=1 orbit=4 landable=true"
    sleep 1
    focused_game || report_error "Lost game focus before selecting Eridan II"
    # Both station phases boot the 960x540 probe with the API 35 navigation
    # inset. Use the center of the visible second row (x=353, y=195) rather
    # than the edge predicted by the full-display FIT calculation.
    adb shell input touchscreen tap 353 195
    if ! wait_marker "PLANET system=1 orbit=2 landable=true" 1 7; then
        focused_game || report_error "Lost game focus while selecting Eridan II"
        tap 426 465
        wait_log "PLANET system=1 orbit=2 landable=true"
    fi
    wait_log "ORBIT ART planet=1:2"
}
# Continue from the known ship profile into the first Eridan II contract.
start_phase landscape-16x9-station 540x960 960 540 "READY credits=6 expeditions=1 module=resonator"
open_eridan_ii_after_cold_start
tap 1090 200
wait_log "CONTRACT BRIEF eridan_signal"
adb exec-out screencap -p > "$reports/$phase-briefing.png"
tap 806 160
wait_log "CONTRACT ACTIVE eridan_signal"
wait_log "LANDED seed=1636322549 planet=1:2 biome=frozen" 1 40
wait_log "STATION ANCHOR x=438 y=255"
station_move_x() {
    local target=$1 margin=$2 position distance from to duration stops
    for _ in {1..10}; do
        position=$(awk 'END { print int(x) } /EXODUS TOUCH (STOP x=|RESTORED cargo=[0-9]+ x=)/ {
            sub(/.* x=/, ""); x=$1
        }' "$log")
        if ((position == 0)); then position=110; fi
        if ((position >= target-margin && position <= target+margin)); then return; fi
        distance=$((target-position))
        from=240 to=490
        if ((distance < 0)); then
            distance=$((-distance))
            from=490 to=240
        fi
        duration=$((distance*6))
        # 250 ms travelled about 33 units on API 35, skipping the narrow beacon approach.
        if ((duration < 130)); then duration=130; fi
        if ((duration > 1400)); then duration=1400; fi
        stops=$(grep -Fc 'EXODUS TOUCH STOP x=' "$log" || true)
        swipe "$from" "$to" "$duration"
        wait_log "STOP x=" "$((stops+1))"
    done
    position=$(awk 'END { print int(x) } /EXODUS TOUCH (STOP x=|RESTORED cargo=[0-9]+ x=)/ {
        sub(/.* x=/, ""); x=$1
    }' "$log")
    ((position >= target-margin && position <= target+margin)) ||
        report_error "Ice route did not reach x=$target (x=$position)"
}
station_move_y() {
    local target=$1 margin=$2 position distance from to duration stops ax ay bx by
    for _ in {1..6}; do
        position=$(awk 'END { print int(y) } /EXODUS TOUCH STOP x=/ {
            sub(/.* y=/, ""); y=$1
        }' "$log")
        if ((position >= target-margin && position <= target+margin)); then return; fi
        if ((position == 0)); then position=255; fi
        distance=$((target-position))
        from=355 to=605
        if ((distance < 0)); then
            distance=$((-distance))
            to=105
        fi
        duration=$((distance*6))
        if ((duration < 130)); then duration=130; fi
        if ((duration > 750)); then duration=750; fi
        read -r ax ay < <(point 250 "$from")
        read -r bx by < <(point 250 "$to")
        stops=$(grep -Fc 'EXODUS TOUCH STOP x=' "$log" || true)
        adb shell input touchscreen swipe "$ax" "$ay" "$bx" "$by" "$duration"
        wait_log "STOP x=" "$((stops+1))"
    done
    position=$(awk 'END { print int(y) } /EXODUS TOUCH STOP x=/ {
        sub(/.* y=/, ""); y=$1
    }' "$log")
    ((position >= target-margin && position <= target+margin)) ||
        report_error "Contract route did not reach y=$target (y=$position)"
}
station_move_x 438 19
adb exec-out screencap -p > "$reports/$phase-door.png"
tap 640 80
wait_log "STATION ROOM airlock"
adb exec-out screencap -p > "$reports/$phase-clue.png"
read -r sign offset < <(sed -nE 's/.*STATION ROOM airlock sign=([1-3]) offset=([12]).*/\1 \2/p' "$log" | tail -1)
right=$(((sign-1+offset)%3+1))
tap 890 413
wait_log "STATION ROOM junction"
tap 890 383
wait_log "STATION ROOM junction" 2
if grep -Fq 'EXODUS TOUCH STATION ROOM cache' "$log"; then
    report_error "Station archive chamber opened without power"
fi
tap 890 452
wait_log "STATION ROOM console"
for ((dial=2;dial<=sign;dial++)); do
    tap 890 454
    wait_log "STATION ROOM console sign=$sign offset=$offset left=$dial right=1 powered=false"
done
for ((dial=2;dial<=right;dial++)); do
    tap 890 386
    wait_log "STATION ROOM console sign=$sign offset=$offset left=$sign right=$dial powered=false"
done
tap 890 318
wait_log "STATION ROOM console sign=$sign offset=$offset left=$sign right=$right powered=true"
adb exec-out screencap -p > "$reports/$phase-circuit.png"
tap 890 249
wait_log "STATION ROOM junction" 3
tap 890 383
wait_log "STATION ROOM cache"
tap 890 413
wait_log "STATION RECORD cargo=2 value=30"
adb exec-out screencap -p > "$reports/$phase-record.png"
tap 640 123
wait_log "STATION ANCHOR x=438 y=255" 2
# The known Eridan II route reaches the beacon via its open shelf lane.
wait_log "ICE BEACON x=672 y=377"
station_move_x 672 11
station_move_y 377 12
wait_log "ICE BEACON ACQUIRED"
wait_log "CONTRACT OBJECTIVES station=true beacon=true"
adb exec-out screencap -p > "$reports/$phase-objectives.png"
station_move_y 255 12
station_move_x 110 27
wait_log "SETTLEMENT outcome=extracted reward=" 1 16
wait_log "CONTRACT BANKED eridan_signal bonus=12"
wait_log "STATION RECORD BANKED archives=2"
wait_log "TERMINAL BACKUP saved=true"
payout=$(sed -nE 's/.*SETTLEMENT outcome=extracted reward=([0-9]+).*/\1/p' "$log" | tail -1)
((payout>=56)) || report_error "Contract payout excluded cargo or bonus"
balance=$((6+payout))
wait_log "SAVED credits=$balance expeditions=2"
adb exec-out screencap -p > "$reports/$phase-extracted.png"
finish_probe

start_phase landscape-16x9-station-reopen 540x960 960 540 "READY credits=$balance expeditions=2 module=resonator"
open_eridan_ii_after_cold_start
wait_log "CONTRACT COMPLETE eridan_signal"
adb exec-out screencap -p > "$reports/$phase-completed.png"
tap 1090 200
wait_log "CONTRACT BRIEF eridan_thermal"
adb exec-out screencap -p > "$reports/$phase-thermal-brief.png"
if grep -Fq 'EXODUS TOUCH CONTRACT BRIEF eridan_signal' "$log"; then
    report_error "Completed signal contract can be accepted again"
fi
finish_probe
# The previous contract delivered the required archive and left a real balance.
start_phase landscape-16x9-lab 540x960 960 540 "READY credits=$balance expeditions=2 module=resonator"
tap 1073 265
wait_log "FIELD JOURNAL stage=1"
sleep .35
adb exec-out screencap -p > "$reports/$phase-journal.png"
tap 826 113
wait_log "JOURNAL ROUTE planet=1:2 target=eridan_thermal"
wait_log "CONTRACT BRIEF eridan_thermal"
tap 470 160
wait_log "PLANET system=1 orbit=2 landable=true"
sleep .35
adb exec-out screencap -p > "$reports/$phase-journal-route.png"
tap 470 200
tap 207 265
wait_log "SURVEY LAB owned=false active=false credits=$balance"
adb exec-out screencap -p > "$reports/$phase-offer.png"
reduced=$((balance-12))
tap 640 215
wait_log "SURVEY PURCHASE credits=$reduced"
wait_log "SURVEY SELECT active=true credits=$reduced"
tap 640 215
wait_log "SURVEY SELECT active=false credits=$reduced"
tap 640 215
wait_log "SURVEY SELECT active=true credits=$reduced" 2
if [[ $(grep -Fc 'EXODUS TOUCH SURVEY PURCHASE' "$log") -ne 1 ]]; then
    report_error "Switching back to an owned scanner charged again"
fi
adb exec-out screencap -p > "$reports/$phase-owned.png"
finish_probe

start_phase landscape-16x9-lab-reopen 540x960 960 540 "READY credits=$reduced expeditions=2 module=resonator"
tap 207 265
wait_log "SURVEY LAB owned=true active=true credits=$reduced"
tap 280 125
wait_log "WORKSHOP VIEW owned=false installed=false"
adb exec-out screencap -p > "$reports/$phase-workshop.png"
tap 640 125
wait_log "SURVEY LAB owned=true active=true credits=$reduced" 2
tap 1000 125
wait_log "SPECIALIZATION VIEW id=Штатный scout=true cargo=false"
wait_log "SPECIALIZATION PREVIEW planet=1:4 id=scout speed=115 slots=6 shield=50 docking=1.88"
sleep .35
tap 1002 566
wait_log "SPECIALIZATION PREVIEW planet=1:2 id=scout speed=131 slots=6 shield=50 docking=2.50"
sleep .35
adb exec-out screencap -p > "$reports/$phase-ice-kit-preview.png"
tap 278 319
wait_log "SPECIALIZATION SELECT id=scout credits=$reduced"
wait_log "SPECIALIZATION VIEW id=Следопыт scout=true cargo=false"
sleep .35
adb exec-out screencap -p > "$reports/$phase-scout.png"
tap 458 125
wait_log "SURVEY LAB owned=true active=true credits=$reduced" 3
tap 640 125
tap 805 308
wait_log "MODULE SELECT id=focus"
adb exec-out screencap -p > "$reports/$phase-focus.png"
finish_probe

start_phase landscape-16x9-focus-reopen 540x960 960 540 "READY credits=$reduced expeditions=2 module=focus"
# A normal forest landing uses the contract reward and the scanner together.
land
wait_log "SURVEY FLIGHT scan=0.75 extraction=1.88"
wait_log "MODULE ACTIVE id=focus"
wait_log "SPECIALIZATION FLIGHT id=scout slots=6 speed=170.20"
finish_probe
# Leap only over the already-tested early story. This is a real two-slot
# Defold save captured on Linux immediately after banking the forest core.
# run-as writes only to the isolated, explicitly debuggable smoke app.
load_story_fixture() {
    local fixture="$(dirname "${BASH_SOURCE[0]}")/fixtures/$1" save_a slot
    adb shell am force-stop "$package"
    save_a=$(adb shell run-as "$package" find . -type f -name profile_a | tr -d '\r')
    [[ "$save_a" =~ ^[.]/[a-zA-Z0-9_/.-]+/profile_a$ ]] ||
        report_error "Missing smoke app save path for $1"
    for slot in a b; do
        adb shell -T "run-as $package sh -c 'cat > ${save_a%a}$slot'" < "$fixture"
    done
}
load_story_fixture eridan-echo-stage3.profile

start_phase landscape-16x9-echo 540x960 960 540 "READY credits=163 expeditions=3 module=pulse"
tap 1073 265
wait_log "FIELD JOURNAL stage=3"
open_journal_orbit echo
tap 810 200
wait_log "LANDED seed=1636322743 planet=1:2 biome=frozen" 1 40
wait_log "ICE ECHO POSITION x=1028 y=260"
wait_log "MODULE ACTIVE id=pulse"
station_move_x 1049 13
wait_log "ICE ECHO phase=1 cue=warn"
wait_log "ICE ECHO phase=1 cue=open"
wait_log "ICE ECHO phase=2 cue=warn" 1 30
wait_log "ICE ECHO phase=2 cue=open"
adb exec-out screencap -p > "$reports/$phase-battle.png"
wait_log "ICE ECHO phase=2 cue=clear hp=0" 1 35
if ! grep -Fq 'EXODUS TOUCH ICE ECHO CARGO' "$log"; then
    station_move_x 1028 13
fi
wait_log "ICE ECHO CARGO value="
tap 1108 80
wait_log "PAUSE x="
saved_x=$(sed -nE 's/.*EXODUS TOUCH PAUSE x=([0-9.]+).*/\1/p' "$log" | tail -1)
cargo=$(sed -nE "s/.*EXODUS TOUCH CHECKPOINT cargo=([0-9]+) x=$saved_x$/\1/p" "$log" | tail -1)
[[ "$cargo" =~ ^[1-8]$ ]] || report_error "Echo checkpoint did not carry cargo"
adb exec-out screencap -p > "$reports/$phase-checkpoint.png"
finish_probe

start_phase landscape-16x9-echo-resume 540x960 960 540 "READY credits=163 expeditions=4 module=pulse"
wait_log "RESTORED cargo=$cargo x=$saved_x" 1 40
wait_log "ICE ECHO phase=2 cue=clear hp=0"
tap 640 316
wait_log "RESUME x=$saved_x"
station_move_x 110 24
wait_log "SETTLEMENT outcome=extracted reward=" 1 16
wait_log "FIELD JOURNAL ECHO BANKED"
wait_log "TERMINAL BACKUP saved=true"
payout=$(sed -nE 's/.*SETTLEMENT outcome=extracted reward=([0-9]+).*/\1/p' "$log" | tail -1)
((payout>=38)) || report_error "Echo payout excluded the resonator"
echo_balance=$((163+payout))
wait_log "SAVED credits=$echo_balance expeditions=4"
tap 772 220
wait_log "FIELD JOURNAL stage=4"
sleep .35
adb exec-out screencap -p > "$reports/$phase-decoded.png"
finish_probe

start_phase landscape-16x9-echo-banked 540x960 960 540 "READY credits=$echo_balance expeditions=4 module=pulse"
tap 1073 265
wait_log "FIELD JOURNAL stage=4"
open_journal_orbit pressure
adb exec-out screencap -p > "$reports/$phase-pressure-route.png"
tap 810 200
wait_log "LANDED seed="
wait_log "PRESSURE NAV objective=station"
adb exec-out screencap -p > "$reports/$phase-pressure-radar.png"
finish_probe
# Riskiest part of the new side branch: an unfinished three-ring state must
# survive a process restart, and pickup must not be a banked journal entry.
load_story_fixture eridan-observatory-stage5.profile
start_phase landscape-16x9-observatory 540x960 960 540 "READY credits=0 expeditions=0 module=pulse"
tap 1073 265
wait_log "FIELD JOURNAL stage=5"
wait_log "OBSERVATORY JOURNAL banked=false"
sleep .35
focused_game || report_error "Lost game focus before opening the observatory orbit"
tap 610 113
wait_log "JOURNAL ROUTE planet=1:4 target=observatory"
wait_log "PLANET system=1 orbit=4 landable=true"
if grep -Fq 'EXODUS TOUCH LANDED' "$log"; then
    report_error "The observatory journal started a landing"
fi
sleep .35
tap 810 200
wait_log "LANDED seed=75556465 planet=1:4 biome=forest" 1 40
wait_log "RUIN ANCHOR x=390 y=246"
station_move_x 385 24
tap 640 80
wait_log "RUIN ROOM entry"
tap 890 415
wait_log "RUIN ROOM hall"
tap 890 453
wait_log "RUIN ROOM west"
tap 890 452
wait_log "RUIN ROOM west" 2
tap 890 248
wait_log "RUIN ROOM hall" 2
tap 890 399
wait_log "RUIN ROOM east"
tap 890 452
wait_log "RUIN ROOM east" 2
tap 890 248
wait_log "RUIN ROOM hall" 3
tap 890 291
wait_log "RUIN ROOM observatory"
wait_log "OBSERVATORY RINGS 1,1,1 target=2,1,2"
adb exec-out screencap -p > "$reports/$phase-rings.png"
tap 890 454
wait_log "OBSERVATORY RINGS 2,1,1 target=2,1,2"
adb exec-out screencap -p > "$reports/$phase-partial.png"
if grep -Fq 'EXODUS TOUCH OBSERVATORY CHART' "$log"; then
    report_error "Turning a ring collected or banked the chart"
fi
finish_probe

start_phase landscape-16x9-observatory-resume 540x960 960 540 "READY credits=0 expeditions=1 module=pulse"
wait_log "RESTORED cargo=1 x="
tap 640 316
wait_log "RESUME x="
tap 640 80
wait_log "RUIN ROOM entry"
tap 890 415
wait_log "RUIN ROOM hall"
tap 890 291
wait_log "OBSERVATORY RINGS 2,1,1 target=2,1,2"
adb exec-out screencap -p > "$reports/$phase-restored.png"
tap 890 356
wait_log "OBSERVATORY RINGS 2,1,2 target=2,1,2"
tap 890 293
wait_log "OBSERVATORY CHART cargo=2 value=32"
if grep -Fq 'EXODUS TOUCH OBSERVATORY CHART BANKED' "$log"; then
    report_error "Picking up the chart paid the reward before extraction"
fi
adb exec-out screencap -p > "$reports/$phase-chart.png"
tap 640 123
wait_log "RUIN ANCHOR x=390 y=246"
station_move_x 110 24
wait_log "SETTLEMENT outcome=extracted reward=32" 1 16
wait_log "OBSERVATORY CHART BANKED"
wait_log "SAVED credits=32 expeditions=1"
wait_log "TERMINAL BACKUP saved=true"
finish_probe

start_phase landscape-16x9-observatory-banked 540x960 960 540 "READY credits=32 expeditions=1 module=pulse"
grep -Fq 'EXODUS: bootstrap ready; state=SHIP' "$log" ||
    report_error "The banked observatory expedition was restored"
tap 1073 265
wait_log "FIELD JOURNAL stage=5"
wait_log "OBSERVATORY JOURNAL banked=true"
sleep .35
adb exec-out screencap -p > "$reports/$phase-journal.png"
tap 437 113
sleep .35
tap 207 185
wait_log "SHIP MANIFEST credits=32 parts=0 archives=0 core=true echo=true membrane=true chart=true relay=false"
sleep .35
adb exec-out screencap -p > "$reports/$phase-manifest-banked.png"

# Continue from the chart just banked, with no new fixture or launch.
tap 966 117
wait_log "RELAY JOURNAL banked=false" 2
sleep .35
tap 638 113
wait_log "JOURNAL ROUTE planet=1:2 target=relay"
wait_log "PLANET system=1 orbit=2 landable=true"
if grep -Fq 'EXODUS TOUCH LANDED' "$log"; then
    report_error "The relay journal initiated a landing"
fi
sleep .35
tap 810 200
wait_log "LANDED seed=1636322549 planet=1:2 biome=frozen" 1 40
wait_log "RELAY NAV objective=station"
station_move_x 438 19
tap 640 80
wait_log "STATION ROOM airlock"
read -r relay_sign relay_offset < <(sed -nE 's/.*STATION ROOM airlock sign=([1-3]) offset=([12]).*/\1 \2/p' "$log" | tail -1)
relay_right=$(((relay_sign-1+relay_offset)%3+1))
tap 890 413
wait_log "STATION ROOM junction"
tap 890 453
wait_log "STATION ROOM console"
for ((dial=2;dial<=relay_sign;dial++)); do
    tap 890 454
    wait_log "STATION ROOM console sign=$relay_sign offset=$relay_offset left=$dial right=1 powered=false"
done
for ((dial=2;dial<=relay_right;dial++)); do
    tap 890 386
    wait_log "STATION ROOM console sign=$relay_sign offset=$relay_offset left=$relay_sign right=$dial powered=false"
done
tap 890 318
wait_log "STATION ROOM console sign=$relay_sign offset=$relay_offset left=$relay_sign right=$relay_right powered=true"
tap 890 249
wait_log "STATION ROOM junction" 2
tap 890 291
wait_log "RELAY CHANNEL current=0"
relay_target=$(sed -nE 's/.*RELAY CHANNEL current=0 target=([1-3]) taken=false.*/\1/p' "$log" | tail -1)
[[ "$relay_target" =~ ^[1-3]$ ]] || report_error "Relay did not expose a valid target"
relay_wrong=$((relay_target%3+1))
tap 890 "$((452-(relay_wrong-1)*68))"
wait_log "RELAY CHANNEL current=$relay_wrong target=$relay_target taken=false"
if grep -Eq 'EXODUS TOUCH RELAY (CARGO|BANKED)' "$log"; then
    report_error "An unmatched channel awarded the relay recording"
fi
sleep .35
adb exec-out screencap -p > "$reports/$phase-relay-unmatched.png"
finish_probe

start_phase landscape-16x9-relay-resume 540x960 960 540 "READY credits=32 expeditions=2 module=pulse"
wait_log "RESTORED cargo="
tap 640 316
wait_log "RESUME x="
tap 640 80
wait_log "STATION ROOM airlock"
tap 890 413
wait_log "STATION ROOM junction"
tap 890 291
wait_log "RELAY CHANNEL current=$relay_wrong target=$relay_target taken=false"
sleep .35
adb exec-out screencap -p > "$reports/$phase-channel-restored.png"
tap 890 "$((452-(relay_target-1)*68))"
wait_log "RELAY CHANNEL current=$relay_target target=$relay_target taken=false"
tap 890 414
wait_log "RELAY CARGO cargo="
relay_value=$(sed -nE 's/.*RELAY CARGO cargo=[0-9]+ value=([0-9]+).*/\1/p' "$log" | tail -1)
if grep -Eq 'EXODUS TOUCH (RELAY BANKED|SAVED credits=)' "$log"; then
    report_error "Relay cargo was banked before extraction"
fi
sleep .35
adb exec-out screencap -p > "$reports/$phase-record.png"
tap 640 123
wait_log "RELAY NAV objective=ship"
station_move_x 110 24
wait_log "SETTLEMENT outcome=extracted reward=" 1 16
wait_log "RELAY BANKED archives=1"
wait_log "TERMINAL BACKUP saved=true"
payout=$(sed -nE 's/.*SETTLEMENT outcome=extracted reward=([0-9]+).*/\1/p' "$log" | tail -1)
((relay_value>=24 && payout>=relay_value)) || report_error "Relay was not included in the extraction payout"
relay_balance=$((32+payout))
wait_log "SAVED credits=$relay_balance expeditions=2"
finish_probe

start_phase landscape-16x9-relay-banked 540x960 960 540 "READY credits=$relay_balance expeditions=2 module=pulse"
tap 1073 265
wait_log "RELAY JOURNAL banked=true"
sleep .35
adb exec-out screencap -p > "$reports/$phase-journal.png"
tap 437 113
sleep .35
tap 207 185
wait_log "SHIP MANIFEST credits=$relay_balance parts="
grep -Eq 'EXODUS TOUCH SHIP MANIFEST .* archives=1 .* relay=true' "$log" ||
    report_error "The banked relay recording did not appear in the ship manifest"
sleep .35
adb exec-out screencap -p > "$reports/$phase-manifest.png"
finish_probe
echo 'EXODUS ANDROID TOUCH PASSED: both formats, recovery, ruins, contract, scanner, Echo, observatory and relay'
