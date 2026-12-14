#!/usr/bin/env bash
# Creates (or updates) separate RabbitMQ users for the bot and the worker.
# Run after `docker compose up -d rabbitmq`. Safe to run again.
#
# .env is NOT sourced as a bash script: values with spaces or commas
# (e.g. GEN_NEGATIVE) would break it. Only the needed keys are read.
set -euo pipefail
cd "$(dirname "$0")/.."

env_get() {
  # Prints the value of KEY from .env, without surrounding quotes.
  local key="$1" line
  line=$(grep -E "^${key}=" .env | tail -n 1 || true)
  if [ -z "$line" ]; then
    echo "ERROR: ${key} is not set in .env" >&2
    exit 1
  fi
  line="${line#*=}"
  line="${line%$'\r'}"
  line="${line#\"}"; line="${line%\"}"
  line="${line#\'}"; line="${line%\'}"
  printf '%s' "$line"
}

BOT_USER=$(env_get RABBITMQ_BOT_USER)
BOT_PASS=$(env_get RABBITMQ_BOT_PASSWORD)
WORKER_USER=$(env_get RABBITMQ_WORKER_USER)
WORKER_PASS=$(env_get RABBITMQ_WORKER_PASSWORD)

rmq() { docker compose exec -T rabbitmq rabbitmqctl "$@"; }

setup_user() {
  local user="$1" pass="$2"
  if rmq list_users --silent | awk '{print $1}' | grep -qx "$user"; then
    rmq change_password "$user" "$pass"
  else
    rmq add_user "$user" "$pass"
  fi
  # configure / write / read: only objects prefixed with "gen."
  rmq set_permissions -p / "$user" '^gen\..*' '^gen\..*' '^gen\..*'
}

setup_user "$BOT_USER" "$BOT_PASS"
setup_user "$WORKER_USER" "$WORKER_PASS"

echo "RabbitMQ users ready: $BOT_USER, $WORKER_USER"
