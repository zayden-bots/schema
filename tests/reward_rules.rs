use schema::migrator;
use sqlx::error::DatabaseError;
use sqlx::migrate::Migrator;
use sqlx::postgres::PgQueryResult;
use sqlx::{PgPool, Row};

const TIERS: &str = "
    INSERT INTO party_trivia_tiers (guild_id, slot, points, role_id)
    VALUES (1, 'zayden', 1, 100), (1, 'zayden', 3, 101), (1, 'zayden', 9, 102),
           (1, 'maria', 5, 100);";

const ANSWERS: &str = "
    INSERT INTO party_trivia_sessions (guild_id, slot, application_id, channel_id, host_id, reveal_secs)
    VALUES (1, 'zayden', 5, 6, 10, 60);
    INSERT INTO party_trivia_rounds (session_id, round_no, body, accepted, deadline, revealed_at)
    SELECT s.id, n, 'q', ARRAY['a'], now(), CASE WHEN n < 4 THEN now() END
    FROM party_trivia_sessions s, generate_series(1, 4) n;
    INSERT INTO party_trivia_answers
        (round_id, guild_id, slot, user_id, text, verdict, graded_by, graded_at)
    SELECT r.id, 1, 'zayden', 10, 'a', 'correct', 'auto',
           CASE r.round_no
               WHEN 1 THEN timestamptz '2026-06-01 10:00Z'
               WHEN 2 THEN timestamptz '2026-06-30 10:00Z'
               ELSE timestamptz '2026-12-20 10:00Z'
           END
    FROM party_trivia_rounds r;";

const CHAMPIONS: &str = "
    INSERT INTO party_settings (guild_id, slot, trivia_weekly_role_id, trivia_monthly_role_id)
    VALUES (1, 'zayden', 200, 201);
    INSERT INTO party_trivia_champions (guild_id, slot, period, period_start, user_id, role_id)
    VALUES (1, 'zayden', 'week', '2026-12-14', 10, 200),
           (1, 'zayden', 'month', '2026-11-01', 11, 999);";

const COUNTING: &str = "
    INSERT INTO counting_channels (channel_id, guild_id, slot) VALUES (70, 1, 'zayden');
    INSERT INTO counting_position_roles (channel_id, role_id, top_n) VALUES (70, 400, 3);
    INSERT INTO counting_role_holders (channel_id, role_id, user_id)
    VALUES (70, 400, 10), (70, 400, 11), (70, 401, 10), (70, 402, 11);";

const SCORES: &str = "
    INSERT INTO users (id, username) VALUES (10, 'u');
    INSERT INTO arcade_scores (slot, guild_id, game, user_id, score, best)
    VALUES ('zayden', 1, 'hangman', 10, 50, 9);
    INSERT INTO jellyfin_game_scores (slot, guild_id, user_id, game, points, correct, played)
    VALUES ('zayden', 1, 10, 'quiz', 30, 4, 6);
    INSERT INTO gambling (slot, user_id) VALUES ('zayden', 10);
    INSERT INTO gambling_stats
        (slot, user_id, higher_or_lower_score, weekly_higher_or_lower_score)
    VALUES ('zayden', 10, 12, 7);";

const DEADLOCK: &str = "
    INSERT INTO guilds (id) VALUES (2);
    INSERT INTO deadlock_squad_channel (guild_id, channel_id, leaderboard)
    VALUES (1, 80, true), (2, 0, true);";

fn migrator_to(version: i64) -> Migrator {
    let mut m = migrator();
    m.migrations = m
        .migrations
        .iter()
        .filter(|mig| mig.version <= version)
        .cloned()
        .collect::<Vec<_>>()
        .into();
    m
}

async fn old_rows(pool: &PgPool, sql: &'static str) -> Vec<String> {
    sqlx::raw_sql(sql)
        .fetch_all(pool)
        .await
        .unwrap()
        .iter()
        .map(|row| row.get(0))
        .collect()
}

async fn add_guild(pool: &PgPool, id: i64) {
    sqlx::query!("INSERT INTO guilds (id) VALUES ($1)", id)
        .execute(pool)
        .await
        .unwrap();
}

