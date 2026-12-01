# Database migrations

This directory contains schema migrations for SQLite and Supabase. The Node.js
runner applies SQLite migrations only. Supabase migrations must be reviewed and
run manually, in version order, from the Supabase SQL Editor.

## SQLite

Use the local SQLite database configured by `DB_PATH`, or `aifsp.db` in the
repository root when `DB_PATH` is unset:

```powershell
npm run migrate:status
npm run migrate
```

Migrations are applied in numeric filename order and recorded in
`schema_migrations`. Each SQLite migration runs transactionally. Existing
columns are skipped only when an `ALTER TABLE ... ADD COLUMN` statement reports
that the column is already present; other SQL errors stop the migration.

Do not use the SQLite runner against Supabase. It refuses to run when
`SUPABASE_URL` or `SUPABASE_SERVICE_KEY` is set, to avoid accidentally
modifying a local database while production credentials are configured.

## Supabase

The Supabase SQL files are not run by the Node.js migration runner. Review each
file in `supabase/` and execute it in order using the Supabase SQL Editor. Do
not paste service-role keys into SQL or source files.

The included migration set contains versions 001 through 004. Apply these only
when the corresponding schema changes are not already present in the target
database. The SQL uses `IF NOT EXISTS` where supported, but does not provide an
automated migration-history table for Supabase.

## Adding a migration

Create a matching numbered SQL file in both `sqlite/` and `supabase/`, with the
database-specific syntax required by each engine. Test SQLite changes using a
temporary database before using a development database, and manually review
the Supabase SQL before applying it to production.
