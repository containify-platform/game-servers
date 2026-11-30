# shellcheck shell=bash disable=SC2034  # sourced by entrypoint.sh, which uses these
# Counter-Strike 2: https://developer.valvesoftware.com/wiki/Counter-Strike_2/Dedicated_Servers
#
# PORT (27015, UDP game + TCP RCON), GSLT (a Game Server Login Token from
# https://steamcommunity.com/dev/managegameservers, app 730; without one the
# server can't be listed or reached from the internet), SERVER_NAME,
# SERVER_PASSWORD, RCON_PASSWORD, MAX_PLAYERS, MAP, GAME_MODE (competitive,
# casual, deathmatch, wingman, armsrace), EXTRA_ARGS (more +convar value pairs).
APP_ID=730

game_start() {
	local type=0 mode=1
	case "${GAME_MODE:-competitive}" in
		casual) type=0 mode=0 ;;
		competitive) type=0 mode=1 ;;
		wingman) type=0 mode=2 ;;
		armsrace) type=1 mode=0 ;;
		deathmatch) type=1 mode=2 ;;
	esac
	local args=(-dedicated -console -usercon
		-port "${PORT:-27015}" -maxplayers "${MAX_PLAYERS:-10}"
		+game_type "$type" +game_mode "$mode"
		+map "${MAP:-de_dust2}"
		+hostname "${SERVER_NAME:-Counter-Strike 2 on Containify}")
	if [ -n "${GSLT:-}" ]; then args+=(+sv_setsteamaccount "$GSLT"); fi
	if [ -n "${SERVER_PASSWORD:-}" ]; then args+=(+sv_password "$SERVER_PASSWORD"); fi
	if [ -n "${RCON_PASSWORD:-}" ]; then args+=(+rcon_password "$RCON_PASSWORD"); fi
	# shellcheck disable=SC2206
	args+=(${EXTRA_ARGS:-})
	exec ./game/cs2.sh "${args[@]}"
}