async fn seed_at_95(pool: &PgPool, seeds: &[&'static str]) {
    migrator_to(95).run(pool).await.unwrap();
    add_guild(pool, 1).await;
    for &sql in seeds {
        sqlx::raw_sql(sql).execute(pool).await.unwrap();
    }
}

async fn grants(pool: &PgPool) -> Vec<String> {
    sqlx::query_scalar!(
        r#"SELECT concat_ws(' ', guild_id, slot, user_id, role_id, source, rule) AS "row!"
           FROM role_grants ORDER BY user_id, role_id"#
    )
    .fetch_all(pool)
    .await
    .unwrap()
}

async fn placements(pool: &PgPool) -> Vec<String> {
    sqlx::query_scalar!(
        r#"SELECT concat_ws(' ', guild_id, slot, user_id, role_id, state) AS "row!"
           FROM role_placements ORDER BY user_id, role_id"#
    )
    .fetch_all(pool)
    .await
    .unwrap()
}

async fn trivia_stat_count(pool: &PgPool) -> i64 {
    sqlx::query_scalar!(
        r#"SELECT count(*) AS "n!" FROM stat_values WHERE stat = 'party.trivia'"#
    )
    .fetch_one(pool)
    .await
    .unwrap()
}

async fn weekly_score(pool: &PgPool) -> i32 {
    sqlx::raw_sql(
        "SELECT weekly_higher_or_lower_score FROM gambling_stats WHERE user_id = 10",
    )
    .fetch_one(pool)
    .await
    .unwrap()
    .get(0)
}

async fn add_weekly_podium_rule(pool: &PgPool) -> sqlx::Result<PgQueryResult> {
    sqlx::query!(
        "INSERT INTO podium_rules (guild_id, slot, board, period, places, role_id)
         VALUES (1, 'zayden', 'party.trivia', 'week', 1, 200)"
    )
    .execute(pool)
    .await
}

fn refusal(result: sqlx::Result<PgQueryResult>) -> Box<dyn DatabaseError> {
    result.unwrap_err().into_database_error().unwrap()
}

#[sqlx::test(migrations = false)]
async fn trivia_tiers_become_replacing_milestones(pool: PgPool) {
    seed_at_95(&pool, &[TIERS, ANSWERS]).await;
    migrator().run(&pool).await.unwrap();

    let rules = sqlx::query_scalar!(
        r#"SELECT concat_ws(' ', guild_id, slot, stat, threshold, role_id, sticky::text) AS "row!"
           FROM milestone_rules ORDER BY slot, threshold"#
    )
    .fetch_all(&pool)
    .await
    .unwrap();
    assert_eq!(rules, [
        "1 maria party.trivia 5 100 false",
        "1 zayden party.trivia 1 100 false",
        "1 zayden party.trivia 3 101 false",
        "1 zayden party.trivia 9 102 false",
    ]);

    let rule = sqlx::query_scalar!(
        "SELECT id FROM milestone_rules WHERE slot = 'zayden' AND threshold = 3"
    )
    .fetch_one(&pool)
    .await
    .unwrap();
    assert_eq!(grants(&pool).await, [format!("1 zayden 10 101 milestone {rule}")]);
    assert_eq!(placements(&pool).await, ["1 zayden 10 101 placed"]);
}

#[sqlx::test(migrations = false)]
async fn trivia_champions_become_podium_rules(pool: PgPool) {
    seed_at_95(&pool, &[CHAMPIONS]).await;
    migrator().run(&pool).await.unwrap();

    let rules = sqlx::query!(
        "SELECT id, guild_id, slot, board, period, places, role_id, channel_id,
                announce_channel_id
         FROM podium_rules ORDER BY period"
    )
    .fetch_all(&pool)
    .await
    .unwrap();
    let shape: Vec<_> = rules
        .iter()
        .map(|r| {
            (
                (r.guild_id, r.slot.as_str(), r.board.as_str(), r.period.as_str()),
                (r.places, r.role_id, r.channel_id, r.announce_channel_id),
            )
        })
        .collect();
    assert_eq!(shape, [
        ((1, "zayden", "party.trivia", "month"), (1, Some(201), None, None)),
        ((1, "zayden", "party.trivia", "week"), (1, Some(200), None, None)),
    ]);
    let (month, week) = (rules[0].id, rules[1].id);

    let claims = sqlx::query_scalar!(
        r#"SELECT concat_ws(' ', rule, period_start) AS "row!"
           FROM period_claims WHERE rule LIKE 'podium:%' ORDER BY period_start"#
    )
    .fetch_all(&pool)
    .await
    .unwrap();
    assert_eq!(claims, [
        format!("podium:{month} 2026-11-01"),
        format!("podium:{week} 2026-12-14"),
    ]);

    assert_eq!(grants(&pool).await, [format!("1 zayden 10 200 podium {week}")]);
    assert_eq!(placements(&pool).await, [
        "1 zayden 10 200 placed",
        "1 zayden 11 999 placed",
    ]);
}

#[sqlx::test(migrations = false)]
async fn counting_roles_split_by_source(pool: PgPool) {
    seed_at_95(&pool, &[COUNTING]).await;
    migrator().run(&pool).await.unwrap();

    let rule = sqlx::query!(
        "SELECT id, guild_id, slot, board, channel_id, period, places, role_id
         FROM podium_rules"
    )
    .fetch_one(&pool)
    .await
    .unwrap();
    assert_eq!(
        (
            rule.guild_id,
            rule.slot.as_str(),
            rule.board.as_str(),
            rule.period.as_str()
        ),
        (1, "zayden", "counting.users", "all")
    );
    assert_eq!(
        (rule.channel_id, rule.places, rule.role_id),
        (Some(70), 3, Some(400))
    );

    let id = rule.id;
    assert_eq!(grants(&pool).await, [
        format!("1 zayden 10 400 podium {id}"),
        "1 zayden 10 401 counting unique:70:401".to_owned(),
        format!("1 zayden 11 400 podium {id}"),
        "1 zayden 11 402 counting unique:70:402".to_owned(),
    ]);
    assert_eq!(placements(&pool).await, [
        "1 zayden 10 400 placed",
        "1 zayden 10 401 placed",
        "1 zayden 11 400 placed",
        "1 zayden 11 402 placed",
    ]);
}

#[sqlx::test(migrations = false)]
async fn scores_are_copied_per_period(pool: PgPool) {
    seed_at_95(&pool, &[SCORES, ANSWERS]).await;
    migrator_to(99).run(&pool).await.unwrap();

    // The weekly higher-lower bucket is the week the migration ran in.
    let stats = sqlx::query_scalar!(
        r#"SELECT concat_ws(' ', stat, slot, guild_id, user_id, period,
                  CASE WHEN stat = 'gambling.higherlower' AND period = 'week'
                            AND bucket = date_trunc('week', reached_at AT TIME ZONE 'UTC')::date
                       THEN 'current' ELSE bucket::text END,
                  value) AS "row!"
           FROM stat_values ORDER BY stat COLLATE "C", period, bucket"#
    )
    .fetch_all(&pool)
    .await
    .unwrap();
    assert_eq!(stats, [
        "arcade.hangman zayden 1 10 all -infinity 50",
        "arcade.hangman.best zayden 1 10 all -infinity 9",
        "gambling.higherlower zayden 0 10 all -infinity 12",
        "gambling.higherlower zayden 0 10 week current 7",
        "jellyfin.quiz zayden 1 10 all -infinity 30",
        "jellyfin.quiz.correct zayden 1 10 all -infinity 4",
        "jellyfin.quiz.played zayden 1 10 all -infinity 6",
        "party.trivia zayden 1 10 all -infinity 3",
        "party.trivia zayden 1 10 month 2026-06-01 2",
        "party.trivia zayden 1 10 month 2026-12-01 1",
        "party.trivia zayden 1 10 week 2026-06-01 1",
        "party.trivia zayden 1 10 week 2026-06-29 1",
        "party.trivia zayden 1 10 week 2026-12-14 1",
    ]);

    let scored = sqlx::query_scalar!(
        "SELECT a.scored FROM party_trivia_answers a
         JOIN party_trivia_rounds r ON r.id = a.round_id
         ORDER BY r.round_no"
    )
    .fetch_all(&pool)
    .await
    .unwrap();
    assert_eq!(scored, [true, true, true, false]);

    assert_eq!(weekly_score(&pool).await, 0);
}

