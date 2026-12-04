CREATE TABLE discover_settings (
    guild_id bigint PRIMARY KEY REFERENCES guilds (id) ON DELETE CASCADE,
    chess_channel_id bigint,
    chess_hour_utc smallint NOT NULL DEFAULT 12 CHECK (chess_hour_utc BETWEEN 0 AND 23),
    chess_last_posted date,
    freegames_channel_id bigint,
    freegames_seen_ids bigint[] NOT NULL DEFAULT '{}' CHECK (cardinality(freegames_seen_ids) <= 500)
);

