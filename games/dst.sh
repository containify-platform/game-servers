# shellcheck shell=bash disable=SC2034  # sourced by entrypoint.sh, which uses these
# Don't Starve Together: the overworld (Master) and, with CAVES_PORT set, a
# caves shard. Players are sent to the caves by port number, so CAVES_PORT
# must be the public port (an endpoint that listens on its public port).
#
# CLUSTER_TOKEN (from the game: Account > Game Servers, or klei.com/account),
# SERVER_NAME, DESCRIPTION, SERVER_PASSWORD, MAX_PLAYERS (6), GAME_MODE
# (survival, endless, wilderness), PVP (true/false), INTENTION (cooperative,
# social, competitive, madness), PORT (10999), CAVES_PORT (off). The world is in
# $DATA_DIR/klei/containify.
APP_ID=343050
BACKUP_PATHS="../klei"

game_configure() {
	local cluster="$DATA_DIR/klei/containify" name="${SERVER_NAME:-}"
	[ -n "$name" ] || name="Don't Starve Together on Containify"
	mkdir -p "$cluster/Master"
	local shard="shard_enabled = false"
	if [ -n "${CAVES_PORT:-}" ]; then
		mkdir -p "$cluster/Caves"
		[ -s "$cluster/cluster_key.txt" ] || (tr -dc 'a-zA-Z0-9' </dev/urandom | head -c 24 >"$cluster/cluster_key.txt") || true
		shard="shard_enabled = true
bind_ip = 127.0.0.1
master_ip = 127.0.0.1
master_port = 10888
cluster_key = $(cat "$cluster/cluster_key.txt")"
		cat >"$cluster/Caves/server.ini" <<INI
[NETWORK]
server_port = $CAVES_PORT

[SHARD]
is_master = false
name = Caves

[STEAM]
master_server_port = 27019
authentication_port = 8769

[ACCOUNT]
encode_user_path = true
INI
		[ -f "$cluster/Caves/worldgenoverride.lua" ] || cat >"$cluster/Caves/worldgenoverride.lua" <<'LUA'
return {
	override_enabled = true,
	preset = "DST_CAVE",
}
LUA
	fi
	printf '%s' "${CLUSTER_TOKEN:?Set CLUSTER_TOKEN}" >"$cluster/cluster_token.txt"
	cat >"$cluster/cluster.ini" <<INI
[GAMEPLAY]
game_mode = ${GAME_MODE:-survival}
max_players = ${MAX_PLAYERS:-6}
pvp = ${PVP:-false}
pause_when_empty = true

[NETWORK]
cluster_name = $name
cluster_description = ${DESCRIPTION:-}
cluster_password = ${SERVER_PASSWORD:-}
cluster_intention = ${INTENTION:-cooperative}
lan_only_cluster = false
offline_cluster = false

[MISC]
console_enabled = true

[SHARD]
$shard
INI
	cat >"$cluster/Master/server.ini" <<INI
[NETWORK]
server_port = ${PORT:-10999}

[SHARD]
is_master = true

[STEAM]
master_server_port = 27018
authentication_port = 8768

[ACCOUNT]
encode_user_path = true
INI
}

game_start() {
	cd bin64 || return 1
	export LD_LIBRARY_PATH="$INSTALL_DIR/bin64/lib64:$INSTALL_DIR/linux64:${LD_LIBRARY_PATH:-}"
	local run=(./dontstarve_dedicated_server_nullrenderer_x64 -console
		-persistent_storage_root "$DATA_DIR" -conf_dir klei -cluster containify)
	if [ -z "${CAVES_PORT:-}" ]; then exec "${run[@]}" -shard Master; fi
	# Both shards; when either exits, stop the other, so the restart starts both.
	"${run[@]}" -shard Master &
	local master=$!
	"${run[@]}" -shard Caves &
	local caves=$!
	trap 'kill -INT $master $caves 2>/dev/null' INT TERM
	wait -n $master $caves || true
	kill -INT $master $caves 2>/dev/null || true
	wait $master $caves 2>/dev/null || true
	wait $master $caves 2>/dev/null || true
}

game_stop() {
	# c_shutdown() saves; DST reads its console from stdin, which it doesn't have
	# here, so SIGINT (which also saves) does the work.
	return 1
}
