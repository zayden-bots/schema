CREATE TABLE chess_attempts (
    guild_id bigint NOT NULL REFERENCES guilds (id) ON DELETE CASCADE,
    slot text NOT NULL CHECK (slot IN ('zayden', 'maria')),
    puzzle_id text NOT NULL,
    user_id bigint NOT NULL,
    tries smallint NOT NULL DEFAULT 0 CHECK (tries BETWEEN 0 AND 3),
    -- They looked at the solution first, so a later solve does not count.
    solution_seen boolean NOT NULL DEFAULT FALSE,
    solved_at timestamptz,
    created_at timestamptz NOT NULL DEFAULT now(),
    PRIMARY KEY (guild_id, slot, puzzle_id, user_id)
);

