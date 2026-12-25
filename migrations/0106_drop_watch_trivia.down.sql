ALTER TABLE jellyfin_game_rounds
    ADD COLUMN choices jsonb;

-- FALSE hides every streak; 0102's down migration sets it from privacy_choices.
ALTER TABLE jellyfin_users
    ADD COLUMN streak_public boolean NOT NULL DEFAULT FALSE;

