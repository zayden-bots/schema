DROP TABLE counting_position_roles;

DROP TABLE counting_liveboards;

DROP TABLE counting_notifications;

DROP TABLE counting_role_holders;

DROP TABLE counting_rules;

DROP INDEX counting_runs_channel_ruiner_idx;

ALTER TABLE counting_channels
    DROP COLUMN timeout_secs,
    DROP COLUMN timeout_window_secs,
    DROP COLUMN timeout_fails,
    DROP COLUMN timeout_role_id,
    DROP COLUMN ruiner_role_id,
    DROP COLUMN last_counter_role_id,
    DROP COLUMN easter_eggs,
    DROP COLUMN topic,
    DROP COLUMN goal;

