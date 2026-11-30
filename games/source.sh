# shellcheck shell=bash disable=SC2034  # sourced by the Source 1 games' scripts
# Source 1 dedicated servers (srcds), 64-bit builds only: Garry's Mod and Team
# Fortress 2. The game's script sets SRCDS_GAME, SRCDS_RUN and SRCDS_MAP.
#
# PORT (27015, UDP game + TCP RCON), GSLT (optional: lists the server in the
# browser), SERVER_NAME, SERVER_PASSWORD, RCON_PASSWORD, MAX_PLAYERS, MAP,
# EXTRA_ARGS (more +convar value pairs). server.cfg goes in
# $DATA_DIR/server/<game>/cfg.

# srcds_run splits its arguments again, so anything with spaces (the name,
# passwords) goes in cfg/containify.cfg, run at start with +exec.
cfg_quote() {
	printf '"%s"' "${1//\"/}"
}

source_start() {
	local name="${SERVER_NAME:-}"
	[ -n "$name" ] || name="$SRCDS_GAME on Containify"
	mkdir -p "$INSTALL_DIR/$SRCDS_GAME/cfg"
	{
		echo "hostname $(cfg_quote "$name")"
		echo "sv_password $(cfg_quote "${SERVER_PASSWORD:-}")"
		if [ -n "${RCON_PASSWORD:-}" ]; then echo "rcon_password $(cfg_quote "$RCON_PASSWORD")"; fi
	} >"$INSTALL_DIR/$SRCDS_GAME/cfg/containify.cfg"
	local args=(-game "$SRCDS_GAME" -console -norestart -usercon
		-port "${PORT:-27015}" +maxplayers "${MAX_PLAYERS:-$SRCDS_PLAYERS}"
		+exec containify.cfg
		+map "${MAP:-$SRCDS_MAP}")
	if [ -n "${GSLT:-}" ]; then args+=(+sv_setsteamaccount "$GSLT"); fi
	# shellcheck disable=SC2206
	args+=("$@" ${EXTRA_ARGS:-})
	exec "./$SRCDS_RUN" "${args[@]}"
}
