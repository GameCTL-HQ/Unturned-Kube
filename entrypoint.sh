#!/usr/bin/env bash
# GameCTL Unturned entrypoint. The game lives on the volume at
# $DATA_DIR/.gamectl/install; the server identity (world, config) lives in
# the install's Servers/$SERVER_ID — all volume-persisted. A normal boot
# never runs steamcmd; UPDATE_ON_START=true updates once. Commands.dat is
# regenerated from env each boot while GAMECTL_MANAGE_CONFIG=1.
set -euo pipefail

DATA="${DATA_DIR:-/data}"
uid="${UID:-1000}"; gid="${GID:-1000}"
server_id="${SERVER_ID:-gamectl}"
port="${GAME_PORT:-27015}"
maxplayers="${MAX_PLAYERS:-24}"
map="${MAP:-PEI}"

GAMEDIR="$DATA/.gamectl/install"
echo "gamectl: entrypoint starting (data: $DATA)"
mkdir -p "$GAMEDIR" "$DATA/.gamectl/steamhome"
chown "$uid:$gid" "$DATA" "$DATA/.gamectl" 2>/dev/null || true
# Ownership self-heal for root-dropped files (see Necesse-Kube d4b719f).
find "$DATA" -path "$DATA/.gamectl/steamhome" -prune -o ! -user "$uid" -exec chown "$uid:$gid" {} + 2>/dev/null || true

steamcmd_update() {
  for i in 1 2 3 4 5 6; do
    HOME="$DATA/.gamectl/steamhome" /opt/steamcmd/steamcmd.sh \
      +force_install_dir "$GAMEDIR" +login anonymous +app_update 1110390 validate +quit && return 0
    echo "gamectl: steamcmd attempt $i failed — clearing appcache and retrying" >&2
    rm -rf "$DATA/.gamectl/steamhome/Steam/appcache" 2>/dev/null || true
    [ "$i" -ge 4 ] && { echo "gamectl: resetting steam state" >&2; rm -rf "$DATA/.gamectl/steamhome/Steam" 2>/dev/null || true; }
    sleep 10
  done
  return 1
}

need_install=0
[ -f "$GAMEDIR/Unturned_Headless.x86_64" ] || [ -f "$GAMEDIR/ServerHelper.sh" ] || need_install=1
if [ "$need_install" = "1" ] || [ "$(echo "${UPDATE_ON_START:-false}" | tr '[:upper:]' '[:lower:]')" = "true" ]; then
  echo "gamectl: installing/updating Unturned into $GAMEDIR"
  steamcmd_update || { [ "$need_install" = "0" ] && echo "gamectl: WARN update failed, starting existing install" || { echo "ERROR: install failed" >&2; exit 1; }; }
else
  echo "gamectl: existing install found — starting without steamcmd (set UPDATE_ON_START=true to update)"
fi

# steamclient.so lookup for the headless server.
mkdir -p /home/steam/.steam/sdk64
ln -sf /opt/steamcmd/linux64/steamclient.so /home/steam/.steam/sdk64/steamclient.so
chown -R "$uid:$gid" /home/steam 2>/dev/null || true

# --- Commands.dat (GameCTL-managed; GAMECTL_MANAGE_CONFIG=0 to hand-manage) ---
SRVDIR="$GAMEDIR/Servers/$server_id/Server"
CMDS="$SRVDIR/Commands.dat"
if [ "${GAMECTL_MANAGE_CONFIG:-1}" = "1" ] || [ ! -f "$CMDS" ]; then
  mkdir -p "$SRVDIR"
  echo "gamectl: writing Commands.dat (name: ${SERVER_NAME:-GameCTL Unturned})"
  {
    echo "Name ${SERVER_NAME:-GameCTL Unturned}"
    echo "Port $port"
    echo "MaxPlayers $maxplayers"
    echo "Map $map"
    [ -n "${SERVER_PASSWORD:-}" ] && echo "Password ${SERVER_PASSWORD}"
    [ -n "${OWNER_STEAMID:-}" ] && echo "Owner ${OWNER_STEAMID}"
    [ -n "${GSLT:-}" ] && echo "GSLT ${GSLT}"
    echo "Perspective ${PERSPECTIVE:-Both}"
    [ "$(echo "${PVP:-true}" | tr '[:upper:]' '[:lower:]')" = "false" ] && echo "PvE"
    [ -n "${EXTRA_COMMANDS:-}" ] && printf '%s\n' "${EXTRA_COMMANDS}"
  } > "$CMDS"
  chown -R "$uid:$gid" "$GAMEDIR/Servers" 2>/dev/null || true
fi

echo "gamectl: starting Unturned — server '$server_id', map ${map}, ${port}/udp (${maxplayers} slots)"
cd "$GAMEDIR"
chmod +x ServerHelper.sh Unturned_Headless.x86_64 2>/dev/null || true
run=(bash ServerHelper.sh +InternetServer/"$server_id")
if [ "$(id -u)" = "0" ]; then
  exec setpriv --reuid "$uid" --regid "$gid" --clear-groups env HOME=/home/steam "${run[@]}"
else
  exec "${run[@]}"
fi
