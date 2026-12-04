CREATE TABLE arcade_scores (
    guild_id bigint NOT NULL REFERENCES guilds (id) ON DELETE CASCADE,
    user_id bigint NOT NULL,
    game text NOT NULL CHECK (game IN ('pie', 'hangman', 'scramble')),
    score bigint NOT NULL DEFAULT 0 CHECK (score >= 0),
    best integer NOT NULL DEFAULT 0 CHECK (best >= 0),
    PRIMARY KEY (guild_id, game, user_id)
);

CREATE INDEX arcade_scores_game_user_idx ON arcade_scores (game, user_id);

CREATE TABLE arcade_counting (
    guild_id bigint PRIMARY KEY REFERENCES guilds (id) ON DELETE CASCADE,
    channel_id bigint,
    current bigint NOT NULL DEFAULT 0 CHECK (CURRENT >= 0),
    best bigint NOT NULL DEFAULT 0 CHECK (best >= 0),
    last_user_id bigint,
    fails bigint NOT NULL DEFAULT 0 CHECK (fails >= 0)
);

CREATE TABLE arcade_settings (
    guild_id bigint PRIMARY KEY REFERENCES guilds (id) ON DELETE CASCADE,
    pie_channel_ids bigint[] NOT NULL DEFAULT '{}' CHECK (cardinality(pie_channel_ids) <= 10),
    pie_rate smallint NOT NULL DEFAULT 5 CHECK (pie_rate BETWEEN 0 AND 100)
);

