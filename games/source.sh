# shellcheck shell=bash disable=SC2034  # sourced by the Source 1 games' scripts
# Source 1 dedicated servers (srcds): Garry's Mod, Team Fortress 2, Left 4
# Dead 2. The game's script sets SRCDS_GAME, SRCDS_RUN and SRCDS_MAP.
#
# PORT (27015, UDP game + TCP RCON), GSLT (optional: lists the server in the
# browser), SERVER_NAME, SERVER_PASSWORD, RCON_PASSWORD, MAX_PLAYERS, MAP,
# EXTRA_ARGS (more +convar value pairs). server.cfg goes in
# $DATA_DIR/server/<game>/cfg.

source_start() {
	local args=(-game "$SRCDS_GAME" -console -norestart -usercon
		-port "${PORT:-27015}" +maxplayers "${MAX_PLAYERS:-$SRCDS_PLAYERS}"
		+map "${MAP:-$SRCDS_MAP}"
		+hostname "${SERVER_NAME:-$SRCDS_GAME on Containify}")
	if [ -n "${GSLT:-}" ]; then args+=(+sv_setsteamaccount "$GSLT"); fi
	if [ -n "${SERVER_PASSWORD:-}" ]; then args+=(+sv_password "$SERVER_PASSWORD"); fi
	if [ -n "${RCON_PASSWORD:-}" ]; then args+=(+rcon_password "$RCON_PASSWORD"); fi
	# shellcheck disable=SC2206
	args+=("$@" ${EXTRA_ARGS:-})
	exec "./$SRCDS_RUN" "${args[@]}"
}
