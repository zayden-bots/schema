CREATE TABLE guild_slot_modules (
    guild_id bigint NOT NULL REFERENCES guilds (id) ON DELETE CASCADE,
    slot text NOT NULL CHECK (slot IN ('zayden', 'maria')),
    module text NOT NULL,
    enabled boolean NOT NULL,
    PRIMARY KEY (guild_id, slot, module)
);

CREATE TABLE guild_slot_seeds (
    guild_id bigint NOT NULL REFERENCES guilds (id) ON DELETE CASCADE,
    slot text NOT NULL CHECK (slot IN ('zayden', 'maria')),
    seeded_at timestamptz NOT NULL,
    PRIMARY KEY (guild_id, slot)
);

-- The slot's serving application wins; otherwise its default application.
INSERT INTO guild_slot_modules (guild_id, slot, module, enabled)
SELECT DISTINCT ON (m.guild_id, a.slot, m.module)
    m.guild_id,
    a.slot,
    m.module,
    m.enabled
FROM
    guild_app_modules m
    JOIN applications a ON a.application_id = m.application_id
ORDER BY
    m.guild_id,
    a.slot,
    m.module,
    (m.application_id = serving_application (m.guild_id, a.slot)) DESC NULLS LAST,
    (a.kind = 'default') DESC;

INSERT INTO guild_slot_seeds (guild_id, slot, seeded_at)
SELECT
    p.guild_id,
    a.slot,
    max(p.modules_seeded_at)
FROM
    guild_presence p
    JOIN applications a ON a.application_id = p.application_id
WHERE
    p.modules_seeded_at IS NOT NULL
GROUP BY
    p.guild_id,
    a.slot;

