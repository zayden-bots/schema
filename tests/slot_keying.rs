use schema::migrator;
use sqlx::migrate::Migrator;
use sqlx::{PgPool, Row};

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

async fn add_default_app(pool: &PgPool, application_id: i64, slot: &str) {
    sqlx::query!(
        "INSERT INTO applications (application_id, slot, kind, bot_user_id, name)
         VALUES ($1, $2, 'default', $1, 'default')",
        application_id,
        slot
    )
    .execute(pool)
    .await
    .unwrap();
}

async fn add_custom_app(pool: &PgPool, application_id: i64) {
    sqlx::query!(
        "INSERT INTO applications
             (application_id, slot, kind, bot_user_id, name, public_key,
              token_ct, token_nonce, key_id, registered_by)
         VALUES ($1, 'zayden', 'custom', $1, 'custom', 'pk', '\\x01', '\\x02', 1, 1)",
        application_id
    )
    .execute(pool)
    .await
    .unwrap();
}

async fn add_guild(pool: &PgPool, id: i64) {
    sqlx::query!("INSERT INTO guilds (id) VALUES ($1)", id)
        .execute(pool)
        .await
        .unwrap();
}

async fn add_user(pool: &PgPool, id: i64) {
    sqlx::query!("INSERT INTO users (id, username) VALUES ($1, 'u')", id)
        .execute(pool)
        .await
        .unwrap();
}

async fn add_presence(pool: &PgPool, guild: i64, app: i64, seeded: &str) {
    sqlx::query!(
        "INSERT INTO guild_presence (guild_id, application_id, modules_seeded_at)
         VALUES ($1, $2, $3::text::timestamptz)",
        guild,
        app,
        seeded
    )
    .execute(pool)
    .await
    .unwrap();
}

async fn slot_module(
    pool: &PgPool,
    guild: i64,
    slot: &str,
    module: &str,
) -> Option<bool> {
    sqlx::query_scalar!(
        "SELECT enabled FROM guild_slot_modules WHERE guild_id = $1 AND slot = $2 AND module = $3",
        guild,
        slot,
        module
    )
    .fetch_optional(pool)
    .await
    .unwrap()
}

#[sqlx::test(migrations = false)]
async fn enablement_backfill_prefers_the_serving_application(pool: PgPool) {
    migrator_to(88).run(&pool).await.unwrap();

    add_default_app(&pool, 1001, "zayden").await;
    add_default_app(&pool, 1002, "maria").await;
    add_custom_app(&pool, 2001).await;

    add_guild(&pool, 10).await;
    add_guild(&pool, 20).await;

    sqlx::query!(
        "INSERT INTO application_guilds (guild_id, slot, application_id, attached_by)
         VALUES (10, 'zayden', 2001, 1), (20, 'zayden', 2001, 1)"
    )
    .execute(&pool)
    .await
    .unwrap();
    sqlx::query!(
        "INSERT INTO entitlements (provider, external_id, scope_type, scope_id, tier)
         VALUES ('test', 'e1', 'guild', 10, 'ultra')"
    )
    .execute(&pool)
    .await
    .unwrap();

    add_presence(&pool, 10, 1001, "2024-01-01T00:00:00Z").await;
    add_presence(&pool, 10, 2001, "2024-01-03T00:00:00Z").await;
    add_presence(&pool, 10, 1002, "2024-01-05T00:00:00Z").await;
    add_presence(&pool, 20, 1001, "2024-02-01T00:00:00Z").await;
    add_presence(&pool, 20, 2001, "2024-02-03T00:00:00Z").await;

    sqlx::raw_sql(
        "INSERT INTO guild_app_modules (guild_id, application_id, module, enabled)
         VALUES (10, 1001, 'alpha', true), (10, 2001, 'alpha', false),
                (10, 1001, 'beta', true), (10, 1002, 'alpha', true),
                (20, 1001, 'alpha', false), (20, 2001, 'alpha', true)",
    )
    .execute(&pool)
    .await
    .unwrap();

    migrator().run(&pool).await.unwrap();

    assert_eq!(slot_module(&pool, 10, "zayden", "alpha").await, Some(false));
    assert_eq!(slot_module(&pool, 10, "zayden", "beta").await, Some(true));
    assert_eq!(slot_module(&pool, 20, "zayden", "alpha").await, Some(false));
    assert_eq!(slot_module(&pool, 10, "maria", "alpha").await, Some(true));
    assert_eq!(slot_module(&pool, 10, "maria", "beta").await, None);

    let seeds = sqlx::query!(
        r#"SELECT guild_id, slot,
                  seeded_at = '2024-01-03T00:00:00Z'::timestamptz AS "z10!",
                  seeded_at = '2024-01-05T00:00:00Z'::timestamptz AS "m10!",
                  seeded_at = '2024-02-03T00:00:00Z'::timestamptz AS "z20!"
           FROM guild_slot_seeds ORDER BY guild_id, slot"#
    )
    .fetch_all(&pool)
    .await
    .unwrap();
    assert_eq!(seeds.len(), 3);
    assert_eq!((seeds[0].guild_id, seeds[0].slot.as_str()), (10, "maria"));
    assert!(seeds[0].m10);
    assert_eq!((seeds[1].guild_id, seeds[1].slot.as_str()), (10, "zayden"));
    assert!(seeds[1].z10);
    assert_eq!((seeds[2].guild_id, seeds[2].slot.as_str()), (20, "zayden"));
    assert!(seeds[2].z20);
}

