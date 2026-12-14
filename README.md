# infra — серверная часть (Proxmox)

Один LXC-контейнер с Docker, в нём один `docker compose`:

| Сервис     | Что делает                               | Доступ                     |
|------------|------------------------------------------|----------------------------|
| postgres   | Задачи, пользователи, статус воркера     | только внутри compose      |
| rabbitmq   | Очередь задач и результатов              | VPN: 5672, UI 15672        |
| seaweedfs  | S3-хранилище картинок (bucket `gen`)     | VPN: 8333                  |
| bot        | Telegram-бот (собирается из `../bot`)    | исходящие в Telegram       |

## 1. LXC на Proxmox

- Debian 12, 2 vCPU, 2–4 GB RAM, диск 30+ GB (картинки занимают место).
- Options → Features: включить `nesting` и `keyctl` (нужно для Docker).
- Внутри: установить Docker и плагин compose (`curl -fsSL https://get.docker.com | sh`).

## 2. VPN до ПК с видеокартой

Проще всего Tailscale: поставить в LXC и на ПК, войти одним аккаунтом.
Для Tailscale в LXC нужен `/dev/net/tun`, на хосте Proxmox в `/etc/pve/lxc/<id>.conf`:

```
lxc.cgroup2.devices.allow: c 10:200 rwm
lxc.mount.entry: /dev/net/tun dev/net/tun none bind,create=file
```

Tailscale-IP контейнера (`tailscale ip -4`) пиши в `VPN_BIND_IP` и `S3_PUBLIC_ENDPOINT`.

> Если при загрузке Docker стартует раньше VPN, привязка к IP упадёт и контейнеры
> не поднимутся. В этом случае либо добавь зависимость docker.service от tailscaled,
> либо поставь `VPN_BIND_IP=0.0.0.0` и закрой порты 5672/15672/8333 файрволом
> для всех, кроме интерфейса `tailscale0`.

## 3. Запуск

```bash
mkdir -p /opt/tg-image-bot && cd /opt/tg-image-bot
git clone <repo-infra> infra
git clone <repo-bot> bot

cd infra
cp .env.example .env && nano .env          # пароли, BOT_TOKEN, VPN IP

docker compose up -d postgres rabbitmq seaweedfs
bash scripts/rabbit-users.sh                 # пользователи bot и worker
docker compose up -d --build bot
docker compose logs -f bot
```

Обновление бота: `cd ../bot && git pull && cd ../infra && docker compose up -d --build bot`.

## Проверки

- RabbitMQ UI: `http://<VPN_BIND_IP>:15672` (логин admin из `.env`).
- После старта бота в RabbitMQ появятся очереди `gen.tasks`, `gen.results`, `gen.status`,
  `gen.heartbeat`, `gen.tasks.dlq`.
- Postgres: `docker compose exec postgres psql -U genbot genbot -c 'select state, count(*) from tasks group by 1'`.

## Бэкап

```bash
docker compose exec -T postgres pg_dump -U genbot genbot | gzip > backup_$(date +%F).sql.gz
```
