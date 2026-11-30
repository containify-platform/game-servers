# shellcheck shell=bash disable=SC2034  # sourced by entrypoint.sh, which uses these
# Team Fortress 2 (64-bit srcds). See source.sh for the settings.
APP_ID=232250
SRCDS_GAME=tf SRCDS_RUN=srcds_run_64 SRCDS_MAP=ctf_2fort SRCDS_PLAYERS=24
# shellcheck source=/dev/null
source /opt/game-server/games/source.sh

game_start() {
	source_start
}
