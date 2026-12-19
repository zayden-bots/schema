-- Live constraint names carry "_new_" from an old rename and differ from a freshly
-- migrated database, so the keys being replaced are dropped by catalog lookup.
DO $$
DECLARE
    r record;
BEGIN
    FOR r IN
    SELECT
        c.conrelid::regclass AS tbl,
        c.conname
    FROM
        pg_constraint c
    WHERE (c.contype = 'f'
        AND c.confrelid = 'gambling'::regclass)
        OR (c.contype = 'p'
            AND c.conrelid IN ('gambling'::regclass, 'gambling_mine'::regclass, 'gambling_stats'::regclass, 'gold_stars'::regclass, 'arcade_scores'::regclass, 'jellyfin_game_scores'::regclass, 'counting_user_saves'::regclass, 'counting_guild_saves'::regclass))
        OR (c.contype = 'u'
            AND c.conrelid IN ('gambling_inventory'::regclass, 'gambling_effects'::regclass))
    ORDER BY
        (c.contype = 'f') DESC LOOP
            EXECUTE format('ALTER TABLE %s DROP CONSTRAINT %I', r.tbl, r.conname);
        END LOOP;
END
$$;

ALTER TABLE gambling
    ADD COLUMN slot text NOT NULL DEFAULT 'zayden' CHECK (slot IN ('zayden', 'maria'));

ALTER TABLE gambling
    ALTER COLUMN slot DROP DEFAULT,
    ADD CONSTRAINT gambling_pkey PRIMARY KEY (slot, user_id);

ALTER TABLE gambling_mine
    ADD COLUMN slot text NOT NULL DEFAULT 'zayden' CHECK (slot IN ('zayden', 'maria'));

ALTER TABLE gambling_mine
    ALTER COLUMN slot DROP DEFAULT,
    ADD CONSTRAINT gambling_mine_pkey PRIMARY KEY (slot, user_id);

ALTER TABLE gambling_stats
    ADD COLUMN slot text NOT NULL DEFAULT 'zayden' CHECK (slot IN ('zayden', 'maria'));

ALTER TABLE gambling_stats
    ALTER COLUMN slot DROP DEFAULT,
    ADD CONSTRAINT gambling_stats_pkey PRIMARY KEY (slot, user_id),
    ADD CONSTRAINT gambling_stats_slot_user_id_fkey FOREIGN KEY (slot, user_id) REFERENCES gambling (slot, user_id) ON DELETE CASCADE;

ALTER TABLE gambling_inventory
    ADD COLUMN slot text NOT NULL DEFAULT 'zayden' CHECK (slot IN ('zayden', 'maria'));

DROP INDEX idx_gambling_inventory_user_id;

ALTER TABLE gambling_inventory
    ALTER COLUMN slot DROP DEFAULT,
    ADD CONSTRAINT gambling_inventory_slot_user_id_item_id_key UNIQUE (slot, user_id, item_id),
    ADD CONSTRAINT gambling_inventory_slot_user_id_fkey FOREIGN KEY (slot, user_id) REFERENCES gambling (slot, user_id) ON DELETE CASCADE;

ALTER TABLE gambling_effects
    ADD COLUMN slot text NOT NULL DEFAULT 'zayden' CHECK (slot IN ('zayden', 'maria'));

DROP INDEX idx_gambling_effects_user_id;

ALTER TABLE gambling_effects
    ALTER COLUMN slot DROP DEFAULT,
    ADD CONSTRAINT gambling_effects_slot_user_id_item_id_key UNIQUE (slot, user_id, item_id),
    ADD CONSTRAINT gambling_effects_slot_user_id_fkey FOREIGN KEY (slot, user_id) REFERENCES gambling (slot, user_id) ON DELETE CASCADE;

ALTER TABLE gambling_goals
    ADD COLUMN slot text NOT NULL DEFAULT 'zayden' CHECK (slot IN ('zayden', 'maria'));

DROP INDEX idx_gambling_goals_user_id;

ALTER TABLE gambling_goals
    ALTER COLUMN slot DROP DEFAULT,
    ADD CONSTRAINT gambling_goals_slot_user_id_fkey FOREIGN KEY (slot, user_id) REFERENCES gambling (slot, user_id) ON DELETE CASCADE;

CREATE INDEX gambling_goals_slot_user_idx ON gambling_goals (slot, user_id);

ALTER TABLE arcade_scores
    ADD COLUMN slot text NOT NULL DEFAULT 'zayden' CHECK (slot IN ('zayden', 'maria'));

DROP INDEX arcade_scores_game_user_idx;

ALTER TABLE arcade_scores
    ALTER COLUMN slot DROP DEFAULT,
    ADD CONSTRAINT arcade_scores_pkey PRIMARY KEY (slot, guild_id, game, user_id);

CREATE INDEX arcade_scores_slot_game_user_idx ON arcade_scores (slot, game, user_id);

ALTER TABLE jellyfin_game_scores
    ADD COLUMN slot text NOT NULL DEFAULT 'zayden' CHECK (slot IN ('zayden', 'maria'));

DROP INDEX jellyfin_game_scores_board_idx;

ALTER TABLE jellyfin_game_scores
    ALTER COLUMN slot DROP DEFAULT,
    ADD CONSTRAINT jellyfin_game_scores_pkey PRIMARY KEY (slot, guild_id, user_id, game);

CREATE INDEX jellyfin_game_scores_board_idx ON jellyfin_game_scores (slot, guild_id, game, points DESC);

ALTER TABLE gold_stars
    ADD COLUMN slot text NOT NULL DEFAULT 'zayden' CHECK (slot IN ('zayden', 'maria'));

ALTER TABLE gold_stars
    ALTER COLUMN slot DROP DEFAULT,
    ADD CONSTRAINT gold_stars_pkey PRIMARY KEY (slot, id);

ALTER TABLE counting_user_saves
    ADD COLUMN slot text NOT NULL DEFAULT 'zayden' CHECK (slot IN ('zayden', 'maria'));

ALTER TABLE counting_user_saves
    ALTER COLUMN slot DROP DEFAULT,
    ADD CONSTRAINT counting_user_saves_pkey PRIMARY KEY (slot, user_id);

ALTER TABLE counting_guild_saves
    ADD COLUMN slot text NOT NULL DEFAULT 'zayden' CHECK (slot IN ('zayden', 'maria'));

ALTER TABLE counting_guild_saves
    ALTER COLUMN slot DROP DEFAULT,
    ADD CONSTRAINT counting_guild_saves_pkey PRIMARY KEY (slot, guild_id);

ALTER TABLE counting_channels
    ADD COLUMN slot text NOT NULL DEFAULT 'zayden' CHECK (slot IN ('zayden', 'maria'));

ALTER TABLE counting_channels
    ALTER COLUMN slot DROP DEFAULT;

CREATE INDEX counting_channels_slot_idx ON counting_channels (slot);

