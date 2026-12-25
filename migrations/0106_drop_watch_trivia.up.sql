ALTER TABLE jellyfin_users
    DROP COLUMN streak_public;

ALTER TABLE jellyfin_game_rounds
    DROP COLUMN choices;

DELETE FROM jellyfin_game_rounds
WHERE game = 'trivia';

-- privacy_choices has a feature named 'jellyfin.trivia' too; that one is in use.
DELETE FROM stat_values
WHERE stat IN ('jellyfin.trivia', 'jellyfin.trivia.correct', 'jellyfin.trivia.played');

