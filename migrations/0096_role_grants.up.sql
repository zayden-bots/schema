CREATE TABLE role_grants (
    guild_id bigint NOT NULL REFERENCES guilds (id) ON DELETE CASCADE,
    user_id bigint NOT NULL,
    role_id bigint NOT NULL,
    slot text NOT NULL CHECK (slot IN ('zayden', 'maria')),
    source text NOT NULL,
    rule text NOT NULL,
    granted_at timestamptz NOT NULL DEFAULT now(),
    PRIMARY KEY (guild_id, user_id, role_id, slot, source, RULE)
);

CREATE INDEX role_grants_rule_idx ON role_grants (guild_id, slot, source, rule);

-- What was done on Discord, apart from why, so a role a person gave is never taken away.
CREATE TABLE role_placements (
    guild_id bigint NOT NULL REFERENCES guilds (id) ON DELETE CASCADE,
    user_id bigint NOT NULL,
    role_id bigint NOT NULL,
    slot text NOT NULL CHECK (slot IN ('zayden', 'maria')),
    state text NOT NULL CHECK (state IN ('adding', 'placed', 'found', 'removing', 'add_refused', 'remove_refused')),
    changed_at timestamptz NOT NULL DEFAULT now(),
    PRIMARY KEY (guild_id, user_id, role_id)
);

