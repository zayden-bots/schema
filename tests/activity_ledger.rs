use schema::migrator;
use sqlx::PgPool;
use sqlx::migrate::Migrator;

const TOTALS: &str = "
    INSERT INTO guilds (id) VALUES (1);
    INSERT INTO users (id, username) VALUES (10, 'u');
    INSERT INTO stat_values (stat, slot, guild_id, user_id, period, bucket, value)
    VALUES ('arcade.pie', 'zayden', 1, 10, 'all', '-infinity', 7),
           ('arcade.pie', 'zayden', 1, 10, 'week', '2026-12-21', 4),
           ('arcade.pie.best', 'zayden', 1, 10, 'all', '-infinity', 3),
           ('gambling.higherlower', 'zayden', 0, 10, 'all', '-infinity', 9),
           ('jellyfin.quiz', 'zayden', 1, 10, 'all', '-infinity', 0);
    INSERT INTO guild_levels
        (slot, guild_id, user_id, total_xp, xp, level, message_count)
    VALUES ('zayden', 1, 10, 350, 97, 2, 20);
    INSERT INTO gold_stars
        (slot, id, number_of_stars, given_stars, received_stars, last_free_star)
    VALUES ('zayden', 10, 1, 2, 0, now());
    INSERT INTO counting_channels (channel_id, guild_id, slot) VALUES (100, 1, 'zayden');
    INSERT INTO counting_user_stats (channel_id, user_id, guild_id, correct, ranked)
    VALUES (100, 10, 1, 5, 4);";

const GUILD_LEDGERS: &str = "
    INSERT INTO guilds (id) VALUES (1), (2);
    INSERT INTO activity_log (guild_id, slot, user_id, stat, key, kind, amount)
    VALUES (0, 'zayden', 10, 's', 'k', 'counter', 1),
           (1, 'zayden', 10, 's', 'k', 'counter', 1),
           (2, 'zayden', 10, 's', 'k', 'counter', 1);
    INSERT INTO activity_days (guild_id, slot, stat, day, user_id, kind, value)
    VALUES (0, 'zayden', 's', '2026-12-25', 10, 'counter', 1),
           (1, 'zayden', 's', '2026-12-25', 10, 'counter', 1),
           (2, 'zayden', 's', '2026-12-25', 10, 'counter', 1);";

const CHANNEL_DAYS: &str = "
    INSERT INTO guilds (id) VALUES (1);
    INSERT INTO counting_channels (channel_id, guild_id, slot)
    VALUES (100, 1, 'zayden'), (101, 1, 'zayden');
    INSERT INTO activity_days
        (guild_id, slot, stat, day, user_id, channel_id, kind, value)
    VALUES (1, 'zayden', 's', '2026-12-25', 10, 0, 'counter', 1),
           (1, 'zayden', 's', '2026-12-25', 10, 100, 'counter', 1),
           (1, 'zayden', 's', '2026-12-25', 10, 101, 'counter', 1);";

const GUILD_STATS: &str = "
    INSERT INTO guilds (id) VALUES (1);
    INSERT INTO stat_values (stat, slot, guild_id, user_id, period, bucket, value)
    VALUES ('s', 'zayden', 0, 10, 'all', '-infinity', 1),
           ('s', 'zayden', 1, 10, 'all', '-infinity', 1);";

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

async fn delete_guild(pool: &PgPool, id: i64) {
    sqlx::query!("DELETE FROM guilds WHERE id = $1", id)
        .execute(pool)
        .await
        .unwrap();
}

#[sqlx::test(migrations = false)]
async fn totals_become_opening_balances(pool: PgPool) {
    migrator_to(106).run(&pool).await.unwrap();
    sqlx::raw_sql(TOTALS).execute(&pool).await.unwrap();

    migrator_to(107).run(&pool).await.unwrap();

    let days = sqlx::query_scalar!(
        r#"SELECT concat_ws(' ', guild_id, slot, stat, day, user_id, channel_id, kind,
                  value) AS "row!"
           FROM activity_days ORDER BY stat COLLATE "C""#
    )
    .fetch_all(&pool)
    .await
    .unwrap();
    assert_eq!(days, [
        "1 zayden arcade.pie -infinity 10 0 counter 7",
        "1 zayden arcade.pie.best -infinity 10 0 max 3",
        "1 zayden counting.counts -infinity 10 100 counter 5",
        "1 zayden counting.ranked -infinity 10 100 counter 4",
        "0 zayden gambling.higherlower -infinity 10 0 max 9",
        "0 zayden gold_star.given -infinity 10 0 counter 2",
        "1 zayden levels.messages -infinity 10 0 counter 20",
        "1 zayden levels.xp -infinity 10 0 counter 350",
    ]);

    let logged = sqlx::query_scalar!(r#"SELECT count(*) AS "n!" FROM activity_log"#)
        .fetch_one(&pool)
        .await
        .unwrap();
    assert_eq!(logged, 0);
}

#[sqlx::test(migrations = false)]
async fn deleting_a_guild_clears_its_ledger(pool: PgPool) {
    migrator_to(107).run(&pool).await.unwrap();
    sqlx::raw_sql(GUILD_LEDGERS).execute(&pool).await.unwrap();

    delete_guild(&pool, 1).await;

    let log =
        sqlx::query_scalar!("SELECT guild_id FROM activity_log ORDER BY guild_id")
            .fetch_all(&pool)
            .await
            .unwrap();
    assert_eq!(log, [0, 2]);

    let days =
        sqlx::query_scalar!("SELECT guild_id FROM activity_days ORDER BY guild_id")
            .fetch_all(&pool)
            .await
            .unwrap();
    assert_eq!(days, [0, 2]);
}

#[sqlx::test(migrations = false)]
async fn deleting_a_counting_channel_clears_its_days(pool: PgPool) {
    migrator_to(107).run(&pool).await.unwrap();
    sqlx::raw_sql(CHANNEL_DAYS).execute(&pool).await.unwrap();

    sqlx::query!("DELETE FROM counting_channels WHERE channel_id = 100")
        .execute(&pool)
        .await
        .unwrap();

    let channels = sqlx::query_scalar!(
        "SELECT channel_id FROM activity_days ORDER BY channel_id"
    )
    .fetch_all(&pool)
    .await
    .unwrap();
    assert_eq!(channels, [0, 101]);
}

#[sqlx::test(migrations = false)]
async fn the_ledger_rolls_back_and_reapplies(pool: PgPool) {
    let to_107 = migrator_to(107);
    to_107.run(&pool).await.unwrap();
    to_107.undo(&pool, 106).await.unwrap();

    let tables = sqlx::query_scalar!(
        r#"SELECT concat_ws(' ', to_regclass('activity_log'),
                  to_regclass('activity_days')) AS "row!""#
    )
    .fetch_one(&pool)
    .await
    .unwrap();
    assert_eq!(tables, "");

    sqlx::raw_sql(GUILD_STATS).execute(&pool).await.unwrap();
    delete_guild(&pool, 1).await;
    let guilds = sqlx::query_scalar!("SELECT guild_id FROM stat_values")
        .fetch_all(&pool)
        .await
        .unwrap();
    assert_eq!(guilds, [0]);

    to_107.run(&pool).await.unwrap();
}
