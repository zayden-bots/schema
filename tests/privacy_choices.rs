use schema::migrator;
use sqlx::migrate::Migrator;
use sqlx::{PgPool, Row};

const LINKS: &str = "
    INSERT INTO users (id, username) VALUES (10, 'a'), (11, 'b');
    INSERT INTO jellyfin_users (user_id, jellyfin_user_id, jellyfin_username, streak_public)
    VALUES (10, 'ja', 'a', TRUE), (11, 'jb', 'b', FALSE);
";

const WATCH_TRIVIA: &str = r#"
    INSERT INTO users (id, username) VALUES (10, 'a');
    INSERT INTO guilds (id) VALUES (1);
    INSERT INTO stat_values (stat, slot, guild_id, user_id, period, bucket, value)
    VALUES ('jellyfin.trivia', 'zayden', 1, 10, 'all', '-infinity', 5),
           ('jellyfin.trivia.correct', 'zayden', 1, 10, 'all', '-infinity', 5),
           ('jellyfin.trivia.played', 'zayden', 1, 10, 'all', '-infinity', 5),
           ('jellyfin.guess', 'zayden', 1, 10, 'all', '-infinity', 5),
           ('jellyfin.guess.played', 'zayden', 1, 10, 'all', '-infinity', 5),
           ('party.trivia', 'zayden', 1, 10, 'all', '-infinity', 5),
           ('jellyfin.trivia', 'zayden', 1, 10, 'week', '2026-12-21', 5);
    INSERT INTO jellyfin_game_rounds
        (guild_id, channel_id, game, kind, answer, choices, started_by, expires_at)
    VALUES (1, 70, 'guess', 'visual', 'a', NULL, 10, now()),
           (1, 70, 'trivia', 'year', 'a', '["a", "b"]', 10, now());
    INSERT INTO privacy_choices (user_id, feature, allowed)
    VALUES (10, 'jellyfin.trivia', TRUE), (10, 'profile.jellyfin', TRUE);
"#;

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

async fn public_streaks(pool: &PgPool) -> Vec<i64> {
    sqlx::raw_sql(
        "SELECT user_id FROM jellyfin_users WHERE streak_public ORDER BY user_id",
    )
    .fetch_all(pool)
    .await
    .unwrap()
    .iter()
    .map(|row| row.get(0))
    .collect()
}

async fn privacy_choices(pool: &PgPool) -> Vec<String> {
    sqlx::query_scalar!(
        r#"SELECT concat_ws(' ', user_id, feature, allowed::text) AS "row!"
           FROM privacy_choices ORDER BY user_id, feature"#
    )
    .fetch_all(pool)
    .await
    .unwrap()
}

async fn old_columns(pool: &PgPool) -> Vec<String> {
    sqlx::query_scalar!(
        r#"SELECT concat_ws(' ', table_name, column_name, data_type, is_nullable,
                            column_default) AS "column!"
           FROM information_schema.columns
           WHERE table_schema = 'public'
             AND (table_name, column_name) IN
                 (('jellyfin_users', 'streak_public'), ('jellyfin_game_rounds', 'choices'))
           ORDER BY table_name, column_name"#
    )
    .fetch_all(pool)
    .await
    .unwrap()
}

#[sqlx::test(migrations = false)]
async fn public_streaks_become_choices_and_back(pool: PgPool) {
    migrator_to(101).run(&pool).await.unwrap();
    sqlx::raw_sql(LINKS).execute(&pool).await.unwrap();

    let to_102 = migrator_to(102);
    to_102.run(&pool).await.unwrap();

    assert_eq!(privacy_choices(&pool).await, ["10 profile.jellyfin true"]);
    assert_eq!(public_streaks(&pool).await, Vec::<i64>::new());

    to_102.undo(&pool, 101).await.unwrap();
    assert_eq!(public_streaks(&pool).await, [10]);
}

#[sqlx::test(migrations = false)]
async fn dropping_the_streak_column_keeps_the_choice(pool: PgPool) {
    migrator_to(101).run(&pool).await.unwrap();
    sqlx::raw_sql(LINKS).execute(&pool).await.unwrap();

    let to_106 = migrator_to(106);
    to_106.run(&pool).await.unwrap();

    assert_eq!(old_columns(&pool).await, Vec::<String>::new());
    assert_eq!(privacy_choices(&pool).await, ["10 profile.jellyfin true"]);

    to_106.undo(&pool, 105).await.unwrap();
    assert_eq!(old_columns(&pool).await, [
        "jellyfin_game_rounds choices jsonb YES",
        "jellyfin_users streak_public boolean NO false",
    ]);
    assert_eq!(public_streaks(&pool).await, Vec::<i64>::new());

    to_106.undo(&pool, 101).await.unwrap();
    assert_eq!(public_streaks(&pool).await, [10]);

    to_106.run(&pool).await.unwrap();
    assert_eq!(old_columns(&pool).await, Vec::<String>::new());
    assert_eq!(privacy_choices(&pool).await, ["10 profile.jellyfin true"]);
}

#[sqlx::test(migrations = false)]
async fn only_old_watch_trivia_is_removed(pool: PgPool) {
    migrator_to(105).run(&pool).await.unwrap();
    sqlx::raw_sql(WATCH_TRIVIA).execute(&pool).await.unwrap();

    migrator_to(106).run(&pool).await.unwrap();

    let stats = sqlx::query_scalar!("SELECT stat FROM stat_values ORDER BY stat")
        .fetch_all(&pool)
        .await
        .unwrap();
    assert_eq!(stats, ["jellyfin.guess", "jellyfin.guess.played", "party.trivia"]);

    let games =
        sqlx::query_scalar!("SELECT game FROM jellyfin_game_rounds ORDER BY game")
            .fetch_all(&pool)
            .await
            .unwrap();
    assert_eq!(games, ["guess"]);

    assert_eq!(privacy_choices(&pool).await, [
        "10 jellyfin.trivia true",
        "10 profile.jellyfin true",
    ]);
}
