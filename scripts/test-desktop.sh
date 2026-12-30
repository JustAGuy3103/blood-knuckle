#!/usr/bin/env bash
# Tests build/knuckle on a private, invisible X server, never on your own desktop. Other programs
# (xdotool, xev, xterm, ImageMagick) check that the desktop really received every action.
# Usage: scripts/test-desktop.sh   (after building build/knuckle)
set -uo pipefail
cd "$(dirname "$0")/.."

for tool in Xvfb xauth xterm xev xdotool setxkbmap xkbcomp import convert compare display xmodmap; do
    command -v "$tool" > /dev/null || { echo "missing program: $tool" >&2; exit 2; }
done

gui="$PWD/build/knuckle"
tmp=$(mktemp -d)
pids=()
cleanup() {
    [ ${#pids[@]} -gt 0 ] && kill "${pids[@]}" 2> /dev/null
    wait 2> /dev/null
    rm -rf "$tmp"
}
trap cleanup EXIT

# From here on, DISPLAY and XAUTHORITY only name the private server.
unset DISPLAY WAYLAND_DISPLAY
export XAUTHORITY="$tmp/xauthority"
cookie=$(od -An -N16 -tx1 /dev/urandom | tr -d ' \n')
# The server reads its cookie before it has picked a number, so number 0 stands for "any" here.
touch "$XAUTHORITY" "$tmp/server"
xauth -q -f "$tmp/server" add :0 . "$cookie"
# Without -noreset the server forgets everything whenever its last program disconnects.
Xvfb -noreset -displayfd 3 -screen 0 1000x700x24 -nolisten tcp -auth "$tmp/server" 3> "$tmp/number" 2> "$tmp/xvfb.log" &
pids+=($!)
for _ in $(seq 50); do [ -s "$tmp/number" ] && break; sleep 0.1; done
[ -s "$tmp/number" ] || { cat "$tmp/xvfb.log" >&2; exit 2; }
export DISPLAY=":$(cat "$tmp/number")"

passed=0
failed=0
check() { # NAME EXPECTED ACTUAL
    if [ "$2" = "$3" ]; then
        passed=$((passed + 1))
    else
        failed=$((failed + 1))
        printf 'FAILED %s\n  expected: %s\n  actual:   %s\n' "$1" "$2" "$3"
    fi
}
mouse() { xdotool getmouselocation | cut -d' ' -f1,2; }
# Waits until a file has the expected content, so that slow machines do not cause false alarms.
settle() { for _ in $(seq 30); do [ "$(cat "$1")" = "$2" ] && break; sleep 0.1; done; cat "$1"; }

# Login
check "refuses a missing cookie" 2 "$("$gui" size > /dev/null 2>&1; echo $?)"
xauth -q add "$DISPLAY" . "$cookie"
check "size" "1000 700" "$("$gui" size)"
check "no display" "knuckle: DISPLAY is not set, so there is no X11 desktop" "$(env -u DISPLAY "$gui" size 2>&1)"
check "remote display" 2 "$(DISPLAY=example:0 "$gui" size > /dev/null 2>&1; echo $?)"

# Mouse
"$gui" move 300 200; check "move" "x:300 y:200" "$(mouse)"
"$gui" move --ms 100 120 340; check "glide" "x:120 y:340" "$(mouse)"
check "position" "120 340" "$("$gui" position)"
"$gui" move 5000 300; check "stays on the screen" "x:999 y:300" "$(mouse)"
xdotool mousemove 0 0
check "fail-safe" "knuckle: stopped: the mouse is in a corner of the screen" "$("$gui" click 2>&1)"
"$gui" move 50 50 2> /dev/null; check "fail-safe blocks moving" "x:0 y:0" "$(mouse)"

# Buttons, as seen by another program
xdotool mousemove 500 350
stdbuf -oL xev -geometry 400x300+300+200 -event button > "$tmp/xev" &
pids+=($!)
xev=$!
xdotool search --sync --name 'Event Tester' > /dev/null
sleep 0.3
"$gui" click; "$gui" click --right; "$gui" click --middle; "$gui" click --double
"$gui" scroll 2; "$gui" scroll 1 --down; "$gui" drag --ms 50 600 400
sleep 0.3
buttons=$(grep -oE '^Button(Press|Release)|button [0-9]+' "$tmp/xev" | paste -d' ' - - | sed 's/ButtonPress button /+/; s/ButtonRelease button /-/' | tr '\n' ' ')
check "buttons" "+1 -1 +3 -3 +2 -2 +1 -1 +1 -1 +4 -4 +4 -4 +5 -5 +1 -1 " "$buttons"
check "drag ends at the target" "x:600 y:400" "$(mouse)"
kill "$xev"

# Keys, as seen by another program: pressed in order and released in reverse, with none left over
xdotool mousemove 500 350
stdbuf -oL xev -geometry 400x300+300+200 -event keyboard > "$tmp/xev" &
pids+=($!)
xev=$!
xdotool search --sync --name 'Event Tester' > /dev/null
sleep 0.3
"$gui" hotkey ctrl shift t; "$gui" hotkey f5; "$gui" hotkey ctrl nope 2> /dev/null
sleep 0.3
keys=$(grep -oE '^Key(Press|Release)|keysym 0x[0-9a-f]+, [A-Za-z0-9_]+' "$tmp/xev" | paste -d' ' - - | sed -E 's/KeyPress .*, /+/; s/KeyRelease .*, /-/' | tr '\n' ' ')
check "hotkeys" "+Control_L +Shift_L +T -T -Shift_L -Control_L +F5 -F5 " "$keys"
kill "$xev"

# Typing into a real terminal window, on two keyboard layouts and with characters neither has
type_test() { # LAYOUT TEXT
    setxkbmap "$1"
    local layout
    layout=$(xmodmap -pke)
    : > "$tmp/typed"
    LC_ALL=C.UTF-8 xterm -u8 -geometry 100x30+100+100 -e "cat > '$tmp/typed'" &
    local terminal=$!
    pids+=("$terminal")
    xdotool search --sync --onlyvisible --class xterm > /dev/null
    xdotool mousemove 300 250
    sleep 0.5
    "$gui" type "$2"$'\n'
    check "type on layout $1" "$2" "$(settle "$tmp/typed" "$2")"
    check "layout $1 is unchanged afterwards" "$layout" "$(xmodmap -pke)"
    if [ "$1" = us ]; then
        xdotool key Caps_Lock
        "$gui" type $'Caps Lock 1!\n'
        xdotool key Caps_Lock
        check "type with caps lock" "$2"$'\nCaps Lock 1!' "$(settle "$tmp/typed" "$2"$'\nCaps Lock 1!')"
    fi
    "$gui" hotkey ctrl d
    for _ in $(seq 30); do kill -0 "$terminal" 2> /dev/null || break; sleep 0.1; done
    check "hotkey ctrl d closes the terminal" gone "$(kill -0 "$terminal" 2> /dev/null && echo open || echo gone)"
}
type_test us 'Hello, World! {[(<~@#$%^&*>)]} \| "quoted"'
type_test us 'Grüße: 5 € äöüß, Привет, 你好, 🙂'
type_test de 'Grüße: 5 € äöüß {[|\@~]} yz^`´'
check "unknown key" "knuckle: unknown key: nope" "$("$gui" hotkey ctrl nope 2>&1)"

# Screen: compare with ImageMagick's own screenshot of a colorful picture
convert -size 240x180 plasma:fractal -depth 8 "$tmp/picture.png"
convert -size 1000x700 xc:'#204060' "$tmp/picture.png" -geometry +431+277 -composite -depth 8 "$tmp/desktop.png"
display -window root "$tmp/desktop.png"
"$gui" screenshot "$tmp/shot.png"
import -window root "$tmp/reference.png"
check "screenshot" 0 "$(compare -metric AE "$tmp/shot.png" "$tmp/reference.png" null: 2>&1 | cut -d' ' -f1)"
check "pixel" "32 64 96" "$("$gui" pixel 10 20)"
check "pixel off the screen" 2 "$("$gui" pixel 1000 20 > /dev/null 2>&1; echo $?)"
convert "$tmp/reference.png" -crop 50x40+500+300 +repage "$tmp/needle.png"
check "find" "525 320" "$("$gui" find "$tmp/needle.png")"
convert "$tmp/needle.png" -fill '#ff00ff' -draw 'point 49,39' "$tmp/other.png"
check "find reports a missing picture" 1 "$("$gui" find "$tmp/other.png" > /dev/null 2>&1; echo $?)"

echo "$passed passed, $failed failed"
[ "$failed" -eq 0 ]
