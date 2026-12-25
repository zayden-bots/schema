-- One row per thing a member did, kept for 90 days.
CREATE TABLE activity_log (
    -- 0 is no guild, as in stat_values
    guild_id bigint NOT NULL CHECK (guild_id >= 0),
    slot text NOT NULL CHECK (slot IN ('zayden', 'maria')),
    user_id bigint NOT NULL,
    stat text NOT NULL,
    -- Names what happened, so a retry counts nothing.
    key text NOT NULL,
    kind text NOT NULL CHECK (kind IN ('counter', 'max')),
    amount bigint NOT NULL CHECK (amount > 0),
    at timestamptz NOT NULL DEFAULT now(),
    PRIMARY KEY (guild_id, slot, user_id, stat, key)
);

CREATE INDEX activity_log_at_idx ON activity_log (at);

-- What each member did per UTC day, kept for good. Day -infinity is everything
-- from before the ledger.
CREATE TABLE activity_days (
    guild_id bigint NOT NULL CHECK (guild_id >= 0),
    slot text NOT NULL CHECK (slot IN ('zayden', 'maria')),
    stat text NOT NULL,
    day date NOT NULL,
    user_id bigint NOT NULL,
    -- 0 unless the stat is kept per channel
    channel_id bigint NOT NULL DEFAULT 0 CHECK (channel_id >= 0),
    kind text NOT NULL CHECK (kind IN ('counter', 'max')),
    value bigint NOT NULL CHECK (value > 0),
    reached_at timestamptz NOT NULL DEFAULT now(),
    PRIMARY KEY (guild_id, slot, stat, day, user_id, channel_id)
);

CREATE INDEX activity_days_channel_idx ON activity_days (channel_id)
WHERE
    channel_id <> 0;

INSERT INTO activity_days (guild_id, slot, stat, day, user_id, kind, value, reached_at)
SELECT
    guild_id,
    slot,
    stat,
    '-infinity'::date,
    user_id,
    CASE WHEN stat = 'gambling.higherlower'
        OR stat LIKE 'arcade.%.best' THEN
        'max'
    ELSE
        'counter'
    END,
    value,
    reached_at
FROM
    stat_values
WHERE
    period = 'all'
    AND value > 0
UNION ALL
SELECT
    l.guild_id,
    l.slot,
    t.stat,
    '-infinity'::date,
    l.user_id,
    'counter',
    t.value,
    l.last_xp
FROM
    guild_levels l
    CROSS JOIN LATERAL (
        VALUES ('levels.xp', l.total_xp),
            ('levels.messages', l.message_count)) AS t (stat, value)
WHERE
    t.value > 0
UNION ALL
SELECT
    0,
    g.slot,
    t.stat,
    '-infinity'::date,
    g.id,
    'counter',
    t.value,
    now()
FROM
    gold_stars g
    CROSS JOIN LATERAL (
        VALUES ('gold_star.given', g.given_stars),
            ('gold_star.received', g.received_stars)) AS t (stat, value)
WHERE
    t.value > 0;

INSERT INTO activity_days (guild_id, slot, stat, day, user_id, channel_id, kind, value, reached_at)
SELECT
    s.guild_id,
    c.slot,
    t.stat,
    '-infinity'::date,
    s.user_id,
    s.channel_id,
    'counter',
    t.value,
    COALESCE(s.last_count_at, now())
FROM
    counting_user_stats s
    JOIN counting_channels c ON c.channel_id = s.channel_id
    CROSS JOIN LATERAL (
        VALUES ('counting.counts', s.correct),
            ('counting.ranked', s.ranked)) AS t (stat, value)
WHERE
    t.value > 0;

CREATE OR REPLACE FUNCTION purge_guild_stats ()
    RETURNS TRIGGER
    LANGUAGE plpgsql
    AS $$
BEGIN
    DELETE FROM stat_values
    WHERE guild_id = OLD.id;
    DELETE FROM activity_log
    WHERE guild_id = OLD.id;
    DELETE FROM activity_days
    WHERE guild_id = OLD.id;
    RETURN NULL;
END;
$$;

-- counting_user_stats loses the channel's rows by cascade; its ledger rows go too.
CREATE FUNCTION purge_channel_activity ()
    RETURNS TRIGGER
    LANGUAGE plpgsql
    AS $$
BEGIN
    DELETE FROM activity_days
    WHERE channel_id = OLD.channel_id;
    RETURN NULL;
END;
$$;

CREATE TRIGGER counting_channels_purge_activity
    AFTER DELETE ON counting_channels
    FOR EACH ROW
    EXECUTE FUNCTION purge_channel_activity ();

