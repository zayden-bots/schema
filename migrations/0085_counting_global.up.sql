ALTER TABLE counting_channels
    ADD COLUMN run_solo boolean NOT NULL DEFAULT FALSE,
    ADD COLUMN run_no_fail boolean NOT NULL DEFAULT FALSE,
    ADD COLUMN global_listed boolean NOT NULL DEFAULT TRUE;

UPDATE
    counting_channels
SET
    run_solo = (consecutive = 0),
    run_no_fail = TRUE;

ALTER TABLE counting_runs
    ADD COLUMN solo boolean NOT NULL DEFAULT FALSE,
    ADD COLUMN no_fail boolean NOT NULL DEFAULT FALSE;

UPDATE
    counting_runs
SET
    no_fail = TRUE;

ALTER TABLE counting_user_stats
    ADD COLUMN ranked bigint NOT NULL DEFAULT 0 CHECK (ranked >= 0);

ALTER TABLE counting_monthly
    ADD COLUMN ranked bigint NOT NULL DEFAULT 0 CHECK (ranked >= 0);

ALTER TABLE counting_user_saves
    ADD COLUMN last_bought date;

CREATE INDEX counting_user_stats_ranked_idx ON counting_user_stats (user_id) INCLUDE (ranked)
WHERE
    ranked > 0;

CREATE INDEX counting_monthly_ranked_idx ON counting_monthly (month, user_id) INCLUDE (ranked)
WHERE
    ranked > 0;

CREATE INDEX counting_runs_ranked_idx ON counting_runs (channel_id, reached DESC)
WHERE
    NOT solo AND NOT no_fail AND reached > 0;

