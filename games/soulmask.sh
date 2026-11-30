# shellcheck shell=bash disable=SC2034  # sourced by entrypoint.sh, which uses these
# Soulmask (the depot has a native Linux server).
#
# MAP (Level01_Main; DLC_Level01_Main for the Shifting Sands map), SERVER_NAME,
# SERVER_PASSWORD, ADMIN_PASSWORD, MAX_PLAYERS (20), MODE (pve,
# pvp), PORT (8777), QUERY_PORT (27015), ECHO_PORT (18888, local only),
# EXTRA_ARGS. Saves are in $DATA_DIR/server/WS/Saved.
APP_ID=3017300
BACKUP_PATHS="WS/Saved"

game_start() {
	local args=(WS "${MAP:-Level01_Main}" -server -log -UTF8Output -forcepassthrough -MULTIHOME=0.0.0.0
		-SteamServerName="${SERVER_NAME:-Soulmask on Containify}"
		-MaxPlayers="${MAX_PLAYERS:-20}"
		-port="${PORT:-8777}" -QueryPort="${QUERY_PORT:-27015}" -EchoPort="${ECHO_PORT:-18888}"
		-"${MODE:-pve}" -saving=600 -backup=900)
	if [ -n "${SERVER_PASSWORD:-}" ]; then args+=(-PSW="$SERVER_PASSWORD"); fi
	if [ -n "${ADMIN_PASSWORD:-}" ]; then args+=(-adminpsw="$ADMIN_PASSWORD"); fi
	# shellcheck disable=SC2206
	args+=(${EXTRA_ARGS:-})
	export LD_LIBRARY_PATH="$INSTALL_DIR/linux64:${LD_LIBRARY_PATH:-}"
	exec ./WS/Binaries/Linux/WSServer-Linux-Shipping "${args[@]}"
}
