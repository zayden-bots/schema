CREATE TABLE moderation_settings (
    guild_id bigint PRIMARY KEY REFERENCES guilds (id) ON DELETE CASCADE,
    reset_lifted_bans boolean NOT NULL DEFAULT FALSE,
    updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE OR REPLACE TRIGGER moderation_settings_notify
    AFTER INSERT OR UPDATE OR DELETE ON moderation_settings
    FOR EACH ROW
    EXECUTE FUNCTION notify_config_changed ();

-- The last time staff lifted a member's ban. `points` replace every infraction from
-- before it, and drop by 1 a day until the next infraction.
CREATE TABLE lifted_bans (
    guild_id bigint NOT NULL REFERENCES guilds (id) ON DELETE CASCADE,
    user_id bigint NOT NULL REFERENCES users (id) ON DELETE CASCADE,
    lifted_at timestamptz NOT NULL,
    points integer NOT NULL CHECK (points >= 0),
    PRIMARY KEY (guild_id, user_id)
);

