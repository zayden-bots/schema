use schema::migrator;
use sqlx::PgPool;
use sqlx::migrate::Migrator;

const LINKS: &str = "
    INSERT INTO users (id, username) VALUES (10, 'a'), (11, 'b');
    INSERT INTO jellyfin_users (user_id, jellyfin_user_id, jellyfin_username, streak_public)
    VALUES (10, 'ja', 'a', TRUE), (11, 'jb', 'b', FALSE);
";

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
    sqlx::query_scalar!("SELECT user_id FROM jellyfin_users WHERE streak_public")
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

    let choices = sqlx::query_scalar!(
        r#"SELECT concat_ws(' ', user_id, feature, allowed::text) AS "row!"
           FROM privacy_choices"#
    )
    .fetch_all(&pool)
    .await
    .unwrap();
    assert_eq!(choices, ["10 profile.jellyfin true"]);
    assert_eq!(public_streaks(&pool).await, Vec::<i64>::new());

    to_102.undo(&pool, 101).await.unwrap();
    assert_eq!(public_streaks(&pool).await, [10]);
}
