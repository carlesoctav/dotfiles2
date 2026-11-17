#!/bin/bash
set -e

# audio.sh:
# 1. Creates PipeWire's persistent virtual sink (AudioRelay-Speakers) via
#    ~/.config/pipewire/pipewire-pulse.conf.d/50-audiorelay.conf.
# 2. Installs an inaudible 15 Hz PipeWire keep-alive stream targeting audiorelay-speakers
#    (active only while AudioRelay is open) so Android/Xiaomi MediaTek audio HAL
#    doesn't suspend or drop the connection during periods of silence.
#    Uses node.dont-reconnect=true so it never falls back to real speakers.
#
# Tip: On Linux laptops, disabling Wi-Fi power save also helps prevent idle drops:
#   printf '[connection]\nwifi.powersave = 2\n' | sudo tee /etc/NetworkManager/conf.d/wifi-powersave-off.conf
#   sudo systemctl restart NetworkManager

PULSE_CONF_DIR="$HOME/.config/pipewire/pipewire-pulse.conf.d"
PULSE_CONF_PATH="$PULSE_CONF_DIR/50-audiorelay.conf"
BIN_PATH="$HOME/.local/bin/audiorelay-keepalive"
SERVICE_DIR="$HOME/.config/systemd/user"
SERVICE_PATH="$SERVICE_DIR/audiorelay-keepalive.service"

mkdir -p "$PULSE_CONF_DIR" "$HOME/.local/bin" "$SERVICE_DIR"

NEW_PULSE_CONF=$(cat <<'EOF'
pulse.cmd = [
    { cmd = "load-module" args = "module-null-sink sink_name=audiorelay-speakers sink_properties=device.description=AudioRelay-Speakers" }
]
EOF
)

if [ ! -f "$PULSE_CONF_PATH" ] || [ "$(cat "$PULSE_CONF_PATH")" != "$NEW_PULSE_CONF" ]; then
    printf '%s\n' "$NEW_PULSE_CONF" > "$PULSE_CONF_PATH"
    systemctl --user restart pipewire-pulse.service
    sleep 1
elif ! pactl list short sinks 2>/dev/null | grep -q 'audiorelay-speakers'; then
    systemctl --user restart pipewire-pulse.service
    sleep 1
fi

cat > "$BIN_PATH" <<'EOF'
#!/usr/bin/env python3
"""Keep AudioRelay's PipeWire sink active with an inaudible 15 Hz pilot tone."""

import math
import signal
import struct
import subprocess
import sys
import time

SINK_NAME = "audiorelay-speakers"
SAMPLE_RATE = 48000
FREQ_HZ = 15
AMPLITUDE = 480  # ~ -36.7 dBFS in s16le; above MediaTek's [zero]/m: threshold, inaudible at 15 Hz


def build_one_second_pcm() -> bytes:
    period = SAMPLE_RATE // FREQ_HZ
    one_cycle = bytearray()
    for i in range(period):
        sample = int(round(AMPLITUDE * math.sin(2.0 * math.pi * i / period)))
        one_cycle += struct.pack("<hh", sample, sample)
    return bytes(one_cycle) * FREQ_HZ


def audiorelay_ready() -> bool:
    sinks = subprocess.run(
        ["pactl", "list", "short", "sinks"],
        stdout=subprocess.PIPE,
        stderr=subprocess.DEVNULL,
        text=True,
    )
    has_sink = any(
        line.split("\t")[1] == SINK_NAME
        for line in sinks.stdout.splitlines()
        if "\t" in line
    )
    if not has_sink:
        return False

    clients = subprocess.run(
        ["pactl", "list", "short", "clients"],
        stdout=subprocess.PIPE,
        stderr=subprocess.DEVNULL,
        text=True,
    )
    return any(
        line.split("\t")[-1].strip() == "AudioRelay"
        for line in clients.stdout.splitlines()
        if "\t" in line
    )


def main() -> int:
    stop = False

    def handle_sig(_signum, _frame):
        nonlocal stop
        stop = True

    signal.signal(signal.SIGTERM, handle_sig)
    signal.signal(signal.SIGINT, handle_sig)

    pcm_1s = build_one_second_pcm()
    props = '{"node.dont-reconnect":true,"node.name":"audiorelay-keepalive"}'

    while not stop:
        if not audiorelay_ready():
            time.sleep(2.0)
            continue

        proc = subprocess.Popen(
            [
                "pw-cat",
                "--playback",
                f"--target={SINK_NAME}",
                "--properties",
                props,
                "--raw",
                f"--rate={SAMPLE_RATE}",
                "--channels=2",
                "--format=s16",
                "-",
            ],
            stdin=subprocess.PIPE,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
        )
        try:
            assert proc.stdin is not None
            while not stop and proc.poll() is None:
                if not audiorelay_ready():
                    break
                proc.stdin.write(pcm_1s)
                proc.stdin.flush()
        except BrokenPipeError:
            pass
        finally:
            if proc.stdin:
                try:
                    proc.stdin.close()
                except OSError:
                    pass
            if proc.poll() is None:
                proc.terminate()
                try:
                    proc.wait(timeout=2)
                except subprocess.TimeoutExpired:
                    proc.kill()
        if not stop:
            time.sleep(1.0)

    return 0


if __name__ == "__main__":
    sys.exit(main())
EOF

chmod +x "$BIN_PATH"

cat > "$SERVICE_PATH" <<'EOF'
[Unit]
Description=AudioRelay PipeWire 15 Hz inaudible keep-alive
After=pipewire.service pipewire-pulse.service wireplumber.service

[Service]
ExecStart=%h/.local/bin/audiorelay-keepalive
Restart=always
RestartSec=2

[Install]
WantedBy=default.target
EOF

systemctl --user daemon-reload
systemctl --user enable --now audiorelay-keepalive.service
systemctl --user restart audiorelay-keepalive.service
echo "[✓] Installed PipeWire AudioRelay sink and audiorelay-keepalive.service"
