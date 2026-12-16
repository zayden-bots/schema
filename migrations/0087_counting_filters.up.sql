ALTER TABLE counting_channels
    DROP CONSTRAINT counting_channels_system_check,
    ADD CONSTRAINT counting_channels_system_check CHECK (SYSTEM IN ('decimal', 'tenths', 'binary', 'octal', 'hex', 'base36', 'base64', 'roman', 'letters', 'words', 'time'));

ALTER TABLE counting_rules
    ADD COLUMN pattern text CONSTRAINT counting_rules_pattern_length_check CHECK (char_length(pattern) BETWEEN 1 AND 200),
    ADD COLUMN target bigint CONSTRAINT counting_rules_target_range_check CHECK (target BETWEEN 0 AND 1000000),
    DROP CONSTRAINT counting_rules_trigger_kind_check,
    ADD CONSTRAINT counting_rules_trigger_kind_check CHECK (trigger_kind IN ('each', 'at', 'at_least', 'score', 'fail', 'regex')),
    DROP CONSTRAINT counting_rules_action_kind_check,
    ADD CONSTRAINT counting_rules_action_kind_check CHECK (action_kind IN ('add_role', 'remove_role', 'unique_role', 'pin', 'message', 'react', 'lock', 'set_count')),
    DROP CONSTRAINT counting_rules_check,
    ADD CONSTRAINT counting_rules_n_check CHECK ((trigger_kind IN ('fail', 'regex') AND n = 0) OR (trigger_kind NOT IN ('fail', 'regex') AND n >= 1)),
    ADD CONSTRAINT counting_rules_regex_pattern_check CHECK ((trigger_kind = 'regex') = (pattern IS NOT NULL)),
    ADD CONSTRAINT counting_rules_set_count_target_check CHECK ((action_kind = 'set_count') = (target IS NOT NULL));

CREATE TABLE counting_filters (
    id bigserial PRIMARY KEY,
    channel_id bigint NOT NULL REFERENCES counting_channels (channel_id) ON DELETE CASCADE,
    pattern text NOT NULL CHECK (char_length(pattern) BETWEEN 1 AND 200),
    created_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE (channel_id, pattern)
);

