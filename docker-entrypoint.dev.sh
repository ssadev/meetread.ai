#!/usr/bin/env bash
set -euo pipefail

runtime_dir="${XDG_RUNTIME_DIR:-/tmp/runtime-bot}"
mkdir -p "$runtime_dir" /app/meetings /app/state ~/.vnc
chmod 700 "$runtime_dir"
rm -rf "$runtime_dir/pulse"

# --- TigerVNC (Xvnc = X server + VNC server in one, pure RFB, no WebSocket confusion) ---
if [[ -n "${VNC_PASSWORD:-}" ]]; then
    echo "$VNC_PASSWORD" | vncpasswd -f > ~/.vnc/passwd
    chmod 600 ~/.vnc/passwd
    Xvnc :1 -rfbport 5900 -rfbauth ~/.vnc/passwd \
        -geometry 1920x1080 -depth 24 -AlwaysShared \
        -BlacklistThreshold 1000000 -BlacklistTimeout 0 \
        &>/tmp/xvnc.log &
else
    Xvnc :1 -rfbport 5900 -SecurityTypes None \
        -geometry 1920x1080 -depth 24 -AlwaysShared \
        -BlacklistThreshold 1000000 -BlacklistTimeout 0 \
        &>/tmp/xvnc.log &
fi

export DISPLAY=:1

# Wait for X socket
until [ -e /tmp/.X11-unix/X1 ]; do sleep 0.1; done

# --- Window manager ---
fluxbox -display :1 &>/tmp/fluxbox.log &

# --- websockify bridges WebSocket (browser) → plain RFB TCP (Xvnc) ---
python3 -m websockify --web /usr/share/novnc 6080 localhost:5900 &>/tmp/novnc.log &

echo "[dev] Open in browser: http://localhost:6080/vnc.html?autoconnect=1"
echo "[dev] Raw VNC on port 5900 — vncviewer localhost:5900"

# --- PulseAudio ---
pulseaudio --daemonize=yes --exit-idle-time=-1 --disallow-exit --log-target=stderr

for _ in $(seq 1 30); do
    if pactl info >/dev/null 2>&1; then
        break
    fi
    sleep 0.2
done

pactl info >/dev/null

exec "$@"
