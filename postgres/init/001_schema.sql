-- Выполняется один раз при первом старте пустого Postgres.
-- Пишет в эти таблицы только бот (единственный писатель), панель — только читает.

CREATE TABLE IF NOT EXISTS users (
    id            BIGINT PRIMARY KEY,              -- Telegram user id
    username      TEXT,
    first_name    TEXT,
    is_banned     BOOLEAN     NOT NULL DEFAULT false,
    created_at    TIMESTAMPTZ NOT NULL DEFAULT now(),
    last_seen_at  TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS tasks (
    id                 UUID PRIMARY KEY,
    user_id            BIGINT      NOT NULL REFERENCES users(id),
    chat_id            BIGINT      NOT NULL,
    status_message_id  BIGINT,
    prompt             TEXT        NOT NULL,
    negative_prompt    TEXT,
    params             JSONB       NOT NULL DEFAULT '{}'::jsonb,  -- width, height, steps, cfg, seed, workflow...
    state              TEXT        NOT NULL,   -- QUEUED | PROCESSING | DONE | FAILED | BLOCKED
    attempt            INT         NOT NULL DEFAULT 0,
    error_code         TEXT,
    error_message      TEXT,
    object_key         TEXT,
    width              INT,
    height             INT,
    gen_time_sec       REAL,
    nsfw_score         REAL,
    created_at         TIMESTAMPTZ NOT NULL DEFAULT now(),
    started_at         TIMESTAMPTZ,
    finished_at        TIMESTAMPTZ,
    updated_at         TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS tasks_state_idx      ON tasks (state);
CREATE INDEX IF NOT EXISTS tasks_created_at_idx ON tasks (created_at);
CREATE INDEX IF NOT EXISTS tasks_user_id_idx    ON tasks (user_id);

-- Промпты, отклонённые цензурой на входе (для ручного разбора в панели)
CREATE TABLE IF NOT EXISTS prompt_rejections (
    id          BIGSERIAL PRIMARY KEY,
    user_id     BIGINT      NOT NULL,
    prompt      TEXT        NOT NULL,
    reason      TEXT        NOT NULL,
    created_at  TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS prompt_rejections_created_at_idx ON prompt_rejections (created_at);

-- Последний heartbeat каждого воркера
CREATE TABLE IF NOT EXISTS worker_status (
    worker_id     TEXT PRIMARY KEY,
    last_seen     TIMESTAMPTZ NOT NULL,
    paused        BOOLEAN     NOT NULL DEFAULT false,
    comfy_ok      BOOLEAN     NOT NULL DEFAULT true,
    current_task  UUID,
    info          JSONB       NOT NULL DEFAULT '{}'::jsonb
);
