ALTER TABLE deadlock_squad_channel
    ADD COLUMN leaderboard boolean NOT NULL DEFAULT FALSE,
    ADD COLUMN leaderboard_message_id bigint;

UPDATE
    deadlock_squad_channel c
SET
    leaderboard = TRUE
FROM
    board_posts p
WHERE
    p.guild_id = c.guild_id
    AND p.channel_id = c.channel_id
    AND p.slot = 'zayden'
    AND p.kind = 'live'
    AND p.board = 'deadlock.squad'
    AND p.scope = 'server'
    AND p.period = 'all';

ALTER TABLE party_settings
    ADD COLUMN trivia_weekly_role_id bigint,
    ADD COLUMN trivia_monthly_role_id bigint;

CREATE TABLE counting_role_holders (
    channel_id bigint NOT NULL REFERENCES counting_channels (channel_id) ON DELETE CASCADE,
    role_id bigint NOT NULL,
    user_id bigint NOT NULL,
    PRIMARY KEY (channel_id, role_id, user_id)
);

CREATE TABLE counting_position_roles (
    channel_id bigint NOT NULL REFERENCES counting_channels (channel_id) ON DELETE CASCADE,
    role_id bigint NOT NULL,
    top_n smallint NOT NULL CHECK (top_n BETWEEN 1 AND 25),
    PRIMARY KEY (channel_id, role_id)
);

CREATE TABLE party_trivia_champions (
    guild_id bigint NOT NULL REFERENCES guilds (id) ON DELETE CASCADE,
    slot text NOT NULL CHECK (slot IN ('zayden', 'maria')),
    period text NOT NULL CHECK (period IN ('week', 'month')),
    period_start date NOT NULL,
    user_id bigint,
    role_id bigint,
    PRIMARY KEY (guild_id, slot, period)
);

CREATE TABLE party_trivia_tiers (
    guild_id bigint NOT NULL REFERENCES guilds (id) ON DELETE CASCADE,
    slot text NOT NULL CHECK (slot IN ('zayden', 'maria')),
    points int NOT NULL CHECK (points > 0),
    role_id bigint NOT NULL,
    PRIMARY KEY (guild_id, slot, points),
    UNIQUE (guild_id, slot, role_id)
);

SELECT
    attach_config_notify ('party_trivia_tiers');

CREATE TABLE gambling_stats (
    slot text NOT NULL CHECK (slot IN ('zayden', 'maria')),
    user_id bigint NOT NULL,
    max_cash bigint NOT NULL DEFAULT 0,
    total_cash bigint NOT NULL DEFAULT 0,
    gifts_given int NOT NULL DEFAULT 0,
    gifts_received int NOT NULL DEFAULT 0,
    higher_or_lower_score int NOT NULL DEFAULT 0,
    weekly_higher_or_lower_score int NOT NULL DEFAULT 0,
    PRIMARY KEY (slot, user_id),
    FOREIGN KEY (slot, user_id) REFERENCES gambling (slot, user_id) ON DELETE CASCADE
);

CREATE INDEX idx_gambling_stats_max_cash ON gambling_stats (max_cash DESC);

CREATE INDEX idx_gambling_stats_total_cash ON gambling_stats (total_cash DESC);

CREATE INDEX idx_gambling_stats_gifts_given ON gambling_stats (gifts_given DESC);

CREATE INDEX idx_gambling_stats_gifts_received ON gambling_stats (gifts_received DESC);

CREATE INDEX idx_gambling_stats_higher_or_lower_score ON gambling_stats (higher_or_lower_score DESC);

CREATE TABLE jellyfin_game_scores (
    slot text NOT NULL CHECK (slot IN ('zayden', 'maria')),
    guild_id bigint NOT NULL REFERENCES guilds (id) ON DELETE CASCADE,
    user_id bigint NOT NULL REFERENCES users (id) ON DELETE CASCADE,
    game text NOT NULL,
    points int NOT NULL DEFAULT 0,
    correct int NOT NULL DEFAULT 0,
    played int NOT NULL DEFAULT 0,
    last_played_at timestamptz,
    PRIMARY KEY (slot, guild_id, user_id, game)
);

CREATE INDEX jellyfin_game_scores_board_idx ON jellyfin_game_scores (slot, guild_id, game, points DESC);

CREATE TABLE arcade_scores (
    slot text NOT NULL CHECK (slot IN ('zayden', 'maria')),
    guild_id bigint NOT NULL REFERENCES guilds (id) ON DELETE CASCADE,
    user_id bigint NOT NULL,
    game text NOT NULL CHECK (game IN ('pie', 'hangman', 'scramble')),
    score bigint NOT NULL DEFAULT 0 CHECK (score >= 0),
    best integer NOT NULL DEFAULT 0 CHECK (best >= 0),
    PRIMARY KEY (slot, guild_id, game, user_id)
);

CREATE INDEX arcade_scores_slot_game_user_idx ON arcade_scores (slot, game, user_id);

INSERT INTO arcade_scores (slot, guild_id, user_id, game, score, best)
SELECT
    s.slot,
    s.guild_id,
    s.user_id,
    split_part(s.stat, '.', 2),
    coalesce(max(s.value) FILTER (WHERE split_part(s.stat, '.', 3) = ''), 0),
    coalesce(max(s.value) FILTER (WHERE split_part(s.stat, '.', 3) = 'best'), 0)
FROM
    stat_values s
    JOIN guilds g ON g.id = s.guild_id
WHERE
    s.period = 'all'
    AND s.stat LIKE 'arcade.%'
GROUP BY
    1,
    2,
    3,
    4;

INSERT INTO jellyfin_game_scores (slot, guild_id, user_id, game, points, correct, played, last_played_at)
SELECT
    s.slot,
    s.guild_id,
    s.user_id,
    split_part(s.stat, '.', 2),
    coalesce(max(s.value) FILTER (WHERE split_part(s.stat, '.', 3) = ''), 0),
    coalesce(max(s.value) FILTER (WHERE split_part(s.stat, '.', 3) = 'correct'), 0),
    coalesce(max(s.value) FILTER (WHERE split_part(s.stat, '.', 3) = 'played'), 0),
    max(s.reached_at)
FROM
    stat_values s
    JOIN guilds g ON g.id = s.guild_id
    JOIN users u ON u.id = s.user_id
WHERE
    s.period = 'all'
    AND s.stat LIKE 'jellyfin.%'
GROUP BY
    1,
    2,
    3,
    4;

INSERT INTO gambling_stats (slot, user_id, higher_or_lower_score)
SELECT
    s.slot,
    s.user_id,
    s.value
FROM
    stat_values s
    JOIN gambling g ON g.slot = s.slot
        AND g.user_id = s.user_id
WHERE
    s.stat = 'gambling.higherlower'
    AND s.period = 'all'
    AND s.guild_id = 0;

