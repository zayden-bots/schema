CREATE TABLE arcade_counting (
    guild_id bigint PRIMARY KEY REFERENCES guilds (id) ON DELETE CASCADE,
    channel_id bigint,
    current bigint NOT NULL DEFAULT 0 CHECK (CURRENT >= 0),
    best bigint NOT NULL DEFAULT 0 CHECK (best >= 0),
    last_user_id bigint,
    fails bigint NOT NULL DEFAULT 0 CHECK (fails >= 0)
);

