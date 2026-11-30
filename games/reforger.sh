# shellcheck shell=bash disable=SC2034  # sourced by entrypoint.sh, which uses these
# Arma Reforger: https://community.bistudio.com/wiki/Arma_Reforger:Server_Hosting
#
# SERVER_NAME, SERVER_PASSWORD, ADMIN_PASSWORD, MAX_PLAYERS (64), SCENARIO
# (a scenario id, Conflict Everon by default), CROSSPLAY (true lets Xbox and
# PlayStation join, vanilla only), MODS (Workshop ids, separated by commas),
# PORT (2001), PUBLIC_IP and PUBLIC_PORT (where players reach PORT, which the
# server registers with Bohemia's server list; on Containify, the game
# endpoint's CONTAINIFY_ENDPOINT_GAME_PUBLIC_IP and _PUBLIC_PORT), A2S_PORT
# (17777). The profile (saves, logs, downloaded mods) is in $DATA_DIR/profile.
APP_ID=1874900
BACKUP_PATHS="../profile/profile"

game_configure() {
	mkdir -p "$DATA_DIR/profile"
	python3 - "$DATA_DIR/profile/containify.json" <<'PY'
import json, os, sys
env = os.environ
mods = [{"modId": m.strip()} for m in env.get("MODS", "").split(",") if m.strip()]
cfg = {
    "bindAddress": "0.0.0.0",
    "bindPort": int(env.get("PORT", "2001")),
    "publicAddress": env.get("PUBLIC_IP", ""),
    "publicPort": int(env.get("PUBLIC_PORT") or env.get("PORT", "2001")),
    "a2s": {"address": "0.0.0.0", "port": int(env.get("A2S_PORT", "17777"))},
    "game": {
        "name": env.get("SERVER_NAME") or "Arma Reforger on Containify",
        "password": env.get("SERVER_PASSWORD", ""),
        "passwordAdmin": env.get("ADMIN_PASSWORD", ""),
        "scenarioId": env.get("SCENARIO") or "{ECC61978EDCC2B5A}Missions/23_Campaign.conf",
        "maxPlayers": int(env.get("MAX_PLAYERS", "64")),
        "visible": True,
        "crossPlatform": env.get("CROSSPLAY", "false") == "true",
        "gameProperties": {
            "serverMaxViewDistance": 2500,
            "networkViewDistance": 1500,
            "disableThirdPerson": False,
            "battlEye": True,
        },
        "mods": mods,
    },
    "operating": {"lobbyPlayerSynchronise": True},
}
json.dump(cfg, open(sys.argv[1], "w"), indent=2)
PY
}

game_start() {
	# shellcheck disable=SC2206
	local extra=(${EXTRA_ARGS:-})
	exec ./ArmaReforgerServer -config "$DATA_DIR/profile/containify.json" -profile "$DATA_DIR/profile" \
		-maxFPS "${MAX_FPS:-60}" -logStats 300000 "${extra[@]}"
}
