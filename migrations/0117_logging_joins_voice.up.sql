ALTER TABLE logging_settings
-- Accounts younger than this are marked when they join. 0 marks none.
    ADD COLUMN young_account_days integer NOT NULL DEFAULT 7 CHECK (young_account_days BETWEEN 0 AND 365),
    ADD COLUMN ignored_channel_ids bigint[] NOT NULL DEFAULT '{}' CHECK (cardinality(ignored_channel_ids) <= 25),
    ADD COLUMN ignored_role_ids bigint[] NOT NULL DEFAULT '{}' CHECK (cardinality(ignored_role_ids) <= 25),
    ADD COLUMN ignored_user_ids bigint[] NOT NULL DEFAULT '{}' CHECK (cardinality(ignored_user_ids) <= 25);

