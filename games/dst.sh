# shellcheck shell=bash disable=SC2034  # sourced by entrypoint.sh, which uses these
# Don't Starve Together: one shard (the overworld), no caves, since a caves
# shard needs a second public port that players are sent to by number.
#
# CLUSTER_TOKEN (from the game: Account > Game Servers, or klei.com/account),
# SERVER_NAME, DESCRIPTION, SERVER_PASSWORD, MAX_PLAYERS (6), GAME_MODE
# (survival, endless, wilderness), PVP (true/false), INTENTION (cooperative,
# social, competitive, madness), PORT (10999). The world is in
# $DATA_DIR/klei/containify.
APP_ID=343050
BACKUP_PATHS="../klei"

game_configure() {
	local cluster="$DATA_DIR/klei/containify" name="${SERVER_NAME:-}"
	[ -n "$name" ] || name="Don't Starve Together on Containify"
	mkdir -p "$cluster/Master"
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
shard_enabled = false
INI
	cat >"$cluster/Master/server.ini" <<INI
[NETWORK]
server_port = ${PORT:-10999}

[SHARD]
is_master = true

[ACCOUNT]
encode_user_path = true
INI
}

game_start() {
	cd bin64 || return 1
	export LD_LIBRARY_PATH="$INSTALL_DIR/bin64/lib64:$INSTALL_DIR/linux64:${LD_LIBRARY_PATH:-}"
	exec ./dontstarve_dedicated_server_nullrenderer_x64 -console \
		-persistent_storage_root "$DATA_DIR" -conf_dir klei -cluster containify -shard Master
}

game_stop() {
	# c_shutdown() saves; DST reads its console from stdin, which it doesn't have
	# here, so SIGINT (which also saves) does the work.
	return 1
}
