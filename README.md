# game-servers

Steam dedicated servers for [Containify](https://containify.cloud), installed
with [DepotDownloader](https://github.com/SteamRE/DepotDownloader) instead of
steamcmd.

One image runs every game: `ghcr.io/containify-platform/game-server`. Set `GAME`
and mount a volume at `/data`. When the container starts, DepotDownloader
downloads the game onto the volume (anonymously: these are free dedicated
server apps), and later starts skip unchanged files. The image holds no Steam
content.

| `GAME`       | Steam app | Ports                                                  |
| ------------ | --------- | ------------------------------------------------------ |
| `valheim`    | 896660    | 2456/udp game, 2457/udp query                          |
| `palworld`   | 2394010   | 8211/udp game                                          |
| `rust`       | 258550    | 28015/udp game, 28016/tcp WebRCON                      |
| `cs2`        | 730       | 27015/udp game, 27015/tcp RCON                         |
| `corekeeper` | 1963720   | Steam relay (Game ID); `PORT`/udp for direct joins     |
| `unturned`   | 1110390   | Steam relay (server code, Fake IP); 27015-27016/udp    |
| `dst`        | 343050    | 10999/udp (one shard, no caves)                        |
| `gmod`       | 4020      | 27015/udp game, 27015/tcp RCON (x86-64 branch)         |
| `tf2`        | 232250    | 27015/udp game, 27015/tcp RCON                         |
| `soulmask`   | 3017300   | 8777/udp game, 27015/udp query                         |
| `satisfactory` | 1690800 | 7777/udp game + 7777/tcp API, 8888/tcp reliable (`RELIABLE_PUBLIC_PORT`) |

Windows-only servers run under Wine, in the `-wine` image
(`ghcr.io/containify-platform/game-server:1-wine`):

| `GAME`       | Steam app | Ports                                                  |
| ------------ | --------- | ------------------------------------------------------ |
| `vrising`    | 1829350   | 9876/udp game, 9877/udp query, 25575/tcp RCON          |
| `arksa`      | 2430930   | 7777/udp game, 27020/tcp RCON                          |
| `conan`      | 443030    | 7777-7778/udp game, 27015/udp query, 25575/tcp RCON    |
| `enshrouded` | 2278520   | 15637/udp game and query                               |
| `abiotic`    | 2857200   | 7777/udp game, 27015/udp query                         |

The Wine prefix is `$DATA_DIR/wine`, made on the first start. Wine is
Debian's 10.0, 64-bit only; every server gets an Xvfb display, and a stop
sends the server a console Ctrl-C.

```sh
docker run -d -e GAME=valheim -e SERVER_PASSWORD=change-me \
  -v valheim:/data -p 2456:2456/udp ghcr.io/containify-platform/game-server:1
```

Each game's settings are listed at the top of its script in [games/](games/).

## Common settings

| Variable                | Default  | |
| ----------------------- | -------- | - |
| `AUTO_UPDATE`           | `1`      | Check Steam for a new build every `UPDATE_CHECK_MINUTES` and install it: players are warned `UPDATE_WARN_MINUTES` ahead (where the game has a way to tell them), the server is stopped gracefully, updated and started again, all inside the container. |
| `UPDATE_CHECK_MINUTES`  | `15`     | |
| `UPDATE_WARN_MINUTES`   | `5`      | |
| `STEAM_BRANCH`          | `public` (`x86-64` for gmod) | A beta branch, e.g. `staging`, with `STEAM_BRANCH_PASSWORD` if it has one. |
| `VALIDATE`              | unset    | Set to check every installed file against Steam at start (slow), e.g. to remove mods. |
| `DATA_DIR`              | `/data`  | The game installs to `$DATA_DIR/server`. |
| `STOP_TIMEOUT`          | per game (`60` by default) | Seconds a graceful stop (saving the world) may take before the server is killed, for updates and for stops without `CONTAINIFY_STOP_TIMEOUT`. |
| `CONTAINIFY_STOP_TIMEOUT` | set by Containify | The app's stop timeout: when the container is stopped, the server gets all of it but 5 seconds to save and exit. Raise the app's stop timeout for a big world. Elsewhere, match your `docker stop -t`. |

Servers must be 64-bit: Containify's microVM kernel doesn't run 32-bit
binaries (which rules out Left 4 Dead 2's srcds, for one).

The container starts as root only to hand `/data` to uid 1000, then runs as
the `steam` user.

## Adding a game

Add `games/<name>.sh`, setting `APP_ID` and defining `game_start` (runs the
server in the foreground from the install dir). Optional hooks:
`game_installed` (after each download), `game_configure` (before each start),
`game_warn <minutes>` and `game_stop <pid>`. See
[entrypoint.sh](entrypoint.sh).

## Releases

Pushes to `main` publish `:main` and `:sha-<commit>`; a tag `vX.Y.Z` publishes
`:X.Y.Z` and `:X`. Containify's templates pin an `X.Y.Z` tag.
