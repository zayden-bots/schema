-- Parents first, the order the score writers lock in.
LOCK TABLE guilds,
users,
arcade_scores,
jellyfin_game_scores,
gambling_stats IN ACCESS EXCLUSIVE MODE;

-- A binary from before 0097 that ran beside a newer one wrote only the old tables.
INSERT INTO stat_values AS v (stat, slot, guild_id, user_id, period, bucket, value)
SELECT
    o.stat,
    o.slot,
    o.guild_id,
    o.user_id,
    'all',
    '-infinity'::date,
    o.value
FROM (
    SELECT
        'arcade.' || game AS stat,
        slot,
        guild_id,
        user_id,
        score AS value
    FROM
        arcade_scores
    UNION ALL
    SELECT
        'arcade.' || game || '.best',
        slot,
        guild_id,
        user_id,
        best
    FROM
        arcade_scores
    UNION ALL
    SELECT
        'jellyfin.' || game,
        slot,
        guild_id,
        user_id,
        points
    FROM
        jellyfin_game_scores
    UNION ALL
    SELECT
        'jellyfin.' || game || '.correct',
        slot,
        guild_id,
        user_id,
        correct
    FROM
        jellyfin_game_scores
    UNION ALL
    SELECT
        'jellyfin.' || game || '.played',
        slot,
        guild_id,
        user_id,
        played
    FROM
        jellyfin_game_scores
    UNION ALL
    SELECT
        'gambling.higherlower',
        slot,
        0,
        user_id,
        higher_or_lower_score
    FROM
        gambling_stats) o
WHERE
    o.value > 0
ON CONFLICT (stat,
    slot,
    period,
    bucket,
    guild_id,
    user_id)
    DO UPDATE SET
        value = EXCLUDED.value,
        reached_at = EXCLUDED.reached_at
    WHERE
        v.value < EXCLUDED.value;

DROP TABLE arcade_scores, jellyfin_game_scores, gambling_stats, party_trivia_tiers, party_trivia_champions, counting_position_roles, counting_role_holders;

ALTER TABLE party_settings
    DROP COLUMN trivia_weekly_role_id,
    DROP COLUMN trivia_monthly_role_id;

ALTER TABLE deadlock_squad_channel
    DROP COLUMN leaderboard,
    DROP COLUMN leaderboard_message_id;

