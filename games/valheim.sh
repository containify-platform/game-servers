# shellcheck shell=bash disable=SC2034  # sourced by entrypoint.sh, which uses these
# Valheim: https://valheim.fandom.com/wiki/Dedicated_servers
#
# SERVER_NAME, WORLD_NAME, SERVER_PASSWORD (5+ characters, not part of the
# name), PUBLIC (1 lists it in the server browser), CROSSPLAY (1 lets Xbox and
# Game Pass players join through PlayFab), PORT (2456; the Steam query port is
# PORT+1), PRESET / MODIFIERS (world settings, e.g. "hard", "combat:veryhard
# raids:none").
APP_ID=896660

game_start() {
	local args=(-nographics -batchmode
		-name "${SERVER_NAME:-Valheim on Containify}"
		-port "${PORT:-2456}"
		-world "${WORLD_NAME:-Dedicated}"
		-password "${SERVER_PASSWORD:?Set SERVER_PASSWORD (5+ characters)}"
		-public "${PUBLIC:-1}"
		-savedir "$DATA_DIR/saves"
		-saveinterval "${SAVE_INTERVAL:-600}"
		-backups "${BACKUPS:-4}")
	if [ "${CROSSPLAY:-0}" = 1 ]; then args+=(-crossplay); fi
	if [ -n "${PRESET:-}" ]; then args+=(-preset "$PRESET"); fi
	for m in ${MODIFIERS:-}; do args+=(-modifier "${m%%:*}" "${m#*:}"); done
	export LD_LIBRARY_PATH="$INSTALL_DIR/linux64:${LD_LIBRARY_PATH:-}" SteamAppId=892970
	exec ./valheim_server.x86_64 "${args[@]}"
}
