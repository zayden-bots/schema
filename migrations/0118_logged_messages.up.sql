-- What members wrote, so that the log can show a message that was deleted or edited.
CREATE TABLE logged_messages (
    message_id bigint PRIMARY KEY,
    guild_id bigint NOT NULL REFERENCES guilds (id) ON DELETE CASCADE,
    -- All four are missing when the log leaves the message out.
    author_id bigint,
    key_id smallint,
    nonce bytea,
    ciphertext bytea,
    expires_at timestamptz NOT NULL,
    CHECK (num_nulls (author_id, key_id, nonce, ciphertext) IN (0, 4))
);

CREATE INDEX logged_messages_expiry_idx ON logged_messages (expires_at);

CREATE INDEX logged_messages_guild_idx ON logged_messages (guild_id);

