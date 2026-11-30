# shellcheck shell=bash disable=SC2034  # sourced by entrypoint.sh, which uses these
# ARK: Survival Ascended (Windows server, under Wine).
#
# MAP (TheIsland_WP, ScorchedEarth_WP, TheCenter_WP, Aberration_WP,
# Extinction_WP, Astraeos_WP, Ragnarok_WP), SERVER_NAME, SERVER_PASSWORD,
# ADMIN_PASSWORD (also RCON's), MAX_PLAYERS (70), PORT (7777), RCON_PORT
# (27020), MODS (comma-separated CurseForge mod ids), EXTRA_ARGS. Saves are in
# $DATA_DIR/server/ShooterGame/Saved.
APP_ID=2430930
STOP_TIMEOUT=120
BACKUP_PATHS="ShooterGame/Saved/SavedArks"
# shellcheck source=/dev/null
source /opt/game-server/games/wine.sh
EXE_DIR="$INSTALL_DIR/ShooterGame/Binaries/Win64"

game_configure() {
	wine_prepare "$EXE_DIR"
}

game_start() {
	local url="${MAP:-TheIsland_WP}?listen?Port=${PORT:-7777}"
	url+="?SessionName=${SERVER_NAME:-ARK on Containify}"
	url+="?RCONEnabled=True?RCONPort=${RCON_PORT:-27020}"
	url+="?ServerAdminPassword=${ADMIN_PASSWORD:?Set ADMIN_PASSWORD}"
	if [ -n "${SERVER_PASSWORD:-}" ]; then url+="?ServerPassword=$SERVER_PASSWORD"; fi
	local args=("$url" -server -log -NoBattlEye -WinLiveMaxPlayers="${MAX_PLAYERS:-70}")
	if [ -n "${MODS:-}" ]; then args+=(-mods="$MODS"); fi
	# shellcheck disable=SC2206
	args+=(${EXTRA_ARGS:-})
	cd "$EXE_DIR" || return 1
	wine_exec ./ArkAscendedServer.exe "${args[@]}"
}

rcon() {
	python3 /opt/game-server/games/rcon.py "127.0.0.1:${RCON_PORT:-27020}" "$ADMIN_PASSWORD" "$1"
}

game_save() { rcon SaveWorld; }

game_warn() { rcon "ServerChat Server restarting for an update in $1 minutes"; }

game_stop() {
	rcon SaveWorld && sleep 10 && rcon DoExit || return 1
	for _ in $(seq 1 60); do kill -0 "$1" 2>/dev/null || return 0; sleep 1; done
}
