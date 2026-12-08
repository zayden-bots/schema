DELETE FROM counting_runs
WHERE reason = 'completed';

ALTER TABLE counting_runs
    DROP CONSTRAINT counting_runs_reason_check,
    ADD CONSTRAINT counting_runs_reason_check CHECK (reason IN ('wrong_number', 'double_count', 'admin_reset', 'migrated'));

DROP TABLE counting_webhooks;

ALTER TABLE counting_channels
    DROP COLUMN webhook,
    DROP COLUMN checkpoint_value;
