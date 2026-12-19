ALTER TABLE party_trivia_sessions
    DROP CONSTRAINT party_trivia_sessions_slot_check,
    DROP COLUMN slot;

DROP INDEX party_trivia_answers_score_idx;

ALTER TABLE party_trivia_answers
    ADD COLUMN application_id bigint;

UPDATE
    party_trivia_answers t
SET
    application_id = s.application_id
FROM
    party_trivia_rounds r
    JOIN party_trivia_sessions s ON s.id = r.session_id
WHERE
    r.id = t.round_id;

ALTER TABLE party_trivia_answers
    ALTER COLUMN application_id SET NOT NULL,
    DROP CONSTRAINT party_trivia_answers_slot_check,
    DROP COLUMN slot;

CREATE INDEX party_trivia_answers_score_idx ON party_trivia_answers (guild_id, application_id, graded_at)
WHERE
    verdict = 'correct';

ALTER TABLE party_trivia_champions
    ADD COLUMN application_id bigint;

UPDATE
    party_trivia_champions t
SET
    application_id = a.application_id
FROM
    applications a
WHERE
    a.slot = t.slot
    AND a.kind = 'default';

ALTER TABLE party_trivia_champions
    ALTER COLUMN application_id SET NOT NULL,
    DROP CONSTRAINT party_trivia_champions_pkey,
    ADD PRIMARY KEY (guild_id, application_id, period),
    DROP CONSTRAINT party_trivia_champions_slot_check,
    DROP COLUMN slot;

ALTER TABLE party_trivia_tiers
    ADD COLUMN application_id bigint;

UPDATE
    party_trivia_tiers t
SET
    application_id = a.application_id
FROM
    applications a
WHERE
    a.slot = t.slot
    AND a.kind = 'default';

ALTER TABLE party_trivia_tiers
    ALTER COLUMN application_id SET NOT NULL,
    DROP CONSTRAINT party_trivia_tiers_pkey,
    DROP CONSTRAINT party_trivia_tiers_guild_id_slot_role_id_key,
    ADD PRIMARY KEY (guild_id, application_id, points),
    ADD CONSTRAINT party_trivia_tiers_guild_id_application_id_role_id_key UNIQUE (guild_id, application_id, role_id),
    DROP CONSTRAINT party_trivia_tiers_slot_check,
    DROP COLUMN slot;

ALTER TABLE party_settings
    ADD COLUMN application_id bigint;

UPDATE
    party_settings t
SET
    application_id = a.application_id
FROM
    applications a
WHERE
    a.slot = t.slot
    AND a.kind = 'default';

ALTER TABLE party_settings
    ALTER COLUMN application_id SET NOT NULL,
    DROP CONSTRAINT party_settings_pkey,
    ADD PRIMARY KEY (guild_id, application_id),
    DROP CONSTRAINT party_settings_slot_check,
    DROP COLUMN slot;