#[sqlx::test(migrations = false)]
async fn deadlock_leaderboard_becomes_a_live_board(pool: PgPool) {
    seed_at_95(&pool, &[DEADLOCK]).await;
    migrator().run(&pool).await.unwrap();

    let posts = sqlx::query_scalar!(
        r#"SELECT concat_ws(' ', guild_id, slot, kind, board, scope, period, channel_id) AS "row!"
           FROM board_posts"#
    )
    .fetch_all(&pool)
    .await
    .unwrap();
    assert_eq!(posts, ["1 zayden live deadlock.squad server all 80"]);
}

#[sqlx::test(migrations = false)]
async fn gambling_closes_start_after_last_week(pool: PgPool) {
    seed_at_95(&pool, &[]).await;
    migrator().run(&pool).await.unwrap();

    let claims = sqlx::query_scalar!(
        r#"SELECT concat_ws(' ', rule,
                  (period_start = (date_trunc('week', now() AT TIME ZONE 'UTC')
                                   - interval '7 days')::date)::text) AS "row!"
           FROM period_claims ORDER BY rule COLLATE "C""#
    )
    .fetch_all(&pool)
    .await
    .unwrap();
    assert_eq!(claims, [
        "gambling.lotto:maria true",
        "gambling.lotto:zayden true",
        "gambling.weekly_gems:maria true",
        "gambling.weekly_gems:zayden true",
    ]);
}

