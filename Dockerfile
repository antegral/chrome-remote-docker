# syntax=docker/dockerfile:1
FROM debian:trixie-slim

ARG DEBIAN_FRONTEND=noninteractive

# Install official Linux .deb packages; apt resolves vendor dependencies.
RUN printf '#!/bin/sh\nexit 101\n' > /usr/sbin/policy-rc.d \
    && chmod 0755 /usr/sbin/policy-rc.d \
    && apt-get update \
    && apt-get install --yes --no-install-recommends \
        ca-certificates curl \
    && curl --fail --show-error --location \
        https://dl.google.com/linux/direct/chrome-remote-desktop_current_amd64.deb \
        --output /tmp/chrome-remote-desktop.deb \
    && curl --fail --show-error --location \
        https://dl.google.com/linux/direct/google-chrome-stable_current_amd64.deb \
        --output /tmp/google-chrome-stable.deb \
    && curl --fail --show-error --location \
        https://persistent.oaistatic.com/codex-app-prod/linux/deb/latest/chatgpt_amd64.deb \
        --output /tmp/chatgpt.deb \
    && apt-get install --yes --no-install-recommends \
        /tmp/chrome-remote-desktop.deb /tmp/google-chrome-stable.deb /tmp/chatgpt.deb \
        xfce4 xfce4-terminal desktop-base dbus dbus-x11 xscreensaver \
        gnome-session-xsession libgl1-mesa-dri systemd \
        xauth xvfb xserver-xorg-core xserver-xorg-video-dummy \
        fonts-dejavu-core fonts-noto-cjk util-linux \
    && rm -f /tmp/chrome-remote-desktop.deb /tmp/google-chrome-stable.deb /tmp/chatgpt.deb \
    && rm -rf /var/lib/apt/lists/*

RUN groupadd --gid 1000 desktop \
    && useradd --uid 1000 --gid 1000 --create-home --shell /bin/bash desktop \
    && install -d /opt/desktop-home \
    && cp -a /etc/skel/. /opt/desktop-home/ \
    && printf '%s\n' \
        'export XDG_CURRENT_DESKTOP=GNOME XDG_SESSION_DESKTOP=gnome XDG_SESSION_TYPE=x11' \
        'exec /etc/X11/Xsession /usr/bin/gnome-session' \
        > /etc/chrome-remote-desktop-session

ENV HOME=/home/desktop \
    USER=desktop \
    LOGNAME=desktop \
    SHELL=/bin/bash \
    LANG=C.UTF-8 \
    XDG_RUNTIME_DIR=/run/user/1000

COPY --chmod=0755 entrypoint.sh /usr/local/bin/crd-entrypoint

WORKDIR /home/desktop
ENTRYPOINT ["/usr/local/bin/crd-entrypoint"]
