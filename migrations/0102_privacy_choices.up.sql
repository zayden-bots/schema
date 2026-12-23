-- No row: the feature's own default. One choice per person, for every bot.
CREATE TABLE privacy_choices (
    user_id bigint NOT NULL,
    feature text NOT NULL,
    allowed boolean NOT NULL,
    changed_at timestamptz NOT NULL DEFAULT now(),
    PRIMARY KEY (user_id, feature)
);

INSERT INTO privacy_choices (user_id, feature, allowed)
SELECT
    user_id,
    'profile.jellyfin',
    TRUE
FROM
    jellyfin_users
WHERE
    streak_public;

-- An older binary still reads this column; it must not show a streak hidden since.
UPDATE
    jellyfin_users
SET
    streak_public = FALSE
WHERE
    streak_public;

