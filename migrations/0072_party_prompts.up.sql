CREATE TABLE party_prompts (
    id bigserial PRIMARY KEY,
    kind text NOT NULL CHECK (kind IN ('truth', 'dare', 'nhie', 'wyr', 'most_likely', 'spin', 'trivia', 'qotd', 'eight_ball', 'joke', 'boredom', 'fortune', 'ship_line')),
    rating text NOT NULL CHECK (rating IN ('teen', 'adult')),
    body text NOT NULL CHECK (char_length(body) BETWEEN 1 AND 500),
    choices text[],
    answer smallint,
    guild_id bigint REFERENCES guilds (id) ON DELETE CASCADE,
    replaces_id bigint REFERENCES party_prompts (id) ON DELETE CASCADE,
    seed_key text UNIQUE,
    author_id bigint,
    review text NOT NULL DEFAULT 'none' CHECK (review IN ('none', 'pending', 'promoted', 'rejected')),
    promoted_id bigint REFERENCES party_prompts (id) ON DELETE SET NULL,
    active boolean NOT NULL DEFAULT TRUE,
    created_at timestamptz NOT NULL DEFAULT now(),
    CHECK ((kind = 'trivia') = (choices IS NOT NULL)),
    CHECK ((choices IS NULL) = (answer IS NULL)),
    CHECK (choices IS NULL OR (cardinality(choices) BETWEEN 2 AND 4 AND answer >= 0 AND answer < cardinality(choices))),
    CHECK (guild_id IS NOT NULL OR replaces_id IS NULL),
    CHECK (seed_key IS NULL OR guild_id IS NULL)
);

CREATE INDEX party_prompts_global_idx ON party_prompts (kind, rating)
WHERE
    guild_id IS NULL AND active;

CREATE INDEX party_prompts_guild_idx ON party_prompts (guild_id, kind, rating)
WHERE
    guild_id IS NOT NULL;

CREATE UNIQUE INDEX party_prompts_replace_idx ON party_prompts (guild_id, replaces_id)
WHERE
    replaces_id IS NOT NULL;

CREATE INDEX party_prompts_review_idx ON party_prompts (created_at)
WHERE
    review = 'pending';

CREATE TABLE party_prompt_hidden (
    guild_id bigint NOT NULL REFERENCES guilds (id) ON DELETE CASCADE,
    prompt_id bigint NOT NULL REFERENCES party_prompts (id) ON DELETE CASCADE,
    PRIMARY KEY (guild_id, prompt_id)
);