#[sqlx::test(migrations = false)]
async fn deleting_a_guild_clears_its_stats(pool: PgPool) {
    seed_at_95(&pool, &[]).await;
    add_guild(&pool, 2).await;
    migrator().run(&pool).await.unwrap();

    sqlx::raw_sql(
        "INSERT INTO stat_values (stat, slot, guild_id, user_id, period, bucket, value)
         VALUES ('s', 'zayden', 1, 10, 'all', '-infinity', 1),
                ('s', 'zayden', 1, 10, 'week', '2026-06-01', 1),
                ('s', 'zayden', 2, 10, 'all', '-infinity', 1),
                ('s', 'zayden', 0, 10, 'all', '-infinity', 1)",
    )
    .execute(&pool)
    .await
    .unwrap();
    sqlx::query!("DELETE FROM guilds WHERE id = 1").execute(&pool).await.unwrap();

    let guilds =
        sqlx::query_scalar!("SELECT guild_id FROM stat_values ORDER BY guild_id")
            .fetch_all(&pool)
            .await
            .unwrap();
    assert_eq!(guilds, [0, 2]);
}

#[sqlx::test(migrations = false)]
async fn constraints_reject_bad_rows(pool: PgPool) {
    seed_at_95(&pool, &[]).await;
    migrator().run(&pool).await.unwrap();

    let week_without_date = sqlx::query!(
        "INSERT INTO stat_values (stat, slot, guild_id, user_id, period, bucket, value)
         VALUES ('s', 'zayden', 1, 10, 'week', '-infinity', 1)"
    )
    .execute(&pool)
    .await;
    assert!(refusal(week_without_date).is_check_violation());

    let all_time_with_date = sqlx::query!(
        "INSERT INTO stat_values (stat, slot, guild_id, user_id, period, bucket, value)
         VALUES ('s', 'zayden', 1, 10, 'all', '2026-06-01', 1)"
    )
    .execute(&pool)
    .await;
    assert!(refusal(all_time_with_date).is_check_violation());

    let rule_with_no_reward = sqlx::query!(
        "INSERT INTO podium_rules (guild_id, slot, board, period, places)
         VALUES (1, 'zayden', 'party.trivia', 'week', 1)"
    )
    .execute(&pool)
    .await;
    assert!(refusal(rule_with_no_reward).is_check_violation());

    let announced_standing = sqlx::query!(
        "INSERT INTO podium_rules
             (guild_id, slot, board, period, places, role_id, announce_channel_id)
         VALUES (1, 'zayden', 'party.trivia', 'all', 1, 200, 80)"
    )
    .execute(&pool)
    .await;
    assert!(refusal(announced_standing).is_check_violation());

    add_weekly_podium_rule(&pool).await.unwrap();
    assert!(refusal(add_weekly_podium_rule(&pool).await).is_unique_violation());

    let channel_scope_without_channel = sqlx::query!(
        "INSERT INTO board_posts (guild_id, slot, kind, board, scope, period, channel_id)
         VALUES (1, 'zayden', 'live', 'counting.users', 'channel', 'all', 80)"
    )
    .execute(&pool)
    .await;
    assert!(refusal(channel_scope_without_channel).is_check_violation());

    let negative_guild = sqlx::query!(
        "INSERT INTO stat_values (stat, slot, guild_id, user_id, period, bucket, value)
         VALUES ('s', 'zayden', -1, 10, 'all', '-infinity', 1)"
    )
    .execute(&pool)
    .await;
    assert!(refusal(negative_guild).is_check_violation());

    let negative_sent = sqlx::query!(
        "INSERT INTO gambling_transfers (slot, user_id, day, sent)
         VALUES ('zayden', 10, '2026-06-01', -1)"
    )
    .execute(&pool)
    .await;
    assert!(refusal(negative_sent).is_check_violation());
}

