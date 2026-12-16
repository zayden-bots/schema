DROP TABLE counting_filters;

DELETE FROM counting_rules
WHERE trigger_kind = 'regex'
    OR action_kind = 'set_count';

ALTER TABLE counting_rules
    DROP CONSTRAINT counting_rules_set_count_target_check,
    DROP CONSTRAINT counting_rules_regex_pattern_check,
    DROP CONSTRAINT counting_rules_n_check,
    DROP CONSTRAINT counting_rules_action_kind_check,
    DROP CONSTRAINT counting_rules_trigger_kind_check,
    DROP COLUMN target,
    DROP COLUMN pattern,
    ADD CONSTRAINT counting_rules_trigger_kind_check CHECK (trigger_kind IN ('each', 'at', 'at_least', 'score', 'fail')),
    ADD CONSTRAINT counting_rules_action_kind_check CHECK (action_kind IN ('add_role', 'remove_role', 'unique_role', 'pin', 'message', 'react', 'lock')),
    ADD CONSTRAINT counting_rules_check CHECK ((trigger_kind = 'fail' AND n = 0) OR (trigger_kind <> 'fail' AND n >= 1));

UPDATE
    counting_channels
SET
    SYSTEM = 'decimal',
    enabled = FALSE
WHERE
    SYSTEM IN ('tenths', 'base64', 'time');

ALTER TABLE counting_channels
    DROP CONSTRAINT counting_channels_system_check,
    ADD CONSTRAINT counting_channels_system_check CHECK (SYSTEM IN ('decimal', 'binary', 'octal', 'hex', 'base36', 'roman', 'letters', 'words'));

