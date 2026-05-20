FROM --platform=linux/amd64 ubuntu:24.04

LABEL org.opencontainers.image.title="Windrose Dedicated Server" \
      org.opencontainers.image.description="Dockerized Windrose (Steam app 4129620) dedicated server for Linux, running under Wine." \
      org.opencontainers.image.source="https://github.com/systematiq-one/windrose-server" \
      org.opencontainers.image.licenses="MIT"

# Wine stable from WineHQ (currently 11.0 on Ubuntu 24.04 / Noble).
ENV DEBIAN_FRONTEND=noninteractive \
    WINEDEBUG=-all \
    WINEPREFIX=/home/steam/.wine \
    WINEARCH=win64 \
    STEAMCMD_DIR=/home/steam/steamcmd \
    SERVER_DIR=/home/steam/windrose \
    WINDROSE_APPID=4129620

RUN dpkg --add-architecture i386 \
 && apt-get update \
 && apt-get install -y --no-install-recommends \
        ca-certificates curl wget gnupg lib32gcc-s1 lib32stdc++6 \
        locales tini xvfb cabextract p7zip-full jq procps \
        unzip xz-utils \
 && locale-gen en_US.UTF-8 \
 && mkdir -pm 755 /etc/apt/keyrings \
 && wget -qO /etc/apt/keyrings/winehq-archive.key https://dl.winehq.org/wine-builds/winehq.key \
 && wget -qNP /etc/apt/sources.list.d/ https://dl.winehq.org/wine-builds/ubuntu/dists/noble/winehq-noble.sources \
 && apt-get update \
 && apt-get install -y --no-install-recommends winehq-stable \
 && curl -sL https://raw.githubusercontent.com/Winetricks/winetricks/master/src/winetricks \
        -o /usr/local/bin/winetricks \
 && chmod +x /usr/local/bin/winetricks \
 && rm -rf /var/lib/apt/lists/*

ENV LANG=en_US.UTF-8 LC_ALL=en_US.UTF-8

RUN userdel -r ubuntu 2>/dev/null || true \
 && useradd -m -u 1000 -s /bin/bash steam
USER steam
WORKDIR /home/steam

RUN mkdir -p "$STEAMCMD_DIR" "$SERVER_DIR" \
 && cd "$STEAMCMD_DIR" \
 && curl -sL https://steamcdn-a.akamaihd.net/client/installer/steamcmd_linux.tar.gz | tar -xz

# Initialize Wine prefix and pre-install common UE5 runtime deps
RUN wineboot --init \
 && wineserver -w \
 && xvfb-run -a winetricks -q --unattended vcrun2022 d3dcompiler_47 \
 && wineserver -w

COPY --chown=steam:steam entry.sh /home/steam/entry.sh
RUN chmod +x /home/steam/entry.sh

# Persist the whole server tree so app_update doesn't re-download on every start
VOLUME ["/home/steam/windrose"]

# Default UDP ports reported by third-party hosts. Unconfirmed against shipped binary.
# For reliable NAT punch-through, prefer `--network=host` over these EXPOSE entries.
EXPOSE 7777/udp 7778/udp

HEALTHCHECK --interval=30s --timeout=5s --start-period=5m --retries=3 \
    CMD pgrep -f WindroseServer-Win64-Shipping.exe >/dev/null || exit 1

ENTRYPOINT ["/usr/bin/tini", "--", "/home/steam/entry.sh"]
