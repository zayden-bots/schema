UPDATE
    jellyfin_users
SET
    streak_public = TRUE
FROM
    privacy_choices
WHERE
    privacy_choices.user_id = jellyfin_users.user_id
    AND privacy_choices.feature = 'profile.jellyfin'
    AND privacy_choices.allowed;

DROP TABLE privacy_choices;

