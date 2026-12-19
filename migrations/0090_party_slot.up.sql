ALTER TABLE party_settings
    ADD COLUMN slot text;

ALTER TABLE party_trivia_tiers
    ADD COLUMN slot text;

ALTER TABLE party_trivia_sessions
    ADD COLUMN slot text;

ALTER TABLE party_trivia_answers
    ADD COLUMN slot text;

ALTER TABLE party_trivia_champions
    ADD COLUMN slot text;

UPDATE
    party_settings t
SET
    slot = a.slot
FROM
    applications a
WHERE
    a.application_id = t.application_id;

UPDATE
    party_trivia_tiers t
SET
    slot = a.slot
FROM
    applications a
WHERE
    a.application_id = t.application_id;

UPDATE
    party_trivia_sessions t
SET
    slot = a.slot
FROM
    applications a
WHERE
    a.application_id = t.application_id;

UPDATE
    party_trivia_answers t
SET
    slot = a.slot
FROM
    applications a
WHERE
    a.application_id = t.application_id;

UPDATE
    party_trivia_champions t
SET
    slot = a.slot
FROM
    applications a
WHERE
    a.application_id = t.application_id;

-- A slot can hold rows from more than one application (an earlier serving bot).
-- Keep the serving application's rows, else the default's, as 0089 does.
CREATE FUNCTION pg_temp.party_keeper (p_guild_id bigint, p_slot text, p_apps bigint[])
    RETURNS bigint
    LANGUAGE sql
    STABLE
    AS $$
    SELECT
        a.application_id
    FROM
        applications a
    WHERE
        a.application_id = ANY (p_apps)
    ORDER BY
        (a.application_id = serving_application (p_guild_id, p_slot)) DESC NULLS LAST,
        (a.kind = 'default') DESC,
        a.application_id
    LIMIT 1
$$;

DELETE FROM party_settings t
WHERE t.application_id <> pg_temp.party_keeper (t.guild_id, t.slot, (
            SELECT
                array_agg(DISTINCT x.application_id)
            FROM party_settings x
            WHERE
                x.guild_id = t.guild_id
                AND x.slot = t.slot));

DELETE FROM party_trivia_tiers t
WHERE t.application_id <> pg_temp.party_keeper (t.guild_id, t.slot, (
            SELECT
                array_agg(DISTINCT x.application_id)
            FROM party_trivia_tiers x
            WHERE
                x.guild_id = t.guild_id
                AND x.slot = t.slot));

DELETE FROM party_trivia_champions t
WHERE t.application_id <> pg_temp.party_keeper (t.guild_id, t.slot, (
            SELECT
                array_agg(DISTINCT x.application_id)
            FROM party_trivia_champions x
            WHERE
                x.guild_id = t.guild_id
                AND x.slot = t.slot));

DROP FUNCTION pg_temp.party_keeper (bigint, text, bigint[]);

ALTER TABLE party_settings
    ALTER COLUMN slot SET NOT NULL,
    ADD CONSTRAINT party_settings_slot_check CHECK (slot IN ('zayden', 'maria')),
    DROP CONSTRAINT party_settings_pkey,
    ADD PRIMARY KEY (guild_id, slot),
    DROP COLUMN application_id;

ALTER TABLE party_trivia_tiers
    ALTER COLUMN slot SET NOT NULL,
    ADD CONSTRAINT party_trivia_tiers_slot_check CHECK (slot IN ('zayden', 'maria')),
    DROP CONSTRAINT party_trivia_tiers_pkey,
    DROP CONSTRAINT party_trivia_tiers_guild_id_application_id_role_id_key,
    ADD PRIMARY KEY (guild_id, slot, points),
    ADD CONSTRAINT party_trivia_tiers_guild_id_slot_role_id_key UNIQUE (guild_id, slot, role_id),
    DROP COLUMN application_id;

ALTER TABLE party_trivia_champions
    ALTER COLUMN slot SET NOT NULL,
    ADD CONSTRAINT party_trivia_champions_slot_check CHECK (slot IN ('zayden', 'maria')),
    DROP CONSTRAINT party_trivia_champions_pkey,
    ADD PRIMARY KEY (guild_id, slot, period),
    DROP COLUMN application_id;

DROP INDEX party_trivia_answers_score_idx;

ALTER TABLE party_trivia_answers
    ALTER COLUMN slot SET NOT NULL,
    ADD CONSTRAINT party_trivia_answers_slot_check CHECK (slot IN ('zayden', 'maria')),
    DROP COLUMN application_id;

CREATE INDEX party_trivia_answers_score_idx ON party_trivia_answers (guild_id, slot, graded_at)
WHERE
    verdict = 'correct';

ALTER TABLE party_trivia_sessions
    ALTER COLUMN slot SET NOT NULL,
    ADD CONSTRAINT party_trivia_sessions_slot_check CHECK (slot IN ('zayden', 'maria'));

