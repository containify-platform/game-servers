# shellcheck shell=bash disable=SC2034  # sourced by entrypoint.sh, which uses these
# Abiotic Factor (Windows server, under Wine).
#
# SERVER_NAME, SERVER_PASSWORD, ADMIN_PASSWORD, MAX_PLAYERS (6), WORLD_NAME
# (the save, "Cascade"), PORT (7777), QUERY_PORT (27015), EXTRA_ARGS. Saves are
# in $DATA_DIR/server/AbioticFactor/Saved.
APP_ID=2857200
BACKUP_PATHS="AbioticFactor/Saved/SaveGames"
# shellcheck source=/dev/null
source /opt/game-server/games/wine.sh
EXE_DIR="$INSTALL_DIR/AbioticFactor/Binaries/Win64"

game_configure() {
	wine_prepare "$EXE_DIR"
}

game_start() {
	local args=(-log -newconsole -useperfthreads -NoAsyncLoadingThread
		-PORT="${PORT:-7777}" -QueryPort="${QUERY_PORT:-27015}"
		-MaxServerPlayers="${MAX_PLAYERS:-6}"
		-SteamServerName="${SERVER_NAME:-Abiotic Factor on Containify}"
		-WorldSaveName="${WORLD_NAME:-Cascade}")
	if [ -n "${SERVER_PASSWORD:-}" ]; then args+=(-ServerPassword="$SERVER_PASSWORD"); fi
	if [ -n "${ADMIN_PASSWORD:-}" ]; then args+=(-AdminPassword="$ADMIN_PASSWORD"); fi
	# shellcheck disable=SC2206
	args+=(${EXTRA_ARGS:-})
	cd "$EXE_DIR" || return 1
	wine_exec ./AbioticFactorServer-Win64-Shipping.exe "${args[@]}"
}
