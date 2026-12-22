UPDATE
    gambling_stats g
SET
    weekly_higher_or_lower_score = v.value
FROM
    stat_values v
WHERE
    v.stat = 'gambling.higherlower'
    AND v.slot = g.slot
    AND v.user_id = g.user_id
    AND v.guild_id = 0
    AND v.period = 'week'
    AND v.bucket = date_trunc('week', now() AT TIME ZONE 'UTC')::date;

DROP INDEX party_trivia_unscored_idx;

ALTER TABLE party_trivia_answers
    DROP COLUMN scored;

DROP TRIGGER guilds_purge_stats ON guilds;

DROP FUNCTION purge_guild_stats ();

DROP TABLE stat_values;

