-- One member did something and another confirmed it.
CREATE TABLE reputation_records (
    guild_id bigint NOT NULL REFERENCES guilds (id) ON DELETE CASCADE,
    slot text NOT NULL CHECK (slot IN ('zayden', 'maria')),
    user_id bigint NOT NULL,
    topic text NOT NULL,
    -- Names what happened, such as market:812.
    key text NOT NULL,
    witness_id bigint NOT NULL CHECK (witness_id <> user_id),
    at timestamptz NOT NULL DEFAULT now(),
    voided_at timestamptz,
    voided_by bigint,
    void_reason text,
    PRIMARY KEY (guild_id, slot, user_id, topic, key, witness_id)
);

CREATE INDEX reputation_records_key_idx ON reputation_records (guild_id, slot, key);

-- The source 'all' covers every source without a row of its own. No channel means off.
CREATE TABLE mod_log_channels (
    guild_id bigint NOT NULL REFERENCES guilds (id) ON DELETE CASCADE,
    source text NOT NULL,
    channel_id bigint,
    PRIMARY KEY (guild_id, source)
);

CREATE TABLE form_drafts (
    slot text NOT NULL CHECK (slot IN ('zayden', 'maria')),
    guild_id bigint NOT NULL REFERENCES guilds (id) ON DELETE CASCADE,
    user_id bigint NOT NULL,
    form text NOT NULL,
    fields jsonb NOT NULL,
    expires_at timestamptz NOT NULL,
    PRIMARY KEY (slot, guild_id, user_id, form)
);

CREATE INDEX form_drafts_expiry_idx ON form_drafts (expires_at);

