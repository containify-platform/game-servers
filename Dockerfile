# One image for every game: DepotDownloader installs the game server onto the
# volume when the container starts, so the image itself has no Steam content.
# GAME picks the script in games/ that configures and launches it.
FROM debian:trixie-slim

ARG DEPOTDOWNLOADER_VERSION=3.4.0
ARG DEPOTDOWNLOADER_SHA256=a999dec66b4850fc961bd50366696d23c2d0fad7b18790e6a5647b2f19097a53

RUN dpkg --add-architecture i386 \
	&& apt-get update \
	&& apt-get install -y --no-install-recommends \
		ca-certificates curl jq unzip procps tini gosu \
		libatomic1 libpulse0 libc6:i386 lib32gcc-s1 lib32stdc++6 libsdl2-2.0-0 \
		libcurl3t64-gnutls libcurl3t64-gnutls:i386 zlib1g:i386 libncurses6:i386 \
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
	UPDATE_CHECK_MINUTES=15 \
	STEAM_BRANCH=public

COPY entrypoint.sh /opt/game-server/
COPY games/ /opt/game-server/games/

VOLUME /data
ENTRYPOINT ["/usr/bin/tini", "-g", "--", "/opt/game-server/entrypoint.sh"]

LABEL org.opencontainers.image.source="https://github.com/containify-platform/game-servers" \
	org.opencontainers.image.description="Steam dedicated servers installed with DepotDownloader" \
	org.opencontainers.image.licenses="MIT"
