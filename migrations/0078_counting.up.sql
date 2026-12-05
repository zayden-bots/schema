CREATE TABLE counting_channels (
    channel_id bigint PRIMARY KEY,
    guild_id bigint NOT NULL REFERENCES guilds (id) ON DELETE CASCADE,
    enabled boolean NOT NULL DEFAULT TRUE,
    system text NOT NULL DEFAULT 'decimal' CHECK (SYSTEM IN ('decimal', 'binary', 'octal', 'hex', 'base36', 'roman', 'letters', 'words')),
    sequence text
        NOT NULL DEFAULT 'step' CHECK (SEQUENCE IN
            ('step', 'primes', 'squares', 'triangular', 'fibonacci')),
            start bigint NOT NULL DEFAULT 1,
            step bigint NOT NULL DEFAULT 1 CHECK (step <> 0),
            idx bigint NOT NULL DEFAULT 0 CHECK (idx >= 0),
            current bigint NOT NULL DEFAULT 0,
            best bigint NOT NULL DEFAULT 0 CHECK (best >= 0),
            best_at timestamptz,
            fails bigint NOT NULL DEFAULT 0 CHECK (fails >= 0),
            recent_user_ids bigint[] NOT NULL DEFAULT '{}' CHECK (cardinality(recent_user_ids) <= 10),
            last_message_id bigint,
            run_started_at timestamptz NOT NULL DEFAULT now(),
            consecutive smallint NOT NULL DEFAULT 1 CHECK (consecutive BETWEEN 0 AND 10),
            talking boolean NOT NULL DEFAULT FALSE,
            ignore_bots boolean NOT NULL DEFAULT TRUE,
            math boolean NOT NULL DEFAULT TRUE,
            delete_wrong boolean NOT NULL DEFAULT FALSE,
            cooldown_secs integer NOT NULL DEFAULT 0 CHECK (cooldown_secs BETWEEN 0 AND 86400),
            fail_action text NOT NULL DEFAULT 'reset' CHECK (fail_action IN ('reset', 'checkpoint')),
            checkpoint_every bigint NOT NULL DEFAULT 0 CHECK (checkpoint_every >= 0),
            checkpoint_idx bigint NOT NULL DEFAULT 0 CHECK (checkpoint_idx >= 0),
            bypass_role_ids bigint[] NOT NULL DEFAULT '{}' CHECK (cardinality(bypass_role_ids) <= 25),
            fail_role_id bigint,
            fail_role_secs integer NOT NULL DEFAULT 0 CHECK (fail_role_secs BETWEEN 0 AND 2592000),
            created_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX counting_channels_guild_idx ON counting_channels (guild_id);

CREATE TABLE counting_user_stats (
    channel_id bigint NOT NULL REFERENCES counting_channels (channel_id) ON DELETE CASCADE,
    user_id bigint NOT NULL,
    guild_id bigint NOT NULL,
    correct bigint NOT NULL DEFAULT 0 CHECK (correct >= 0),
    wrong bigint NOT NULL DEFAULT 0 CHECK (wrong >= 0),
    saves_used bigint NOT NULL DEFAULT 0 CHECK (saves_used >= 0),
    streak bigint NOT NULL DEFAULT 0 CHECK (streak >= 0),
    best_streak bigint NOT NULL DEFAULT 0 CHECK (best_streak >= 0),
    last_count_at timestamptz,
    last_guild_save_at timestamptz,
    PRIMARY KEY (channel_id, user_id)
);

CREATE INDEX counting_user_stats_guild_user_idx ON counting_user_stats (guild_id, user_id);

CREATE TABLE counting_monthly (
    channel_id bigint NOT NULL REFERENCES counting_channels (channel_id) ON DELETE CASCADE,
    month date NOT NULL CHECK (EXTRACT(DAY FROM month) = 1),
    user_id bigint NOT NULL,
    guild_id bigint NOT NULL,
    correct bigint NOT NULL DEFAULT 0 CHECK (correct >= 0),
    PRIMARY KEY (channel_id, month, user_id)
);

CREATE INDEX counting_monthly_guild_month_idx ON counting_monthly (guild_id, month);

CREATE TABLE counting_runs (
    id bigserial PRIMARY KEY,
    channel_id bigint NOT NULL REFERENCES counting_channels (channel_id) ON DELETE CASCADE,
    guild_id bigint NOT NULL,
    started_at timestamptz NOT NULL,
    ended_at timestamptz NOT NULL DEFAULT now(),
    reached bigint NOT NULL CHECK (reached >= 0),
    last_value bigint NOT NULL,
    ruined_by bigint,
    reason text NOT NULL CHECK (reason IN ('wrong_number', 'double_count', 'admin_reset', 'migrated'))
);

CREATE INDEX counting_runs_channel_reached_idx ON counting_runs (channel_id, reached DESC);

CREATE INDEX counting_runs_guild_ended_idx ON counting_runs (guild_id, ended_at);

CREATE TABLE counting_user_saves (
    user_id bigint PRIMARY KEY,
    quarters integer NOT NULL DEFAULT 0 CHECK (quarters BETWEEN 0 AND 12),
    last_earned date
);

CREATE TABLE counting_guild_saves (
    guild_id bigint PRIMARY KEY REFERENCES guilds (id) ON DELETE CASCADE,
    cap smallint NOT NULL DEFAULT 2 CHECK (cap BETWEEN 1 AND 5),
    quarters integer NOT NULL DEFAULT 0 CHECK (quarters >= 0 AND quarters <= cap * 4),
    refilled_at timestamptz
);

INSERT INTO counting_channels (channel_id, guild_id, idx, current, best, best_at, fails, recent_user_ids)
SELECT
    channel_id,
    guild_id,
    CURRENT,
    CURRENT,
    best,
    CASE WHEN best > 0
        AND best = CURRENT THEN
        now()
    END,
    fails,
    CASE WHEN last_user_id IS NULL THEN
        '{}'::bigint[]
    ELSE
        ARRAY[last_user_id]
    END
FROM
    arcade_counting
WHERE
    channel_id IS NOT NULL
ON CONFLICT (channel_id)
    DO NOTHING;

INSERT INTO counting_runs (channel_id, guild_id, started_at, ended_at, reached, last_value, reason)
SELECT
    channel_id,
    guild_id,
    now(),
    now(),
    best,
    best,
    'migrated'
FROM
    arcade_counting
WHERE
    channel_id IS NOT NULL
    AND best > CURRENT;

INSERT INTO guild_app_modules (guild_id, application_id, module, enabled)
SELECT
    guild_id,
    application_id,
    'counting',
    enabled
FROM
    guild_app_modules
WHERE
    module = 'arcade'
ON CONFLICT (guild_id,
    application_id,
    module)
    DO NOTHING;

