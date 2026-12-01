#!/usr/bin/env node

/**
 * Database Migration Runner for AIFSP
 *
 * Applies SQLite database migrations in sequence.
 *
 * Usage:
 *   node migrations/run-migrations.js                    # Run all pending migrations
 *   node migrations/run-migrations.js --status           # Check migration status
 *   node migrations/run-migrations.js --version 004      # Run specific migration
 */

import { readFileSync, readdirSync, existsSync } from 'fs';
import { join, dirname } from 'path';
import { fileURLToPath } from 'url';
import Database from 'better-sqlite3';

const __filename = fileURLToPath(import.meta.url);
const __dirname = dirname(__filename);

// Configuration
const SQLITE_DB_PATH = process.env.DB_PATH || join(__dirname, '..', 'aifsp.db');
const SUPABASE_URL = process.env.SUPABASE_URL || '';
const SUPABASE_SERVICE_KEY = process.env.SUPABASE_SERVICE_KEY || '';

// Parse command line arguments
const args = process.argv.slice(2);
const IS_STATUS_CHECK = args.includes('--status');
const versionArgument = args.find(arg => arg.startsWith('--version'));
const SPECIFIC_VERSION = versionArgument?.includes('=')
  ? versionArgument.split('=')[1]
  : args[args.indexOf('--version') + 1];

// Color codes for terminal output
const colors = {
  reset: '\x1b[0m',
  bright: '\x1b[1m',
  green: '\x1b[32m',
  yellow: '\x1b[33m',
  red: '\x1b[31m',
  cyan: '\x1b[36m',
  gray: '\x1b[90m'
};

function log(message, color = 'reset') {
  console.log(`${colors[color]}${message}${colors.reset}`);
}

function logSection(title) {
  console.log('\n' + '='.repeat(70));
  log(title, 'bright');
  console.log('='.repeat(70));
}

// Initialize database connection
let db = null;

function initDatabase() {
  log('🔗 Connecting to SQLite...', 'cyan');
  db = new Database(SQLITE_DB_PATH);
  db.pragma('journal_mode = WAL');
  db.pragma('foreign_keys = ON');
  log(`✅ Connected to SQLite: ${SQLITE_DB_PATH}`, 'green');
}

// Create migrations tracking table
async function createMigrationsTable() {
  log('📋 Checking migrations tracking table...', 'gray');

  db.prepare(`
    CREATE TABLE IF NOT EXISTS schema_migrations (
      version TEXT PRIMARY KEY,
      name TEXT NOT NULL,
      applied_at TEXT NOT NULL
    )
  `).run();

  log('✅ Migrations table ready', 'green');
}

// Get list of applied migrations
async function getAppliedMigrations() {
  return db.prepare('SELECT * FROM schema_migrations ORDER BY version').all();
}

// Get list of migration files
function getMigrationFiles() {
  const migrationsDir = join(__dirname, 'sqlite');

  if (!existsSync(migrationsDir)) {
    log(`❌ Migrations directory not found: ${migrationsDir}`, 'red');
    return [];
  }

  const files = readdirSync(migrationsDir)
    .filter(f => f.endsWith('.sql'))
    .sort();

  return files.map(file => {
    const match = file.match(/^(\d+)_(.+)\.sql$/);
    if (!match) return null;

    return {
      version: match[1],
      name: match[2],
      filename: file,
      path: join(migrationsDir, file)
    };
  }).filter(Boolean);
}

// Execute SQL migration
async function executeMigration(migration) {
  log(`\n🔄 Applying migration ${migration.version}: ${migration.name}`, 'cyan');

  const sql = readFileSync(migration.path, 'utf-8');

  try {
    const statements = sql
      .replace(/^\s*--.*$/gm, '')
      .split(';')
      .map(statement => statement.trim())
      .filter(Boolean);

    const applyStatements = db.transaction(() => {
      for (const statement of statements) {
        try {
          db.exec(statement);
        } catch (error) {
          if (
            /^ALTER\s+TABLE\b[\s\S]*\bADD\s+COLUMN\b/i.test(statement) &&
            /duplicate column name:/i.test(error.message)
          ) {
            log('  ℹ️  Skipping column already present', 'gray');
            continue;
          }
          throw error;
        }
      }
      db.prepare(`
        INSERT INTO schema_migrations (version, name, applied_at)
        VALUES (?, ?, ?)
      `).run(migration.version, migration.name, new Date().toISOString());
    });

    applyStatements();

    log(`✅ Migration ${migration.version} applied successfully`, 'green');
    return true;
  } catch (error) {
    log(`❌ Migration ${migration.version} failed: ${error.message}`, 'red');

    throw error;
  }
}

