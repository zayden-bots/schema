ALTER TABLE guild_levels
    ADD COLUMN slot text NOT NULL DEFAULT 'zayden' CHECK (slot IN ('zayden', 'maria'));

DROP INDEX guild_levels_rank_idx;

ALTER TABLE guild_levels
    ALTER COLUMN slot DROP DEFAULT,
    DROP CONSTRAINT guild_levels_pkey,
    ADD PRIMARY KEY (slot, guild_id, user_id);

CREATE INDEX guild_levels_rank_idx ON guild_levels (slot, guild_id, level DESC, xp DESC);

CREATE INDEX guild_levels_slot_user_idx ON guild_levels (slot, user_id);

CREATE TABLE level_carryover (
    slot text NOT NULL CHECK (slot IN ('zayden', 'maria')),
    user_id bigint NOT NULL REFERENCES users (id) ON DELETE CASCADE,
    total_xp bigint NOT NULL CHECK (total_xp >= 0),
    message_count bigint NOT NULL CHECK (message_count >= 0),
    PRIMARY KEY (slot, user_id)
);

-- Global XP and messages no guild row holds (levels predates guild_levels, 0017).
INSERT INTO level_carryover (slot, user_id, total_xp, message_count)
SELECT
    'zayden',
    l.user_id,
    greatest (l.total_xp - coalesce(g.total_xp, 0), 0),
    greatest (l.message_count - coalesce(g.message_count, 0), 0)
FROM
    levels l
    LEFT JOIN (
        SELECT
            user_id,
            sum(total_xp) AS total_xp,
            sum(message_count) AS message_count
        FROM
            guild_levels
        GROUP BY
            user_id) g ON g.user_id = l.user_id
WHERE
    l.total_xp > coalesce(g.total_xp, 0)
    OR l.message_count > coalesce(g.message_count, 0);

-- A purged guild must not lower anyone's global level; a deleted user takes everything.
CREATE FUNCTION guild_levels_fold ()
    RETURNS TRIGGER
    LANGUAGE plpgsql
    AS $$
BEGIN
    IF (OLD.total_xp > 0 OR OLD.message_count > 0) AND EXISTS (
    SELECT
        1
    FROM
        users u
    WHERE
        u.id = OLD.user_id) THEN
        INSERT INTO level_carryover (slot, user_id, total_xp, message_count)
            VALUES (OLD.slot, OLD.user_id, OLD.total_xp, OLD.message_count)
        ON CONFLICT (slot, user_id)
            DO UPDATE SET
                total_xp = level_carryover.total_xp + EXCLUDED.total_xp,
                message_count = level_carryover.message_count + EXCLUDED.message_count;
    END IF;
    RETURN NULL;
END
$$;

CREATE TRIGGER guild_levels_fold
    AFTER DELETE ON guild_levels
    FOR EACH ROW
    EXECUTE FUNCTION guild_levels_fold ();

-- Level L needs sum_{k<L} (3k^2 + 50k + 100) XP in total, the cumulative form of levels::level_up_xp.
CREATE FUNCTION xp_level (total bigint)
    RETURNS integer
    LANGUAGE plpgsql
    IMMUTABLE STRICT PARALLEL SAFE
    AS $$
DECLARE
    lvl integer := 0;
    remaining bigint := total;
BEGIN
    LOOP
        EXIT
        WHEN remaining < 3::bigint * lvl * lvl + 50 * lvl + 100;
        remaining := remaining - (3::bigint * lvl * lvl + 50 * lvl + 100);
        lvl := lvl + 1;
    END LOOP;
    RETURN lvl;
END
$$;

CREATE VIEW global_levels AS
SELECT
    s.slot,
    s.user_id,
    sum(s.total_xp)::bigint AS total_xp,
    sum(s.message_count)::bigint AS message_count,
    xp_level (sum(s.total_xp)::bigint) AS level
FROM (
    SELECT
        slot,
        user_id,
        total_xp,
        message_count
    FROM
        guild_levels
    UNION ALL
    SELECT
        slot,
        user_id,
        total_xp,
        message_count
    FROM
        level_carryover) s
GROUP BY
    s.slot,
    s.user_id;

