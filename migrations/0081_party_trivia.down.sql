DROP TABLE party_trivia_champions;

DROP TABLE party_trivia_answers;

DROP TABLE party_trivia_rounds;

DROP TABLE party_trivia_sessions;

DROP TABLE party_trivia_tiers;

ALTER TABLE party_settings
    DROP COLUMN trivia_monthly_role_id,
    DROP COLUMN trivia_weekly_role_id,
    DROP COLUMN trivia_review_channel_id,
    DROP COLUMN trivia_reveal_secs;

DELETE FROM party_prompts
WHERE accepted IS NOT NULL;

ALTER TABLE party_prompts
    DROP CONSTRAINT party_prompts_accepted_check,
    DROP CONSTRAINT party_prompts_trivia_format_check,
    DROP CONSTRAINT party_prompts_trivia_check;

ALTER TABLE party_prompts
    ADD CONSTRAINT party_prompts_check CHECK ((kind = 'trivia') = (choices IS NOT NULL));

ALTER TABLE party_prompts
    DROP COLUMN accepted;

