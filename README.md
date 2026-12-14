# infra — server side (Proxmox)

One LXC container with Docker, running one `docker compose`:

| Service    | Purpose                                  | Access                          |
|------------|------------------------------------------|---------------------------------|
| postgres   | Tasks, users, worker status              | inside compose only             |
| rabbitmq   | Task and result queues                   | `VPN_BIND_IP`: 5672, UI 15672   |
| seaweedfs  | S3 image storage (bucket `gen`)          | `VPN_BIND_IP`: 8333             |
| bot        | Telegram bot (built from `../bot`)       | outbound to Telegram            |
| panel      | Admin panel (built from `../panel`)      | `VPN_BIND_IP`: 8080             |

## 1. LXC on Proxmox

- Debian 12 standard, 2 vCPU, 4 GB RAM, 40 GB disk.
- Options -> Features: enable `nesting` and `keyctl`.
- Install Docker and git: `apt update && apt install -y curl git && curl -fsSL https://get.docker.com | sh`

If `docker run hello-world` fails with
`open sysctl net.ipv4.ip_unprivileged_port_start: permission denied`,
add these two lines on the Proxmox host to `/etc/pve/lxc/<id>.conf` and restart the container:

```
lxc.apparmor.profile: unconfined
lxc.mount.entry: /dev/null sys/module/apparmor/parameters/enabled none bind 0 0
```

## 2. Start

```bash
mkdir -p /opt/tg && cd /opt/tg
git clone https://<user>@github.com/<user>/infra.git infra
git clone https://<user>@github.com/<user>/bot.git bot      # folder name must be "bot"
git clone https://<user>@github.com/<user>/panel.git panel  # folder name must be "panel"

cd infra
cp .env.example .env && nano .env     # IP (hostname -I), passwords, BOT_TOKEN, ADMIN_IDS, PANEL_PASSWORD

BUILDX_BAKE_ENTITLEMENTS_FS=0 docker compose up -d --build
bash scripts/rabbit-users.sh          # creates RabbitMQ users "bot" and "worker"
docker compose restart bot
docker compose ps
docker compose logs --tail 50 bot
```

`BUILDX_BAKE_ENTITLEMENTS_FS=0` is needed because compose builds the bot and the panel from the
neighbouring folders `../bot` and `../panel`, and newer buildx asks for permission to read them.

Update the bot:

```bash
cd /opt/tg/bot && git pull
cd /opt/tg/infra && BUILDX_BAKE_ENTITLEMENTS_FS=0 docker compose up -d --build bot
```

Update the panel:

```bash
cd /opt/tg/panel && git pull
cd /opt/tg/infra && BUILDX_BAKE_ENTITLEMENTS_FS=0 docker compose up -d --build panel
```

Admin panel: `http://<VPN_BIND_IP>:8080`, login `admin` / `PANEL_PASSWORD`.

## 3. VPN (later)

For now everything runs inside the home LAN: `VPN_BIND_IP` is the container's LAN IP.
To reach the server from outside, set up Tailscale/WireGuard and put the VPN IP into
`VPN_BIND_IP` and `S3_PUBLIC_ENDPOINT`.

> If Docker starts before the VPN at boot, binding to the VPN IP fails and containers won't start.
> Either make docker.service depend on the VPN service, or set `VPN_BIND_IP=0.0.0.0`
> and firewall ports 5672/15672/8333 for everything except the VPN interface.

## Checks

- Admin panel: `http://<VPN_BIND_IP>:8080`.
- RabbitMQ UI: `http://<VPN_BIND_IP>:15672` (admin login from `.env`).
- Once the bot is up, RabbitMQ has queues `gen.tasks`, `gen.results`, `gen.status`,
  `gen.heartbeat`, `gen.tasks.dlq`.
- Postgres: `docker compose exec postgres psql -U genbot genbot -c 'select state, count(*) from tasks group by 1'`

## Backup

```bash
docker compose exec -T postgres pg_dump -U genbot genbot | gzip > backup_$(date +%F).sql.gz
```