#[sqlx::test(migrations = false)]
async fn party_rows_are_keyed_by_slot(pool: PgPool) {
    migrator_to(88).run(&pool).await.unwrap();

    add_default_app(&pool, 1001, "zayden").await;
    add_default_app(&pool, 1002, "maria").await;
    add_guild(&pool, 10).await;

    sqlx::raw_sql(
        "INSERT INTO party_settings (guild_id, application_id) VALUES (10, 1001), (10, 1002);
         INSERT INTO party_trivia_tiers (guild_id, application_id, points, role_id)
         VALUES (10, 1001, 5, 100), (10, 1002, 5, 100);
         INSERT INTO party_trivia_sessions (guild_id, application_id, channel_id, host_id, reveal_secs)
         VALUES (10, 1002, 1, 1, 30);
         INSERT INTO party_trivia_rounds (session_id, round_no, body, choices, answer, deadline)
         SELECT id, 1, 'q', ARRAY['a', 'b'], 0, now() FROM party_trivia_sessions;
         INSERT INTO party_trivia_answers (round_id, guild_id, user_id, choice, application_id)
         SELECT id, 10, 7, 0, 1002 FROM party_trivia_rounds;
         INSERT INTO party_trivia_champions (guild_id, application_id, period, period_start)
         VALUES (10, 1001, 'week', '2024-01-01'), (10, 1002, 'week', '2024-01-01');",
    )
    .execute(&pool)
    .await
    .unwrap();

    migrator_to(99).run(&pool).await.unwrap();

    let settings = sqlx::query_scalar!(
        r#"SELECT slot AS "slot!" FROM party_settings ORDER BY slot"#
    )
    .fetch_all(&pool)
    .await
    .unwrap();
    assert_eq!(settings, ["maria", "zayden"]);

    let tiers =
        old_rows(&pool, "SELECT slot FROM party_trivia_tiers ORDER BY slot").await;
    assert_eq!(tiers, ["maria", "zayden"]);

    let session = sqlx::query!(
        r#"SELECT application_id AS "application_id!", slot AS "slot!" FROM party_trivia_sessions"#
    )
    .fetch_one(&pool)
    .await
    .unwrap();
    assert_eq!((session.application_id, session.slot.as_str()), (1002, "maria"));

    let answer =
        sqlx::query_scalar!(r#"SELECT slot AS "slot!" FROM party_trivia_answers"#)
            .fetch_one(&pool)
            .await
            .unwrap();
    assert_eq!(answer, "maria");

    let champions =
        old_rows(&pool, "SELECT slot FROM party_trivia_champions ORDER BY slot")
            .await;
    assert_eq!(champions, ["maria", "zayden"]);

    let duplicate = sqlx::raw_sql(
        "INSERT INTO party_trivia_tiers (guild_id, slot, points, role_id) VALUES (10, 'zayden', 9, 100)",
    )
    .execute(&pool)
    .await;
    assert!(matches!(
        duplicate,
        Err(sqlx::Error::Database(ref e)) if e.is_unique_violation()
    ));

    let dropped = sqlx::query_scalar!(
        r#"SELECT table_name AS "t!" FROM information_schema.columns
           WHERE table_schema = current_schema()
             AND column_name = 'application_id'
             AND table_name IN ('party_settings', 'party_trivia_tiers',
                                'party_trivia_champions', 'party_trivia_answers')"#
    )
    .fetch_all(&pool)
    .await
    .unwrap();
    assert!(dropped.is_empty(), "application_id still on {dropped:?}");
}

async fn seed_party_overlap(pool: &PgPool, custom_serves: bool) {
    migrator_to(88).run(pool).await.unwrap();

    add_default_app(pool, 1001, "zayden").await;
    add_custom_app(pool, 2001).await;
    add_guild(pool, 10).await;

    if custom_serves {
        sqlx::query!(
            "INSERT INTO application_guilds (guild_id, slot, application_id, attached_by)
             VALUES (10, 'zayden', 2001, 1)"
        )
        .execute(pool)
        .await
        .unwrap();
        sqlx::query!(
            "INSERT INTO entitlements (provider, external_id, scope_type, scope_id, tier)
             VALUES ('test', 'e1', 'guild', 10, 'ultra')"
        )
        .execute(pool)
        .await
        .unwrap();
        add_presence(pool, 10, 2001, "2024-01-03T00:00:00Z").await;
    }

    sqlx::raw_sql(
        "INSERT INTO party_settings (guild_id, application_id, trivia_reveal_secs)
         VALUES (10, 1001, 30), (10, 2001, 60);
         INSERT INTO party_trivia_tiers (guild_id, application_id, points, role_id)
         VALUES (10, 1001, 5, 100), (10, 2001, 5, 200), (10, 2001, 8, 100);
         INSERT INTO party_trivia_champions (guild_id, application_id, period, period_start, user_id)
         VALUES (10, 1001, 'week', '2024-01-01', 1), (10, 2001, 'week', '2024-01-01', 2);",
    )
    .execute(pool)
    .await
    .unwrap();

    migrator_to(99).run(pool).await.unwrap();
}

async fn assert_party_survivor(
    pool: &PgPool,
    secs: i32,
    expected_tiers: &[&str],
    champion: i64,
) {
    let settings = sqlx::query_scalar!(
        r#"SELECT trivia_reveal_secs FROM party_settings WHERE guild_id = 10 AND slot = 'zayden'"#
    )
    .fetch_all(pool)
    .await
    .unwrap();
    assert_eq!(settings, [secs]);

    let tiers = old_rows(
        pool,
        "SELECT concat_ws(' ', points, role_id) FROM party_trivia_tiers
         WHERE guild_id = 10 AND slot = 'zayden' ORDER BY points",
    )
    .await;
    assert_eq!(tiers, expected_tiers);
    let champions = old_rows(
        pool,
        "SELECT user_id::text FROM party_trivia_champions
         WHERE guild_id = 10 AND slot = 'zayden'",
    )
    .await;
    assert_eq!(champions, [champion.to_string()]);
}

#[sqlx::test(migrations = false)]
async fn party_dedup_keeps_the_serving_application(pool: PgPool) {
    seed_party_overlap(&pool, false).await;
    assert_party_survivor(&pool, 30, &["5 100"], 1).await;
}

#[sqlx::test(migrations = false)]
async fn party_dedup_prefers_a_serving_custom_application(pool: PgPool) {
    seed_party_overlap(&pool, true).await;
    assert_party_survivor(&pool, 60, &["5 200", "8 100"], 2).await;
}

async fn global(pool: &PgPool, user: i64) -> (i64, i64) {
    let row = sqlx::query!(
        r#"SELECT total_xp AS "total_xp!", message_count AS "message_count!"
           FROM global_levels WHERE slot = 'zayden' AND user_id = $1"#,
        user
    )
    .fetch_one(pool)
    .await
    .unwrap();
    (row.total_xp, row.message_count)
}

async fn carryover(pool: &PgPool, user: i64) -> Option<(i64, i64)> {
    sqlx::query!(
        "SELECT total_xp, message_count FROM level_carryover WHERE slot = 'zayden' AND user_id = $1",
        user
    )
    .fetch_optional(pool)
    .await
    .unwrap()
    .map(|r| (r.total_xp, r.message_count))
}

#[sqlx::test(migrations = false)]
async fn carry_over_keeps_the_larger_of_legacy_and_guild_totals(pool: PgPool) {
    migrator_to(88).run(&pool).await.unwrap();

    add_guild(&pool, 10).await;
    add_guild(&pool, 20).await;
    for user in [1, 2, 3] {
        add_user(&pool, user).await;
    }

    sqlx::raw_sql(
        "INSERT INTO levels (user_id, total_xp, message_count)
         VALUES (1, 5000, 50), (2, 100, 1), (3, 200, 20)",
    )
    .execute(&pool)
    .await
    .unwrap();

    sqlx::raw_sql(
        "INSERT INTO guild_levels (guild_id, user_id, total_xp, message_count)
         VALUES (10, 1, 600, 6), (20, 1, 400, 4), (10, 2, 200, 3), (20, 2, 150, 2), (10, 3, 300, 10)",
    )
    .execute(&pool)
    .await
    .unwrap();

    migrator().run(&pool).await.unwrap();

    assert_eq!(global(&pool, 1).await, (5000, 50));
    assert_eq!(carryover(&pool, 1).await, Some((4000, 40)));

    assert_eq!(global(&pool, 2).await, (350, 5));
    assert_eq!(carryover(&pool, 2).await, None);

    assert_eq!(global(&pool, 3).await, (300, 20));
    assert_eq!(carryover(&pool, 3).await, Some((0, 10)));
}

#[sqlx::test(migrations = false)]
async fn deleting_a_user_with_guild_rows_succeeds(pool: PgPool) {
    migrator_to(88).run(&pool).await.unwrap();

    add_guild(&pool, 10).await;
    add_guild(&pool, 20).await;
    add_user(&pool, 1).await;
    add_user(&pool, 2).await;
    sqlx::raw_sql(
        "INSERT INTO guild_levels (guild_id, user_id, total_xp, message_count)
         VALUES (10, 1, 600, 6), (20, 1, 400, 4), (10, 2, 700, 7)",
    )
    .execute(&pool)
    .await
    .unwrap();

    migrator().run(&pool).await.unwrap();

    sqlx::query!("DELETE FROM users WHERE id = 2").execute(&pool).await.unwrap();
    assert_eq!(carryover(&pool, 2).await, None);
    let rows = sqlx::query_scalar!(
        r#"SELECT count(*) AS "n!" FROM global_levels WHERE user_id = 2"#
    )
    .fetch_one(&pool)
    .await
    .unwrap();
    assert_eq!(rows, 0);

    assert_eq!(global(&pool, 1).await, (1000, 10));
}

#[sqlx::test(migrations = false)]
async fn purging_a_guild_keeps_global_xp(pool: PgPool) {
    migrator_to(88).run(&pool).await.unwrap();

    add_guild(&pool, 10).await;
    add_guild(&pool, 20).await;
    add_user(&pool, 1).await;
    sqlx::raw_sql(
        "INSERT INTO levels (user_id, total_xp, message_count) VALUES (1, 5000, 50)",
    )
    .execute(&pool)
    .await
    .unwrap();
    sqlx::raw_sql(
        "INSERT INTO guild_levels (guild_id, user_id, total_xp, message_count)
         VALUES (10, 1, 600, 6), (20, 1, 400, 4)",
    )
    .execute(&pool)
    .await
    .unwrap();

    migrator().run(&pool).await.unwrap();

    let before = global(&pool, 1).await;
    sqlx::query!("DELETE FROM guilds WHERE id = 10").execute(&pool).await.unwrap();
    assert_eq!(global(&pool, 1).await, before);
}

#[sqlx::test(migrations = false)]
async fn xp_level_matches_the_incremental_rule(pool: PgPool) {
    migrator().run(&pool).await.unwrap();

    let mut cumulative = 0_i64;
    for level in 0..=120_i64 {
        if level == 0 {
            assert_eq!(xp_level(&pool, 0).await, 0);
            assert_eq!(xp_level(&pool, 1).await, 0);
        } else {
            assert_eq!(xp_level(&pool, cumulative - 1).await, level - 1);
            assert_eq!(xp_level(&pool, cumulative).await, level);
            assert_eq!(xp_level(&pool, cumulative + 1).await, level);
        }
        cumulative += 3 * level * level + 50 * level + 100;
    }
}

async fn xp_level(pool: &PgPool, total: i64) -> i64 {
    let level = sqlx::query_scalar!(r#"SELECT xp_level($1) AS "level!""#, total)
        .fetch_one(pool)
        .await
        .unwrap();
    i64::from(level)
}

async fn key_snapshot(pool: &PgPool) -> Vec<String> {
    let mut out = sqlx::query_scalar!(
        r#"SELECT c.conrelid::regclass::text || ' ' || c.conname || ' ' || pg_get_constraintdef(c.oid) AS "def!"
           FROM pg_constraint c
           WHERE c.conrelid::regclass::text
                 ~ '^(gambling|arcade_scores|jellyfin_game_scores|gold_stars|counting_)'
           ORDER BY 1"#
    )
    .fetch_all(pool)
    .await
    .unwrap();
    let indexes = sqlx::query_scalar!(
        r#"SELECT indexdef AS "def!" FROM pg_indexes
           WHERE tablename ~ '^(gambling|arcade_scores|jellyfin_game_scores|gold_stars|counting_)'
           ORDER BY 1"#
    )
    .fetch_all(pool)
    .await
    .unwrap();
    out.extend(indexes);
    out
}

#[sqlx::test(migrations = false)]
async fn slot_data_migration_round_trips(pool: PgPool) {
    migrator_to(90).run(&pool).await.unwrap();
    let before = key_snapshot(&pool).await;
    assert!(before.len() > 20);

    let to_91 = migrator_to(91);
    to_91.run(&pool).await.unwrap();
    assert_ne!(key_snapshot(&pool).await, before);

    to_91.undo(&pool, 90).await.unwrap();
    assert_eq!(key_snapshot(&pool).await, before);
}

async fn table_shape(pool: &PgPool, tables: &[&str]) -> Vec<String> {
    sqlx::query_scalar!(
        r#"SELECT def AS "def!" FROM (
               SELECT c.relname || '.' || a.attname || ' ' || format_type(a.atttypid, a.atttypmod)
                      || CASE WHEN a.attnotnull THEN ' not null' ELSE '' END
                      || coalesce(' default ' || pg_get_expr(d.adbin, d.adrelid), '') AS def
               FROM pg_attribute a
               JOIN pg_class c ON c.oid = a.attrelid
               JOIN pg_namespace n ON n.oid = c.relnamespace
               LEFT JOIN pg_attrdef d ON d.adrelid = a.attrelid AND d.adnum = a.attnum
               WHERE a.attnum > 0 AND NOT a.attisdropped AND c.relkind = 'r'
                 AND n.nspname = 'public'
                 AND c.relname = ANY($1::text[])
               UNION ALL
               SELECT conrelid::regclass::text || ' ' || conname || ' ' || pg_get_constraintdef(oid)
               FROM pg_constraint
               WHERE conrelid::regclass::text = ANY($1::text[])
               UNION ALL
               SELECT indexdef FROM pg_indexes
               WHERE schemaname = 'public' AND tablename = ANY($1::text[])
               UNION ALL
               SELECT pg_get_triggerdef(t.oid)
               FROM pg_trigger t
               JOIN pg_class c ON c.oid = t.tgrelid
               JOIN pg_namespace n ON n.oid = c.relnamespace
               WHERE NOT t.tgisinternal AND n.nspname = 'public'
                 AND c.relname = ANY($1::text[])
           ) s
           ORDER BY 1"#,
        tables as _
    )
    .fetch_all(pool)
    .await
    .unwrap()
}

#[sqlx::test(migrations = false)]
async fn backstops_are_dropped_and_restored_by_shape(pool: PgPool) {
    const TABLES: [&str; 2] = ["levels", "guild_app_modules"];

    migrator_to(92).run(&pool).await.unwrap();
    let before = table_shape(&pool, &TABLES).await;
    assert_eq!(before.iter().filter(|d| d.contains("FOREIGN KEY")).count(), 2);

    let to_93 = migrator_to(93);
    to_93.run(&pool).await.unwrap();
    assert_eq!(table_shape(&pool, &TABLES).await, Vec::<String>::new());

    to_93.undo(&pool, 92).await.unwrap();
    assert_eq!(table_shape(&pool, &TABLES).await, before);
}

#[sqlx::test(migrations = false)]
async fn replaced_tables_are_dropped_and_restored_by_shape(pool: PgPool) {
    const DROPPED: [&str; 7] = [
        "arcade_scores",
        "jellyfin_game_scores",
        "gambling_stats",
        "party_trivia_tiers",
        "party_trivia_champions",
        "counting_position_roles",
        "counting_role_holders",
    ];
    const TRIMMED: [&str; 2] = ["party_settings", "deadlock_squad_channel"];
    const COLUMNS: [&str; 4] = [
        "party_settings.trivia_weekly_role_id ",
        "party_settings.trivia_monthly_role_id ",
        "deadlock_squad_channel.leaderboard ",
        "deadlock_squad_channel.leaderboard_message_id ",
    ];
    let replaced_columns = |shape: &[String]| {
        shape.iter().filter(|d| COLUMNS.iter().any(|c| d.starts_with(c))).count()
    };
    let all = [DROPPED.as_slice(), &TRIMMED].concat();

    migrator_to(99).run(&pool).await.unwrap();
    let before = table_shape(&pool, &all).await;
    assert_eq!(replaced_columns(&before), 4);

    let to_100 = migrator_to(100);
    to_100.run(&pool).await.unwrap();
    assert_eq!(table_shape(&pool, &DROPPED).await, Vec::<String>::new());
    assert_eq!(replaced_columns(&table_shape(&pool, &TRIMMED).await), 0);

    to_100.undo(&pool, 99).await.unwrap();
    assert_eq!(table_shape(&pool, &all).await, before);
}

async fn gambling_members(pool: &PgPool) -> Vec<(String, i64, i64)> {
    sqlx::query!(
        "SELECT slot, guild_id, user_id FROM gambling_guild_members
         ORDER BY slot, guild_id, user_id"
    )
    .fetch_all(pool)
    .await
    .unwrap()
    .into_iter()
    .map(|row| (row.slot, row.guild_id, row.user_id))
    .collect()
}

#[sqlx::test(migrations = false)]
async fn gambling_members_are_seeded_from_levels_in_the_same_slot(pool: PgPool) {
    migrator_to(93).run(&pool).await.unwrap();
    for guild in [10, 20] {
        add_guild(&pool, guild).await;
    }
    for user in [1, 2, 3, 4] {
        add_user(&pool, user).await;
    }
    sqlx::raw_sql(
        "INSERT INTO gambling (slot, user_id) VALUES
             ('zayden', 1), ('zayden', 2), ('maria', 3);
         INSERT INTO guild_levels (slot, guild_id, user_id) VALUES
             ('zayden', 10, 1), ('zayden', 20, 1), ('zayden', 10, 2),
             ('zayden', 10, 3), ('zayden', 10, 4);",
    )
    .execute(&pool)
    .await
    .unwrap();

    let to_94 = migrator_to(94);
    to_94.run(&pool).await.unwrap();
    let zayden = |guild, user| ("zayden".to_owned(), guild, user);
    assert_eq!(gambling_members(&pool).await, [
        zayden(10, 1),
        zayden(10, 2),
        zayden(20, 1)
    ]);

    sqlx::query!("DELETE FROM guilds WHERE id = 20").execute(&pool).await.unwrap();
    assert_eq!(gambling_members(&pool).await, [zayden(10, 1), zayden(10, 2)]);

    sqlx::query!("DELETE FROM gambling WHERE slot = 'zayden' AND user_id = 1")
        .execute(&pool)
        .await
        .unwrap();
    assert_eq!(gambling_members(&pool).await, [zayden(10, 2)]);

    to_94.undo(&pool, 93).await.unwrap();
    let table = sqlx::query_scalar!(
        "SELECT to_regclass('public.gambling_guild_members')::text"
    )
    .fetch_one(&pool)
    .await
    .unwrap();
    assert_eq!(table, None);
}