#[sqlx::test(migrations = false)]
async fn reward_migrations_roll_back_and_reapply(pool: PgPool) {
    seed_at_95(&pool, &[TIERS, SCORES, ANSWERS, CHAMPIONS, COUNTING, DEADLOCK])
        .await;
    migrator().run(&pool).await.unwrap();
    let before = trivia_stat_count(&pool).await;
    assert_eq!(before, 6);

    migrator().undo(&pool, 95).await.unwrap();
    assert_eq!(weekly_score(&pool).await, 7);
    migrator().run(&pool).await.unwrap();
    assert_eq!(trivia_stat_count(&pool).await, before);
}

#[sqlx::test(migrations = false)]
async fn reward_rules_reapply_after_a_revert_to_97(pool: PgPool) {
    seed_at_95(&pool, &[TIERS, ANSWERS, CHAMPIONS, COUNTING]).await;
    migrator_to(99).run(&pool).await.unwrap();
    let granted = grants(&pool).await;
    let placed = placements(&pool).await;
    assert_eq!((granted.len(), placed.len()), (6, 7));

    migrator_to(99).undo(&pool, 97).await.unwrap();
    migrator_to(99).run(&pool).await.unwrap();
    assert_eq!(grants(&pool).await, granted);
    assert_eq!(placements(&pool).await, placed);
}

#[sqlx::test(migrations = false)]
async fn late_writes_to_the_old_tables_reach_the_ledger(pool: PgPool) {
    migrator_to(99).run(&pool).await.unwrap();
    add_guild(&pool, 1).await;
    sqlx::raw_sql(
        "INSERT INTO users (id, username) VALUES (10, 'u'), (11, 'v');
         INSERT INTO arcade_scores (slot, guild_id, game, user_id, score, best)
         VALUES ('zayden', 1, 'hangman', 10, 50, 9), ('zayden', 1, 'pie', 11, 7, 0);
         INSERT INTO jellyfin_game_scores (slot, guild_id, user_id, game, points, correct, played)
         VALUES ('zayden', 1, 10, 'quiz', 30, 4, 6);
         INSERT INTO gambling (slot, user_id) VALUES ('zayden', 10);
         INSERT INTO gambling_stats
             (slot, user_id, higher_or_lower_score, weekly_higher_or_lower_score)
         VALUES ('zayden', 10, 12, 99);
         INSERT INTO stat_values
             (stat, slot, guild_id, user_id, period, bucket, value, reached_at)
         SELECT stat, 'zayden', guild_id, 10, period, bucket::date, value, '2026-01-01Z'
         FROM (VALUES
             ('arcade.hangman', 1, 'all', '-infinity', 40),
             ('arcade.hangman', 1, 'week', '2026-12-14', 3),
             ('arcade.hangman', 1, 'month', '2026-12-01', 4),
             ('arcade.hangman.best', 1, 'all', '-infinity', 20),
             ('jellyfin.quiz', 1, 'all', '-infinity', 25),
             ('jellyfin.quiz.played', 1, 'all', '-infinity', 8),
             ('gambling.higherlower', 0, 'all', '-infinity', 5),
             ('gambling.higherlower', 0, 'week', '2026-12-14', 2))
             AS s (stat, guild_id, period, bucket, value);",
    )
    .execute(&pool)
    .await
    .unwrap();

    migrator().run(&pool).await.unwrap();

    let stats = sqlx::query_scalar!(
        r#"SELECT concat_ws(' ', stat, slot, guild_id, user_id, period, bucket, value,
                  CASE WHEN reached_at = '2026-01-01Z' THEN 'kept' ELSE 'stamped' END) AS "row!"
           FROM stat_values ORDER BY stat COLLATE "C", user_id, period, bucket"#
    )
    .fetch_all(&pool)
    .await
    .unwrap();
    assert_eq!(stats, [
        "arcade.hangman zayden 1 10 all -infinity 50 stamped",
        "arcade.hangman zayden 1 10 month 2026-12-01 4 kept",
        "arcade.hangman zayden 1 10 week 2026-12-14 3 kept",
        "arcade.hangman.best zayden 1 10 all -infinity 20 kept",
        "arcade.pie zayden 1 11 all -infinity 7 stamped",
        "gambling.higherlower zayden 0 10 all -infinity 12 stamped",
        "gambling.higherlower zayden 0 10 week 2026-12-14 2 kept",
        "jellyfin.quiz zayden 1 10 all -infinity 30 stamped",
        "jellyfin.quiz.correct zayden 1 10 all -infinity 4 stamped",
        "jellyfin.quiz.played zayden 1 10 all -infinity 8 kept",
    ]);
}

