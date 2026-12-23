-- What a consumer already did with an activity, so a retry does nothing.
CREATE TABLE activity_receipts (
    consumer text NOT NULL,
    slot text NOT NULL CHECK (slot IN ('zayden', 'maria')),
    user_id bigint NOT NULL,
    key text NOT NULL,
    at timestamptz NOT NULL DEFAULT now(),
    PRIMARY KEY (consumer, slot, user_id, key)
);

CREATE TABLE reward_counters (
    slot text NOT NULL CHECK (slot IN ('zayden', 'maria')),
    user_id bigint NOT NULL,
    source text NOT NULL,
    day date NOT NULL,
    n integer NOT NULL CHECK (n > 0),
    PRIMARY KEY (slot, user_id, source, day)
);

CREATE TABLE guild_reward_days (
    guild_id bigint NOT NULL REFERENCES guilds (id) ON DELETE CASCADE,
    slot text NOT NULL CHECK (slot IN ('zayden', 'maria')),
    day date NOT NULL,
    earned bigint NOT NULL CHECK (earned >= 0),
    PRIMARY KEY (guild_id, slot, day)
);

-- No row: the source pays in full.
CREATE TABLE guild_xp_sources (
    guild_id bigint NOT NULL REFERENCES guilds (id) ON DELETE CASCADE,
    source text NOT NULL,
    percent smallint NOT NULL CHECK (percent BETWEEN 0 AND 100),
    PRIMARY KEY (guild_id, source)
);

-- No row: 7 days, and no time-in-server rule.
CREATE TABLE guild_reward_rules (
    guild_id bigint PRIMARY KEY REFERENCES guilds (id) ON DELETE CASCADE,
    min_account_days smallint NOT NULL DEFAULT 7 CHECK (min_account_days BETWEEN 0 AND 365),
    min_member_days smallint NOT NULL DEFAULT 0 CHECK (min_member_days BETWEEN 0 AND 365)
);

