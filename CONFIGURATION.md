# Configuration

Edit `BepInEx/config/net.kromarec.patch.cfg` as BepInEx INI with unquoted values. Restart after editing. [Example config](config/net.kromarec.patch.cfg).

| Key | Example | Meaning |
| --- | --- | --- |
| `General.Enabled` | `true` | Enables KromaRec hooks for this game process. |
| `General.Debug` | `false` | Logs directory validation and sanitized status categories. |
| `Backend.BaseUrl` | `https://ns.rec.test` | HTTPS discovery by default. For isolated tests select http://ns.rec.test:8080 and follow the hosts instructions in ../README.md. Discovery advertises the individual service URLs. |
| `Backend.MatchUrl` | empty | Optional. Leave empty to read Matchmaking from the validated service directory. A configured value must match the advertised origin including port. |
| `Photon.NameServerHost` | `192.168.1.219` | Luxon NameServer DNS name or IPv4 address. Use the address reachable from this Windows machine. |
| `Photon.NameServerPort` | `5058` | UDP port. |
| `Photon.Region` | `eu` | Lowercase region matching both KromaRec and Luxon. |
| `Photon.RealtimeAppId` | `7a6eafd9-8a49-47bd-98da-c743525a3e72` | The same lowercase Realtime UUID as `KROMAREC_PHOTON_REALTIME_APP_ID`. |
| `Analytics.DisableTelemetry` | `true` | Requests Unity Analytics and Performance Reporting opt-outs. Native Unity telemetry may still run. |

For 0.10.6, put a trusted HTTPS reverse proxy in front of the loopback Rust listener. Configure DNS and trusted certificates for discovery and every advertised service name. Preserve Host and WebSocket upgrades. Keep the gate private. Chat and Voice retain their game-provided settings. JWT signing keys stay on the server.
