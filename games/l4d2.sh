# shellcheck shell=bash disable=SC2034  # sourced by entrypoint.sh, which uses these
# Left 4 Dead 2. See source.sh for the settings; also GAME_MODE (coop,
# versus, survival, realism, scavenge).
APP_ID=222860
SRCDS_GAME=left4dead2 SRCDS_RUN=srcds_run SRCDS_MAP=c1m1_hotel SRCDS_PLAYERS=8
# shellcheck source=/dev/null
source /opt/game-server/games/source.sh

game_start() {
	source_start +mp_gamemode "${GAME_MODE:-coop}"
}
