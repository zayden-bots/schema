ALTER TABLE logging_settings
    DROP COLUMN ignored_user_ids,
    DROP COLUMN ignored_role_ids,
    DROP COLUMN ignored_channel_ids,
    DROP COLUMN young_account_days;

