ALTER TABLE counting_channels
    ADD COLUMN goal bigint CHECK (goal > 0),
    ADD COLUMN topic boolean NOT NULL DEFAULT FALSE,
    ADD COLUMN easter_eggs boolean NOT NULL DEFAULT TRUE,
    ADD COLUMN last_counter_role_id bigint,
    ADD COLUMN ruiner_role_id bigint,
    ADD COLUMN timeout_role_id bigint,
    ADD COLUMN timeout_fails smallint NOT NULL DEFAULT 3 CHECK (timeout_fails BETWEEN 1 AND 50),
    ADD COLUMN timeout_window_secs integer NOT NULL DEFAULT 86400 CHECK (timeout_window_secs BETWEEN 60 AND 2592000),
    ADD COLUMN timeout_secs integer NOT NULL DEFAULT 3600 CHECK (timeout_secs BETWEEN 60 AND 2592000);

CREATE INDEX counting_runs_channel_ruiner_idx ON counting_runs (channel_id, ruined_by, ended_at)
WHERE
    ruined_by IS NOT NULL;

CREATE TABLE counting_rules (
    id bigserial PRIMARY KEY,
    channel_id bigint NOT NULL REFERENCES counting_channels (channel_id) ON DELETE CASCADE,
    trigger_kind text NOT NULL CHECK (trigger_kind IN ('each', 'at', 'at_least', 'score', 'fail')),
    n bigint NOT NULL DEFAULT 0,
    action_kind text NOT NULL CHECK (action_kind IN ('add_role', 'remove_role', 'unique_role', 'pin', 'message', 'react', 'lock')),
    role_id bigint,
    content text CHECK (char_length(content) BETWEEN 1 AND 500),
    created_at timestamptz NOT NULL DEFAULT now(),
    CHECK ((trigger_kind = 'fail' AND n = 0) OR (trigger_kind <> 'fail' AND n >= 1)),
    CHECK ((action_kind IN ('add_role', 'remove_role', 'unique_role')) = (role_id IS NOT NULL)),
    CHECK ((action_kind IN ('message', 'react')) = (content IS NOT NULL))
);

CREATE INDEX counting_rules_channel_idx ON counting_rules (channel_id);

CREATE TABLE counting_role_holders (
    channel_id bigint NOT NULL REFERENCES counting_channels (channel_id) ON DELETE CASCADE,
    role_id bigint NOT NULL,
    user_id bigint NOT NULL,
    PRIMARY KEY (channel_id, role_id, user_id)
);

CREATE TABLE counting_notifications (
    id bigserial PRIMARY KEY,
    channel_id bigint NOT NULL REFERENCES counting_channels (channel_id) ON DELETE CASCADE,
    user_id bigint NOT NULL,
    mode text NOT NULL CHECK (mode IN ('at', 'each')),
    n bigint NOT NULL CHECK (n >= 1),
    created_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE (channel_id, user_id, mode, n)
);

CREATE INDEX counting_notifications_user_idx ON counting_notifications (user_id);

CREATE TABLE counting_liveboards (
    channel_id bigint PRIMARY KEY REFERENCES counting_channels (channel_id) ON DELETE CASCADE,
    target_channel_id bigint NOT NULL,
    message_id bigint,
    updated_at timestamptz
);

CREATE TABLE counting_position_roles (
    channel_id bigint NOT NULL REFERENCES counting_channels (channel_id) ON DELETE CASCADE,
    role_id bigint NOT NULL,
    top_n smallint NOT NULL CHECK (top_n BETWEEN 1 AND 25),
    PRIMARY KEY (channel_id, role_id)
);