#[sqlx::test(migrations = false)]
async fn rolling_back_the_drop_restores_scores_and_the_deadlock_board(pool: PgPool) {
    migrator_to(99).run(&pool).await.unwrap();
    add_guild(&pool, 1).await;
    add_guild(&pool, 2).await;
    sqlx::raw_sql(SCORES).execute(&pool).await.unwrap();
    sqlx::raw_sql(
        "INSERT INTO stat_values (stat, slot, guild_id, user_id, period, bucket, value)
         VALUES ('arcade.hangman', 'zayden', 1, 10, 'all', '-infinity', 50),
                ('arcade.hangman.best', 'zayden', 1, 10, 'all', '-infinity', 9),
                ('jellyfin.quiz', 'zayden', 1, 10, 'all', '-infinity', 30),
                ('jellyfin.quiz.correct', 'zayden', 1, 10, 'all', '-infinity', 4),
                ('jellyfin.quiz.played', 'zayden', 1, 10, 'all', '-infinity', 6),
                ('gambling.higherlower', 'zayden', 0, 10, 'all', '-infinity', 12);
         INSERT INTO deadlock_squad_channel (guild_id, channel_id) VALUES (1, 80), (2, 81);
         INSERT INTO board_posts (guild_id, slot, kind, board, scope, period, channel_id)
         VALUES (1, 'zayden', 'live', 'deadlock.squad', 'server', 'all', 80),
                (2, 'zayden', 'live', 'deadlock.squad', 'server', 'all', 90);",
    )
    .execute(&pool)
    .await
    .unwrap();

    let to_100 = migrator_to(100);
    to_100.run(&pool).await.unwrap();
    to_100.undo(&pool, 99).await.unwrap();

    let scores = old_rows(
        &pool,
        "SELECT concat_ws(' ', 'arcade', slot, guild_id, user_id, game, score, best)
         FROM arcade_scores
         UNION ALL
         SELECT concat_ws(' ', 'jellyfin', slot, guild_id, user_id, game, points, correct, played)
         FROM jellyfin_game_scores
         UNION ALL
         SELECT concat_ws(' ', 'gambling', slot, user_id, higher_or_lower_score)
         FROM gambling_stats
         ORDER BY 1",
    )
    .await;
    assert_eq!(scores, [
        "arcade zayden 1 10 hangman 50 9",
        "gambling zayden 10 12",
        "jellyfin zayden 1 10 quiz 30 4 6",
    ]);

    let switches = old_rows(
        &pool,
        "SELECT concat_ws(' ', guild_id, leaderboard::text)
         FROM deadlock_squad_channel ORDER BY guild_id",
    )
    .await;
    assert_eq!(switches, ["1 true", "2 false"]);
}
