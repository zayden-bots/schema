CREATE TABLE gambling_guild_members (
    slot text NOT NULL CHECK (slot IN ('zayden', 'maria')),
    guild_id bigint NOT NULL REFERENCES guilds (id) ON DELETE CASCADE,
    user_id bigint NOT NULL,
    PRIMARY KEY (slot, guild_id, user_id),
    FOREIGN KEY (slot, user_id) REFERENCES gambling (slot, user_id) ON DELETE CASCADE
);

CREATE INDEX gambling_guild_members_user_idx ON gambling_guild_members (slot, user_id);

INSERT INTO gambling_guild_members (slot, guild_id, user_id)
SELECT
    l.slot,
    l.guild_id,
    l.user_id
FROM
    guild_levels l
    JOIN gambling g ON g.slot = l.slot
        AND g.user_id = l.user_id;

