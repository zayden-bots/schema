CREATE TABLE guild_badges (
    id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    guild_id bigint NOT NULL REFERENCES guilds (id) ON DELETE CASCADE,
    slot text NOT NULL CHECK (slot IN ('zayden', 'maria')),
    stat text NOT NULL,
    threshold bigint NOT NULL CHECK (threshold > 0),
    name text NOT NULL CHECK (char_length(name) BETWEEN 1 AND 24),
    colour integer NOT NULL CHECK (colour BETWEEN 0 AND 16777215),
    created_by bigint,
    created_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE (guild_id, slot, name)
);

CREATE INDEX podium_results_user_idx ON podium_results (guild_id, slot, user_id);

