# shellcheck shell=bash disable=SC2034  # sourced by entrypoint.sh, which uses these
# Core Keeper: the server's ARGUMENTS.txt lists every option.
#
# WORLD_NAME, WORLD_SEED (first start only), WORLD_MODE (Normal, Hard,
# Creative, Casual), MAX_PLAYERS (8), PORT (direct connections and crossplay;
# unset = Steam relay only), SERVER_PASSWORD (direct connections only; the Game
# ID needs none), GAME_ID (15-28 characters, no Y, y, x, 0 or O; when unset,
# one is made on first start and kept in $DATA_DIR/.gameid), EXTRA_ARGS.
APP_ID=1963720
BACKUP_PATHS="../saves"

game_start() {
	local args=(-batchmode -logfile -
		-datapath "$DATA_DIR/saves"
		-world 0
		-worldname "${WORLD_NAME:-Core Keeper on Containify}"
		-worldmode "${WORLD_MODE:-Normal}"
		-maxplayers "${MAX_PLAYERS:-8}")
	if [ -n "${WORLD_SEED:-}" ]; then args+=(-worldseed "$WORLD_SEED"); fi
	# The server makes a new Game ID each start unless it's given one.
	local id="${GAME_ID:-}"
	if [ -z "$id" ]; then
		if [ ! -s "$DATA_DIR/.gameid" ]; then
			# tr stops on SIGPIPE once head has 28 characters.
			{ LC_ALL=C tr -dc 'A-NP-XZa-wz1-9' </dev/urandom | head -c 28 || true; } >"$DATA_DIR/.gameid"
		fi
		id="$(cat "$DATA_DIR/.gameid")"
	fi
	args+=(-gameid "$id")
	if [ -n "${PORT:-}" ]; then args+=(-port "$PORT"); fi
	if [ -n "${SERVER_PASSWORD:-}" ]; then args+=(-password "$SERVER_PASSWORD"); fi
	# shellcheck disable=SC2206
	args+=(${EXTRA_ARGS:-})
	rm -f GameInfo.txt /tmp/.X99-lock
	# Unity wants a display, even headless.
	Xvfb :99 -screen 0 1x1x24 -nolisten tcp >/dev/null 2>&1 &
	# The Game ID is in GameInfo.txt once the world is up.
	(for _ in $(seq 1 600); do
		if [ -s GameInfo.txt ]; then echo "[game-server] $(tr '\n' ' ' <GameInfo.txt)"; break; fi
		sleep 1
	done) &
	export DISPLAY=:99 LD_LIBRARY_PATH="$INSTALL_DIR/linux64:${LD_LIBRARY_PATH:-}"
	exec ./CoreKeeperServer "${args[@]}"
}
