# shellcheck shell=bash disable=SC2034  # sourced by entrypoint.sh, which uses these
# Garry's Mod, on its x86-64 branch (srcds_run_x64). See source.sh for the
# common settings; also GAMEMODE (sandbox, terrortown, ...) and
# WORKSHOP_COLLECTION (a collection id: its addons are downloaded at start).
APP_ID=4020
STEAM_BRANCH="${STEAM_BRANCH:-x86-64}"
SRCDS_GAME=garrysmod SRCDS_RUN=srcds_run_x64 SRCDS_MAP=gm_construct SRCDS_PLAYERS=16
# shellcheck source=/dev/null
source /opt/game-server/games/source.sh

game_start() {
	local extra=(+gamemode "${GAMEMODE:-sandbox}")
	if [ -n "${WORKSHOP_COLLECTION:-}" ]; then extra+=(+host_workshop_collection "$WORKSHOP_COLLECTION"); fi
	source_start "${extra[@]}"
}
