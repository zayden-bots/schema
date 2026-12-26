-- Set by moderators for the whole server, whichever bot serves it. No end date means
-- until a moderator lifts it.
CREATE TABLE member_restrictions (
    guild_id bigint NOT NULL REFERENCES guilds (id) ON DELETE CASCADE,
    user_id bigint NOT NULL,
    action text NOT NULL,
    restricted_by bigint NOT NULL,
    reason text,
    created_at timestamptz NOT NULL DEFAULT now(),
    expires_at timestamptz,
    PRIMARY KEY (guild_id, user_id, action)
);

CREATE INDEX member_restrictions_expiry_idx ON member_restrictions (expires_at)
WHERE
    expires_at IS NOT NULL;

