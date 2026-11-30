# shellcheck shell=bash disable=SC2034  # sourced by entrypoint.sh, which uses these
# Satisfactory: https://satisfactory.wiki.gg/wiki/Dedicated_servers
#
# PORT (7777: the game on UDP and the server API on TCP, which players' clients
# expect on one port number), RELIABLE_PORT (8888, TCP), and
# RELIABLE_PUBLIC_PORT: the port players reach RELIABLE_PORT at, which the
# server tells them (on Containify, {{ CONTAINIFY_ENDPOINT_RELIABLE_PUBLIC_PORT }}).
# The server is named and claimed from the game's Server Manager. Saves are in
# $DATA_DIR/epic/FactoryGame/Saved/SaveGames.
APP_ID=1690800
STOP_TIMEOUT=60
BACKUP_PATHS="../epic/FactoryGame/Saved/SaveGames"

game_configure() {
	# The server keeps saves and settings under ~/.config/Epic; keep them on
	# the volume.
	mkdir -p "$DATA_DIR/epic" "$HOME/.config"
	ln -sfn "$DATA_DIR/epic" "$HOME/.config/Epic"
}

game_start() {
	local args=(FactoryGame -log -unattended
		-Port="${PORT:-7777}"
		-ReliablePort="${RELIABLE_PORT:-8888}")
	if [ -n "${RELIABLE_PUBLIC_PORT:-}" ]; then args+=(-ExternalReliablePort="$RELIABLE_PUBLIC_PORT"); fi
	# shellcheck disable=SC2206
	args+=(${EXTRA_ARGS:-})
	exec ./Engine/Binaries/Linux/FactoryServer-Linux-Shipping "${args[@]}"
}
