use sqlx::migrate::Migrator;

pub static MIGRATOR: Migrator = sqlx::migrate!();

#[must_use]
pub fn migrator() -> Migrator {
    let mut migrator = Migrator {
        migrations: MIGRATOR.migrations.clone(),
        create_schemas: MIGRATOR.create_schemas.clone(),
        table_name: MIGRATOR.table_name.clone(),
        ..Migrator::DEFAULT
    };
    migrator.set_ignore_missing(true);
    migrator
}
