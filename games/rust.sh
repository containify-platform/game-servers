# shellcheck shell=bash disable=SC2034  # sourced by entrypoint.sh, which uses these
# Rust: https://wiki.facepunch.com/rust/Creating-a-server
#
# PORT (28015), RCON_PORT (28016, WebRCON), RCON_PASSWORD, SERVER_NAME,
# SERVER_DESCRIPTION, SERVER_URL, SERVER_IMAGE (header image URL), WORLD_SIZE,
# SEED, MAX_PLAYERS, SAVE_INTERVAL, IDENTITY ("containify"), OXIDE (1 installs
# Oxide/uMod after every update), EXTRA_ARGS (more +convar value pairs).
APP_ID=258550
STOP_TIMEOUT=120
# Rust only binds IPv4 (+server.ip :: doesn't bind, and WebRCON throws on it).
RELAY_UDP="${PORT:-28015}"
RELAY_TCP="${RCON_PORT:-28016}"

game_installed() {
	# An update replaces the game's assemblies, so Oxide goes back on top.
	rm -f "$DATA_DIR/.oxide"
}

game_configure() {
	if [ "${OXIDE:-0}" = 1 ] && [ ! -f "$DATA_DIR/.oxide" ]; then
		echo "[game-server] Installing Oxide"
		local zip
		zip="$(mktemp --suffix .zip)"
		curl -fsSL -o "$zip" https://github.com/OxideMod/Oxide.Rust/releases/latest/download/Oxide.Rust-linux.zip
		unzip -oq "$zip" -d "$INSTALL_DIR"
		rm -f "$zip"
		touch "$DATA_DIR/.oxide"
	fi
	if [ "${OXIDE:-0}" != 1 ] && [ -f "$DATA_DIR/.oxide" ]; then
		echo "[game-server] Oxide is installed; set VALIDATE=1 for one start to remove it"
	fi
}

game_start() {
	local args=(-batchmode -nographics -logfile -
		+server.ip 0.0.0.0 +server.port "${PORT:-28015}"
		+rcon.ip 0.0.0.0 +rcon.port "${RCON_PORT:-28016}" +rcon.web 1
		+rcon.password "${RCON_PASSWORD:?Set RCON_PASSWORD}"
		+server.identity "${IDENTITY:-containify}"
		+server.hostname "${SERVER_NAME:-Rust on Containify}"
		+server.description "${SERVER_DESCRIPTION:-}"
		+server.level "Procedural Map"
		+server.worldsize "${WORLD_SIZE:-3000}" +server.seed "${SEED:-12345}"
		+server.maxplayers "${MAX_PLAYERS:-50}"
		+server.saveinterval "${SAVE_INTERVAL:-300}")
	if [ -n "${SERVER_URL:-}" ]; then args+=(+server.url "$SERVER_URL"); fi
	if [ -n "${SERVER_IMAGE:-}" ]; then args+=(+server.headerimage "$SERVER_IMAGE"); fi
	# shellcheck disable=SC2206
	args+=(${EXTRA_ARGS:-})
	export LD_LIBRARY_PATH="$INSTALL_DIR/RustDedicated_Data/Plugins/x86_64:$INSTALL_DIR:${LD_LIBRARY_PATH:-}"
	exec ./RustDedicated "${args[@]}"
}

rcon() {
	python3 /opt/game-server/games/webrcon.py "127.0.0.1:${RCON_PORT:-28016}" "$RCON_PASSWORD" "$1"
}

game_warn() {
	rcon "say Server restarting for an update in $1 minutes"
}

game_stop() {
	# quit saves the map first.
	rcon "save" && rcon "quit" || return 1
	for _ in $(seq 1 90); do kill -0 "$1" 2>/dev/null || return 0; sleep 1; done
}
