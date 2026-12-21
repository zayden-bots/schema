CREATE TABLE levels (
    user_id bigint PRIMARY KEY REFERENCES users (id) ON DELETE CASCADE,
    total_xp int NOT NULL DEFAULT 0,
    last_xp timestamptz NOT NULL DEFAULT '1970-01-01 00:00:00+00',
    xp int NOT NULL DEFAULT 0,
    level int NOT NULL DEFAULT 0,
    message_count int NOT NULL DEFAULT 0
);

CREATE TABLE guild_app_modules (
    guild_id bigint NOT NULL REFERENCES guilds (id) ON DELETE CASCADE,
    application_id bigint NOT NULL,
    module text NOT NULL,
    enabled boolean NOT NULL,
    PRIMARY KEY (guild_id, application_id, module)
);

