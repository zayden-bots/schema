ALTER TABLE counting_channels
    ADD COLUMN checkpoint_value bigint NOT NULL DEFAULT 0,
    ADD COLUMN webhook boolean NOT NULL DEFAULT FALSE;

CREATE TABLE counting_webhooks (
    channel_id bigint PRIMARY KEY REFERENCES counting_channels (channel_id) ON DELETE CASCADE,
    webhook_id bigint NOT NULL,
    token text NOT NULL CHECK (char_length(token) BETWEEN 1 AND 256),
    created_at timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE counting_runs
    DROP CONSTRAINT counting_runs_reason_check,
    ADD CONSTRAINT counting_runs_reason_check CHECK (reason IN ('wrong_number', 'double_count', 'admin_reset', 'migrated', 'completed'));

