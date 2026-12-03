CREATE TABLE party_settings (
    guild_id bigint NOT NULL REFERENCES guilds (id) ON DELETE CASCADE,
    application_id bigint NOT NULL,
    disabled_kinds text[] NOT NULL DEFAULT '{}',
    qotd_channel_id bigint,
    qotd_hour_utc smallint CHECK (qotd_hour_utc BETWEEN 0 AND 23),
    qotd_last_posted date,
    PRIMARY KEY (guild_id, application_id)
);

