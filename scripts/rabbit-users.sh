#!/usr/bin/env bash
# Создаёт (или обновляет) отдельных пользователей RabbitMQ для бота и воркера.
# Запускать после `docker compose up -d rabbitmq`, повторный запуск безопасен.
set -euo pipefail
cd "$(dirname "$0")/.."

set -a
# shellcheck disable=SC1091
. ./.env
set +a

rmq() { docker compose exec -T rabbitmq rabbitmqctl "$@"; }

setup_user() {
  local user="$1" pass="$2"
  if rmq list_users --silent | awk '{print $1}' | grep -qx "$user"; then
    rmq change_password "$user" "$pass"
  else
    rmq add_user "$user" "$pass"
  fi
  # configure / write / read — только объекты с префиксом gen.
  rmq set_permissions -p / "$user" '^gen\..*' '^gen\..*' '^gen\..*'
}

setup_user "$RABBITMQ_BOT_USER" "$RABBITMQ_BOT_PASSWORD"
setup_user "$RABBITMQ_WORKER_USER" "$RABBITMQ_WORKER_PASSWORD"

echo "RabbitMQ users ready: $RABBITMQ_BOT_USER, $RABBITMQ_WORKER_USER"
