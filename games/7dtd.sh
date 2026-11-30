# shellcheck shell=bash disable=SC2034  # sourced by entrypoint.sh, which uses these
# 7 Days to Die: https://7daystodie.fandom.com/wiki/Server
#
# SERVER_NAME, DESCRIPTION, SERVER_PASSWORD, MAX_PLAYERS (8), WORLD
# (Navezgane, or RWG for a generated one), SEED (for RWG), WORLD_SIZE (RWG,
# 6144), DIFFICULTY (0-5, 2), PORT (26900, TCP and UDP: clients are told it,
# so on Containify it's an endpoint that listens on its public port), and
# SETTINGS for anything else in serverconfig.xml ("Name=Value,Name=Value").
# Saves and generated worlds are in $DATA_DIR/7dtd. Telnet stays on localhost
# for saves and update warnings.
APP_ID=294420
BACKUP_PATHS="../7dtd/Saves"
STOP_TIMEOUT=60

game_configure() {
	mkdir -p "$DATA_DIR/7dtd"
	python3 - "$INSTALL_DIR/serverconfig.xml" "$INSTALL_DIR/containify.xml" <<'PY'
import os, sys, xml.etree.ElementTree as ET
src, dst = sys.argv[1:3]
tree = ET.parse(src)
root = tree.getroot()
env = os.environ
wanted = {
    "ServerName": env.get("SERVER_NAME") or "7 Days to Die on Containify",
    "ServerDescription": env.get("DESCRIPTION", ""),
    "ServerPassword": env.get("SERVER_PASSWORD", ""),
    "ServerMaxPlayerCount": env.get("MAX_PLAYERS", "8"),
    "ServerPort": env.get("PORT", "26900"),
    "GameWorld": env.get("WORLD", "Navezgane"),
    "WorldGenSeed": env.get("SEED", "containify"),
    "WorldGenSize": env.get("WORLD_SIZE", "6144"),
    "GameName": "Containify",
    "GameDifficulty": env.get("DIFFICULTY", "2"),
    "UserDataFolder": os.path.join(env["DATA_DIR"], "7dtd"),
    "TelnetEnabled": "true",
    "TelnetPort": "8081",
    "TelnetPassword": "",
    "WebDashboardEnabled": "false",
    "TerminalWindowEnabled": "false",
}
for pair in filter(None, env.get("SETTINGS", "").split(",")):
    if "=" in pair:
        k, v = pair.split("=", 1)
        wanted[k.strip()] = v.strip()
props = {p.get("name"): p for p in root.iter("property")}
for k, v in wanted.items():
    if k in props:
        props[k].set("value", v)
    else:
        ET.SubElement(root, "property", name=k, value=v)
tree.write(dst, encoding="utf-8", xml_declaration=True)
PY
}

game_start() {
	export LD_LIBRARY_PATH="$INSTALL_DIR:${LD_LIBRARY_PATH:-}"
	# shellcheck disable=SC2206
	local extra=(${EXTRA_ARGS:-})
	exec ./7DaysToDieServer.x86_64 -logfile - -quit -batchmode -nographics -dedicated \
		-configfile=containify.xml "${extra[@]}"
}

# Telnet without a password only listens on localhost.
telnet_cmd() {
	python3 - "$1" <<'PY'
import socket, sys, time
s = socket.create_connection(("127.0.0.1", 8081), timeout=10)
time.sleep(1)
s.sendall(sys.argv[1].encode() + b"\n")
time.sleep(2)
s.close()
PY
}

game_warn() { telnet_cmd "say \"Server restarting for an update in $1 minutes\""; }

game_stop() {
	telnet_cmd saveworld && sleep 3 && telnet_cmd shutdown
}
