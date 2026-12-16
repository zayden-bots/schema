DROP INDEX counting_runs_ranked_idx;

DROP INDEX counting_monthly_ranked_idx;

DROP INDEX counting_user_stats_ranked_idx;

ALTER TABLE counting_user_saves
    DROP COLUMN last_bought;

ALTER TABLE counting_monthly
    DROP COLUMN ranked;

ALTER TABLE counting_user_stats
    DROP COLUMN ranked;

ALTER TABLE counting_runs
    DROP COLUMN no_fail,
    DROP COLUMN solo;

ALTER TABLE counting_channels
    DROP COLUMN global_listed,
    DROP COLUMN run_no_fail,
    DROP COLUMN run_solo;

