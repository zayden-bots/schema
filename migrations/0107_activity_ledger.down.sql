DROP TRIGGER counting_channels_purge_activity ON counting_channels;

DROP FUNCTION purge_channel_activity ();

CREATE OR REPLACE FUNCTION purge_guild_stats ()
    RETURNS TRIGGER
    LANGUAGE plpgsql
    AS $$
BEGIN
    DELETE FROM stat_values
    WHERE guild_id = OLD.id;
    RETURN NULL;
END;
$$;

DROP TABLE activity_days;

DROP TABLE activity_log;

