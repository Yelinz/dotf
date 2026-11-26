#!/bin/sh
# SDDM [X11] DisplayCommand: run as root before the greeter starts, with
# DISPLAY and XAUTHORITY pointing at the greeter's X server.
#
# The DP monitor (Samsung U32R59x) is sometimes still in deep sleep when the
# greeter's X server starts. The nvidia driver then sees no monitor at all,
# sets mode "NULL" and never lights the monitor up once it wakes, so the login
# screen stays dark. Watch the outputs while the greeter runs and turn on any
# output that is connected but has no mode.

[ -x /usr/share/sddm/scripts/Xsetup ] && /usr/share/sddm/scripts/Xsetup

# SDDM waits for this script, so the watcher runs detached. It stops once the
# greeter has come and gone (SDDM keeps this X server alive under the session).
setsid -f sh -c '
  seen=0 n=0
  while [ "$n" -lt 1800 ]; do
    out=$(xrandr --current 2>/dev/null) || exit 0
    if printf "%s\n" "$out" | grep -Eq "^[^ ]+ connected (primary )?\("; then
      xrandr --auto
    fi
    if pgrep -x "sddm-greeter(-qt)?" >/dev/null; then
      seen=1
    elif [ "$seen" = 1 ]; then
      exit 0
    fi
    sleep 2
    n=$((n + 1))
  done
' </dev/null >/dev/null 2>&1
