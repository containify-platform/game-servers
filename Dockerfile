# One image for every game: DepotDownloader installs the game server onto the
# volume when the container starts, so the image itself has no Steam content.
# GAME picks the script in games/ that configures and launches it.
#
# Two targets: linux (the default, native servers) and wine (Windows-only
# servers under Wine, tagged -wine).
FROM debian:trixie-slim AS base

ARG DEPOTDOWNLOADER_VERSION=3.4.0
ARG DEPOTDOWNLOADER_SHA256=a999dec66b4850fc961bd50366696d23c2d0fad7b18790e6a5647b2f19097a53

RUN apt-get update \
	&& apt-get install -y --no-install-recommends \
		ca-certificates curl jq unzip procps tini gosu \
		libatomic1 libpulse0 libsdl2-2.0-0 \
		libcurl3t64-gnutls \
		xvfb xauth libxi6 libxrandr2 libxcursor1 libglu1-mesa \
		python3 \
	&& rm -rf /var/lib/apt/lists/*

RUN curl -fsSL -o /tmp/dd.zip "https://github.com/SteamRE/DepotDownloader/releases/download/DepotDownloader_${DEPOTDOWNLOADER_VERSION}/DepotDownloader-linux-x64.zip" \
	&& echo "${DEPOTDOWNLOADER_SHA256}  /tmp/dd.zip" | sha256sum -c - \
	&& unzip -q /tmp/dd.zip DepotDownloader -d /usr/local/bin \
	&& chmod +x /usr/local/bin/DepotDownloader \
	&& rm /tmp/dd.zip

RUN useradd --create-home --uid 1000 --shell /bin/bash steam

# DepotDownloader is a self-contained .NET app; the image has no ICU.
ENV DOTNET_SYSTEM_GLOBALIZATION_INVARIANT=1 \
	TINI_SUBREAPER=1 \
	DATA_DIR=/data \
	AUTO_UPDATE=1 \
	UPDATE_CHECK_MINUTES=15

COPY entrypoint.sh /opt/game-server/
COPY games/ /opt/game-server/games/

VOLUME /data
ENTRYPOINT ["/usr/bin/tini", "-g", "--", "/opt/game-server/entrypoint.sh"]

LABEL org.opencontainers.image.source="https://github.com/containify-platform/game-servers" \
	org.opencontainers.image.description="Steam dedicated servers installed with DepotDownloader" \
	org.opencontainers.image.licenses="MIT"

# Windows-only servers. 64-bit Wine only: Containify's microVM kernel can't
# run 32-bit binaries, and these servers are all 64-bit. The prefix lives on
# the volume ($DATA_DIR/wine), made on first start.
FROM base AS wine
RUN apt-get update \
	&& apt-get install -y --no-install-recommends wine wine64 winbind cabextract \
	&& rm -rf /var/lib/apt/lists/*
ENV WINEDEBUG=-all \
	WINEARCH=win64 \
	WINEDLLOVERRIDES="mscoree,mshtml=" \
	DISPLAY=:99

FROM base AS linux
