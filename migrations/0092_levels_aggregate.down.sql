DROP VIEW global_levels;

DROP FUNCTION xp_level (bigint);

DROP TRIGGER guild_levels_fold ON guild_levels;

DROP FUNCTION guild_levels_fold ();

DROP TABLE level_carryover;

DROP INDEX guild_levels_slot_user_idx;

DROP INDEX guild_levels_rank_idx;

ALTER TABLE guild_levels
    DROP CONSTRAINT guild_levels_pkey,
    ADD PRIMARY KEY (guild_id, user_id),
    DROP COLUMN slot;

CREATE INDEX guild_levels_rank_idx ON guild_levels (guild_id, level DESC, xp DESC);

