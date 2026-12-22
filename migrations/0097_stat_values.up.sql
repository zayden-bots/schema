CREATE TABLE stat_values (
    stat text NOT NULL,
    slot text NOT NULL CHECK (slot IN ('zayden', 'maria')),
    -- 0 is no guild: DMs, and stats kept once per slot
    guild_id bigint NOT NULL CHECK (guild_id >= 0),
    user_id bigint NOT NULL,
    period text NOT NULL CHECK (period IN ('all', 'week', 'month')),
    bucket date NOT NULL,
    value bigint NOT NULL,
    reached_at timestamptz NOT NULL DEFAULT now(),
    PRIMARY KEY (stat, slot, period, bucket, guild_id, user_id),
    CHECK ((period = 'all') = (bucket = '-infinity'))
);

CREATE INDEX stat_values_rank_idx ON stat_values (guild_id, stat, slot, period, bucket, value DESC, reached_at, user_id);

-- guild_id 0 rules out a foreign key.
CREATE FUNCTION purge_guild_stats ()
    RETURNS TRIGGER
    LANGUAGE plpgsql
    AS $$
BEGIN
    DELETE FROM stat_values
    WHERE guild_id = OLD.id;
    RETURN NULL;
END;
$$;

CREATE TRIGGER guilds_purge_stats
    AFTER DELETE ON guilds
    FOR EACH ROW
    EXECUTE FUNCTION purge_guild_stats ();

ALTER TABLE party_trivia_answers
    ADD COLUMN scored boolean NOT NULL DEFAULT FALSE;

UPDATE
    party_trivia_answers a
SET
    scored = TRUE
FROM
    party_trivia_rounds r
WHERE
    r.id = a.round_id
    AND r.revealed_at IS NOT NULL
    AND a.verdict = 'correct';

CREATE INDEX party_trivia_unscored_idx ON party_trivia_answers (round_id)
WHERE
    verdict = 'correct' AND NOT scored;

INSERT INTO stat_values (stat, slot, guild_id, user_id, period, bucket, value)
SELECT
    'arcade.' || game,
    slot,
    guild_id,
    user_id,
    'all',
    '-infinity'::date,
    score
FROM
    arcade_scores
WHERE
    score > 0
UNION ALL
SELECT
    'arcade.' || game || '.best',
    slot,
    guild_id,
    user_id,
    'all',
    '-infinity'::date,
    best
FROM
    arcade_scores
WHERE
    best > 0
UNION ALL
SELECT
    'jellyfin.' || game,
    slot,
    guild_id,
    user_id,
    'all',
    '-infinity'::date,
    points
FROM
    jellyfin_game_scores
WHERE
    points > 0
UNION ALL
SELECT
    'jellyfin.' || game || '.correct',
    slot,
    guild_id,
    user_id,
    'all',
    '-infinity'::date,
    correct
FROM
    jellyfin_game_scores
WHERE
    correct > 0
UNION ALL
SELECT
    'jellyfin.' || game || '.played',
    slot,
    guild_id,
    user_id,
    'all',
    '-infinity'::date,
    played
FROM
    jellyfin_game_scores
WHERE
    played > 0
UNION ALL
SELECT
    'gambling.higherlower',
    slot,
    0,
    user_id,
    'all',
    '-infinity'::date,
    higher_or_lower_score
FROM
    gambling_stats
WHERE
    higher_or_lower_score > 0
UNION ALL
SELECT
    'gambling.higherlower',
    slot,
    0,
    user_id,
    'week',
    date_trunc('week', now() AT TIME ZONE 'UTC')::date,
    weekly_higher_or_lower_score
FROM
    gambling_stats
WHERE
    weekly_higher_or_lower_score > 0;

-- An older binary still running on Friday must not pay these scores a second time.
UPDATE
    gambling_stats
SET
    weekly_higher_or_lower_score = 0
WHERE
    weekly_higher_or_lower_score > 0;

INSERT INTO stat_values (stat, slot, guild_id, user_id, period, bucket, value, reached_at)
SELECT
    'party.trivia',
    a.slot,
    a.guild_id,
    a.user_id,
    p.period,
    p.bucket,
    count(*),
    max(a.graded_at)
FROM
    party_trivia_answers a
    CROSS JOIN LATERAL (
        VALUES ('all', '-infinity'::date),
            ('week', date_trunc('week', a.graded_at AT TIME ZONE 'UTC')::date),
            ('month', date_trunc('month', a.graded_at AT TIME ZONE 'UTC')::date)) AS p (period, bucket)
WHERE
    a.scored
GROUP BY
    a.slot,
    a.guild_id,
    a.user_id,
    p.period,
    p.bucket;

