ALTER TABLE gambling_stats
    DROP CONSTRAINT gambling_stats_slot_user_id_fkey;

ALTER TABLE gambling_inventory
    DROP CONSTRAINT gambling_inventory_slot_user_id_fkey;

ALTER TABLE gambling_effects
    DROP CONSTRAINT gambling_effects_slot_user_id_fkey;

ALTER TABLE gambling_goals
    DROP CONSTRAINT gambling_goals_slot_user_id_fkey;

DELETE FROM gambling_stats
WHERE slot <> 'zayden';

DELETE FROM gambling_inventory
WHERE slot <> 'zayden';

DELETE FROM gambling_effects
WHERE slot <> 'zayden';

DELETE FROM gambling_goals
WHERE slot <> 'zayden';

DELETE FROM gambling_mine
WHERE slot <> 'zayden';

DELETE FROM gambling
WHERE slot <> 'zayden';

DELETE FROM arcade_scores
WHERE slot <> 'zayden';

DELETE FROM jellyfin_game_scores
WHERE slot <> 'zayden';

DELETE FROM gold_stars
WHERE slot <> 'zayden';

DELETE FROM counting_user_saves
WHERE slot <> 'zayden';

DELETE FROM counting_guild_saves
WHERE slot <> 'zayden';

DELETE FROM counting_channels
WHERE slot <> 'zayden';

ALTER TABLE gambling
    DROP CONSTRAINT gambling_pkey;

ALTER TABLE gambling
    DROP COLUMN slot;

ALTER TABLE gambling
    ADD CONSTRAINT gambling_pkey PRIMARY KEY (user_id);

ALTER TABLE gambling_mine
    DROP CONSTRAINT gambling_mine_pkey;

ALTER TABLE gambling_mine
    DROP COLUMN slot;

ALTER TABLE gambling_mine
    ADD CONSTRAINT gambling_mine_pkey PRIMARY KEY (user_id);

ALTER TABLE gambling_stats
    DROP CONSTRAINT gambling_stats_pkey;

ALTER TABLE gambling_stats
    DROP COLUMN slot;

ALTER TABLE gambling_stats
    ADD CONSTRAINT gambling_stats_pkey PRIMARY KEY (user_id),
    ADD CONSTRAINT gambling_stats_user_id_fkey FOREIGN KEY (user_id) REFERENCES gambling (user_id) ON DELETE CASCADE;

ALTER TABLE gambling_inventory
    DROP CONSTRAINT gambling_inventory_slot_user_id_item_id_key;

ALTER TABLE gambling_inventory
    DROP COLUMN slot;

ALTER TABLE gambling_inventory
    ADD CONSTRAINT gambling_inventory_user_id_item_id_key UNIQUE (user_id, item_id),
    ADD CONSTRAINT gambling_inventory_user_id_fkey FOREIGN KEY (user_id) REFERENCES gambling (user_id) ON DELETE CASCADE;

CREATE INDEX idx_gambling_inventory_user_id ON gambling_inventory (user_id);

ALTER TABLE gambling_effects
    DROP CONSTRAINT gambling_effects_slot_user_id_item_id_key;

ALTER TABLE gambling_effects
    DROP COLUMN slot;

ALTER TABLE gambling_effects
    ADD CONSTRAINT gambling_effects_user_id_item_id_key UNIQUE (user_id, item_id),
    ADD CONSTRAINT gambling_effects_user_id_fkey FOREIGN KEY (user_id) REFERENCES gambling (user_id) ON DELETE CASCADE;

CREATE INDEX idx_gambling_effects_user_id ON gambling_effects (user_id);

DROP INDEX gambling_goals_slot_user_idx;

ALTER TABLE gambling_goals
    DROP COLUMN slot;

ALTER TABLE gambling_goals
    ADD CONSTRAINT gambling_goals_user_id_fkey FOREIGN KEY (user_id) REFERENCES gambling (user_id) ON DELETE CASCADE;

CREATE INDEX idx_gambling_goals_user_id ON gambling_goals (user_id);

DROP INDEX arcade_scores_slot_game_user_idx;

ALTER TABLE arcade_scores
    DROP CONSTRAINT arcade_scores_pkey;

ALTER TABLE arcade_scores
    DROP COLUMN slot;

ALTER TABLE arcade_scores
    ADD CONSTRAINT arcade_scores_pkey PRIMARY KEY (guild_id, game, user_id);

CREATE INDEX arcade_scores_game_user_idx ON arcade_scores (game, user_id);

DROP INDEX jellyfin_game_scores_board_idx;

ALTER TABLE jellyfin_game_scores
    DROP CONSTRAINT jellyfin_game_scores_pkey;

ALTER TABLE jellyfin_game_scores
    DROP COLUMN slot;

ALTER TABLE jellyfin_game_scores
    ADD CONSTRAINT jellyfin_game_scores_pkey PRIMARY KEY (guild_id, user_id, game);

CREATE INDEX jellyfin_game_scores_board_idx ON jellyfin_game_scores (guild_id, game, points DESC);

ALTER TABLE gold_stars
    DROP CONSTRAINT gold_stars_pkey;

ALTER TABLE gold_stars
    DROP COLUMN slot;

ALTER TABLE gold_stars
    ADD CONSTRAINT gold_stars_pkey PRIMARY KEY (id);

ALTER TABLE counting_user_saves
    DROP CONSTRAINT counting_user_saves_pkey;

ALTER TABLE counting_user_saves
    DROP COLUMN slot;

ALTER TABLE counting_user_saves
    ADD CONSTRAINT counting_user_saves_pkey PRIMARY KEY (user_id);

ALTER TABLE counting_guild_saves
    DROP CONSTRAINT counting_guild_saves_pkey;

ALTER TABLE counting_guild_saves
    DROP COLUMN slot;

ALTER TABLE counting_guild_saves
    ADD CONSTRAINT counting_guild_saves_pkey PRIMARY KEY (guild_id);

DROP INDEX counting_channels_slot_idx;

ALTER TABLE counting_channels
    DROP COLUMN slot;

