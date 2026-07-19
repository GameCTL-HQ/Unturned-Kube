# Unturned-Kube

From-scratch Unturned dedicated server image for Kubernetes (GameCTL).

- **Sources:** Debian's official base and Valve's official steamcmd tarball.
- **Fleet NFS-install model:** the game (app `1110390`, anonymous) installs
  to the volume at `$DATA_DIR/.gamectl/install` on first boot; the server
  identity (world + config) lives in `Servers/$SERVER_ID` inside it.
- **Config:** `Commands.dat` is generated from env each boot while
  `GAMECTL_MANAGE_CONFIG=1`.

| Env | Default | Meaning |
| --- | --- | --- |
| `SERVER_NAME` | `GameCTL Unturned` | Browser name |
| `SERVER_ID` | `gamectl` | Server/world folder name |
| `GAME_PORT` | `27015` | UDP game port (query = port+1) |
| `MAX_PLAYERS` | `24` | Slots |
| `MAP` | `PEI` | Map (PEI, Washington, Russia, …) |
| `SERVER_PASSWORD` | *(empty)* | Join password |
| `OWNER_STEAMID` | *(empty)* | SteamID64 granted owner |
| `PERSPECTIVE` | `Both` | First/Third/Both/Vehicle |
| `PVP` | `true` | `false` = PvE |
| `EXTRA_COMMANDS` | *(empty)* | Extra Commands.dat lines |

Image: `ghcr.io/gamectl-hq/unturned-kube` (Actions-built).
Pairs with [GameCTL](https://github.com/GameCTL-HQ/GameCTL); expose with
MetalLB or [ProxyCTL](https://github.com/GameCTL-HQ/ProxyCTL).
