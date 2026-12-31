CREATE TABLE logging_settings (
    guild_id bigint PRIMARY KEY REFERENCES guilds (id) ON DELETE CASCADE,
    skip_bots boolean NOT NULL DEFAULT FALSE,
    updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE OR REPLACE TRIGGER logging_settings_notify
    AFTER INSERT OR UPDATE OR DELETE ON logging_settings
    FOR EACH ROW
    EXECUTE FUNCTION notify_config_changed ();

