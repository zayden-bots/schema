ALTER TABLE party_prompts
    ADD COLUMN accepted text[];

ALTER TABLE party_prompts
    DROP CONSTRAINT party_prompts_check;

ALTER TABLE party_prompts
    ADD CONSTRAINT party_prompts_trivia_check CHECK ((kind = 'trivia') = (choices IS NOT NULL OR accepted IS NOT NULL)),
    ADD CONSTRAINT party_prompts_trivia_format_check CHECK (choices IS NULL OR accepted IS NULL),
    ADD CONSTRAINT party_prompts_accepted_check CHECK (accepted IS NULL OR cardinality(accepted) BETWEEN 1 AND 10);

ALTER TABLE party_settings
    ADD COLUMN trivia_reveal_secs int NOT NULL DEFAULT 30 CHECK (trivia_reveal_secs BETWEEN 10 AND 604800),
    ADD COLUMN trivia_review_channel_id bigint,
    ADD COLUMN trivia_weekly_role_id bigint,
    ADD COLUMN trivia_monthly_role_id bigint;

CREATE TABLE party_trivia_tiers (
    guild_id bigint NOT NULL REFERENCES guilds (id) ON DELETE CASCADE,
    application_id bigint NOT NULL,
    points int NOT NULL CHECK (points > 0),
    role_id bigint NOT NULL,
    PRIMARY KEY (guild_id, application_id, points),
    UNIQUE (guild_id, application_id, role_id)
);

SELECT
    attach_config_notify ('party_trivia_tiers');

CREATE TABLE party_trivia_sessions (
    id bigserial PRIMARY KEY,
    guild_id bigint NOT NULL REFERENCES guilds (id) ON DELETE CASCADE,
    application_id bigint NOT NULL,
    channel_id bigint NOT NULL,
    host_id bigint NOT NULL,
    reveal_secs int NOT NULL CHECK (reveal_secs BETWEEN 10 AND 604800),
    created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE party_trivia_rounds (
    id bigserial PRIMARY KEY,
    session_id bigint NOT NULL REFERENCES party_trivia_sessions (id) ON DELETE CASCADE,
    round_no int NOT NULL CHECK (round_no > 0),
    prompt_id bigint REFERENCES party_prompts (id) ON DELETE SET NULL,
    body text NOT NULL CHECK (char_length(body) BETWEEN 1 AND 500),
    choices text[],
    answer smallint,
    accepted text[],
    message_id bigint,
    deadline timestamptz NOT NULL,
    revealed_at timestamptz,
    UNIQUE (session_id, round_no),
    CHECK ((choices IS NULL) <> (accepted IS NULL)),
    CHECK ((choices IS NULL) = (answer IS NULL)),
    CHECK (choices IS NULL OR (cardinality(choices) BETWEEN 2 AND 4 AND answer >= 0 AND answer < cardinality(choices))),
    CHECK (accepted IS NULL OR cardinality(accepted) BETWEEN 1 AND 10)
);

CREATE TABLE party_trivia_answers (
    round_id bigint NOT NULL REFERENCES party_trivia_rounds (id) ON DELETE CASCADE,
    guild_id bigint NOT NULL REFERENCES guilds (id) ON DELETE CASCADE,
    application_id bigint NOT NULL,
    user_id bigint NOT NULL,
    ranked boolean NOT NULL,
    choice smallint,
    text text CHECK (char_length(text) BETWEEN 1 AND 100),
    verdict text NOT NULL DEFAULT 'pending' CHECK (verdict IN ('pending', 'correct', 'incorrect')),
    graded_by text CHECK (graded_by IN ('auto', 'model', 'staff')),
    graded_at timestamptz,
    answered_at timestamptz NOT NULL DEFAULT now(),
    PRIMARY KEY (round_id, user_id),
    CHECK ((choice IS NULL) <> (text IS NULL)),
    CHECK ((verdict = 'pending') = (graded_at IS NULL)),
    CHECK ((verdict = 'pending') = (graded_by IS NULL))
);

CREATE INDEX party_trivia_answers_score_idx ON party_trivia_answers (guild_id, application_id, graded_at)
WHERE
    verdict = 'correct' AND ranked;

CREATE TABLE party_trivia_champions (
    guild_id bigint NOT NULL REFERENCES guilds (id) ON DELETE CASCADE,
    application_id bigint NOT NULL,
    period text NOT NULL CHECK (period IN ('week', 'month')),
    period_start date NOT NULL,
    user_id bigint,
    role_id bigint,
    PRIMARY KEY (guild_id, application_id, period)
);

