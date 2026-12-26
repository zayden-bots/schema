ALTER TABLE temp_voice_settings
    ADD COLUMN persistent_role_ids bigint[] NOT NULL DEFAULT '{}' CHECK (cardinality(persistent_role_ids) <= 10);