// Display migration status
async function displayStatus() {
  logSection('📊 MIGRATION STATUS');

  const appliedMigrations = await getAppliedMigrations();
  const appliedVersions = new Set(appliedMigrations.map(m => m.version));
  const allMigrations = getMigrationFiles();

  log('\nDatabase: SQLite (Local)', 'cyan');
  log(`Total Migrations: ${allMigrations.length}`, 'cyan');
  log(`Applied: ${appliedMigrations.length}`, 'green');
  log(`Pending: ${allMigrations.length - appliedMigrations.length}`, 'yellow');

  console.log('\nMigrations:');
  console.log('─'.repeat(70));

  for (const migration of allMigrations) {
    const isApplied = appliedVersions.has(migration.version);
    const status = isApplied ? '✅' : '❌';
    const color = isApplied ? 'green' : 'yellow';
    const appliedAt = isApplied
      ? appliedMigrations.find(m => m.version === migration.version)?.applied_at
      : 'Pending';

    log(`${status} ${migration.version} - ${migration.name.padEnd(30)} ${appliedAt}`, color);
  }

  console.log('─'.repeat(70) + '\n');
}

// Main migration runner
async function runMigrations() {
  try {
    logSection('🚀 AIFSP DATABASE MIGRATION RUNNER');

    if (SUPABASE_URL || SUPABASE_SERVICE_KEY) {
      throw new Error(
        'This runner supports SQLite only. Apply migrations/supabase/*.sql manually in Supabase SQL Editor.'
      );
    }

    initDatabase();
    await createMigrationsTable();

    if (IS_STATUS_CHECK) {
      await displayStatus();
      process.exit(0);
    }

    const appliedMigrations = await getAppliedMigrations();
    const appliedVersions = new Set(appliedMigrations.map(m => m.version));
    let allMigrations = getMigrationFiles();

    // Filter to specific version if requested
    if (SPECIFIC_VERSION) {
      allMigrations = allMigrations.filter(m => m.version === SPECIFIC_VERSION);
      if (allMigrations.length === 0) {
        log(`❌ Migration ${SPECIFIC_VERSION} not found`, 'red');
        process.exit(1);
      }
    }

    const pendingMigrations = allMigrations.filter(m => !appliedVersions.has(m.version));

    if (pendingMigrations.length === 0) {
      log('\n✅ All migrations are already applied!', 'green');
      await displayStatus();
      process.exit(0);
    }

    log(`\n📝 Found ${pendingMigrations.length} pending migration(s)`, 'cyan');

    // Apply migrations
    let successCount = 0;
    let failCount = 0;

    for (const migration of pendingMigrations) {
      try {
        await executeMigration(migration);
        successCount++;
      } catch (error) {
        log(`\n❌ Migration ${migration.version} failed:`, 'red');
        log(error.message, 'red');
        failCount++;

        // Stop on first failure
        break;
      }
    }

    // Summary
    logSection('📊 MIGRATION SUMMARY');
    log(`✅ Successful: ${successCount}`, 'green');
    if (failCount > 0) {
      log(`❌ Failed: ${failCount}`, 'red');
    }

    if (failCount === 0) {
      log('\n🎉 All migrations completed successfully!', 'green');
      await displayStatus();
      process.exit(0);
    } else {
      log('\n⚠️  Some migrations failed. Please fix errors and try again.', 'yellow');
      process.exit(1);
    }

  } catch (error) {
    log('\n❌ Migration runner failed:', 'red');
    log(error.message, 'red');
    console.error(error);
    process.exit(1);
  } finally {
    if (db) {
      db.close();
    }
  }
}

// Run migrations
runMigrations();
