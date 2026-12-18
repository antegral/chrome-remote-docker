#!/bin/sh
set -eu

export HOME=/home/desktop USER=desktop LOGNAME=desktop SHELL=/bin/bash
export XDG_RUNTIME_DIR=/run/user/1000

if [ "$(id -u)" -eq 0 ]; then
    # Compose may create the bind mount as root. Do not follow home symlinks.
    mkdir -p "$HOME"
    find "$HOME" -xdev \( ! -uid 1000 -o ! -gid 1000 \) \
        -exec chown -h desktop:desktop {} +
    install -d -o desktop -g desktop -m 0700 "$XDG_RUNTIME_DIR"
    install -d -m 1777 /tmp/.X11-unix
    service dbus start
    start-stop-daemon --start --background --no-close --exec /usr/lib/systemd/systemd-logind
    gdbus wait --system --timeout 10 org.freedesktop.login1
    exec setpriv --reuid=desktop --regid=desktop --init-groups "$0" "$@"
fi

if [ "$(id -u)" -ne 1000 ]; then
    echo 'CRD must run as desktop (uid 1000).' >&2
    exit 1
fi

# Populate only an empty home; existing user files are never replaced.
if [ -z "$(find "$HOME" -mindepth 1 -maxdepth 1 -print -quit)" ]; then
    cp -R --no-clobber /opt/desktop-home/. "$HOME/"
fi
cd "$HOME"

crd=/opt/google/chrome-remote-desktop/chrome-remote-desktop
host_hash=$(python3 -c 'import hashlib, socket; print(hashlib.md5(socket.gethostname().encode()).hexdigest())')
config="$HOME/.config/chrome-remote-desktop/host#$host_hash.json"

trap 'exit 0' TERM INT
if [ ! -s "$config" ]; then
    cat <<'INSTRUCTIONS'
Chrome Remote Desktop is not registered; waiting for this container's host configuration.
User data and CRD registration persist in ./data (mounted at /home/desktop).
On your local browser, open https://remotedesktop.google.com/headless and authorize your Google account.
Run Google's Linux start-host command inside this container, retaining its original arguments and adding --no-start:
  docker compose exec --user desktop desktop /opt/google/chrome-remote-desktop/start-host --code='<Google one-time code>' --redirect-url='https://remotedesktop.google.com/_/oauthredirect' --name='crd-desktop' --no-start
Enter the PIN interactively when prompted; never put the code or PIN in Dockerfile, Compose, or an environment file.
The official --no-start flag leaves startup to this entrypoint, avoiding a second daemon or systemd requirement.
INSTRUCTIONS
fi

# The hostname-derived filename is CRD's own convention. Its registration tool
# writes this file atomically; do not select a different machine's registration.
while [ ! -s "$config" ]; do
    sleep 2 &
    wait "$!"
done

# Refuse competing manual starts instead of exiting successfully and restarting
# the container around an unrelated background daemon.
if "$crd" --check-running --config="$config"; then
    echo 'A CRD daemon is already running. Stop it or recreate this container; register with --no-start.' >&2
    exit 1
fi

echo 'Starting Chrome Remote Desktop in the foreground as desktop (uid 1000).'
# --child-process bypasses the script's systemd launcher. Xsession/dbus-x11
# supplies the XFCE session bus; no host display or privileged container is used.
exec "$crd" --start --foreground --child-process --config="$config"
