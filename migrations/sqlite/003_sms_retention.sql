-- Migration 003: SMS and Retention Features
-- Description: Add SMS logging and retention campaign tables
-- Date: 2024-10-15

-- SMS logs table for tracking all SMS messages
CREATE TABLE IF NOT EXISTS sms_logs (
  id TEXT PRIMARY KEY,
  campus TEXT NOT NULL,
  recipient_name TEXT,
  recipient_phone_masked TEXT NOT NULL,
  recipient_id TEXT,
  provider TEXT,
  provider_message_id TEXT,
  status TEXT NOT NULL,
  delivery_status TEXT,
  source TEXT NOT NULL,
  error TEXT,
  created_at TEXT NOT NULL
);

-- Retention schedules for automated campaigns
CREATE TABLE IF NOT EXISTS retention_schedules (
  id TEXT PRIMARY KEY,
  campus TEXT NOT NULL,
  run_at TEXT NOT NULL,
  status TEXT NOT NULL,
  templates TEXT NOT NULL,
  recipient_ids TEXT NOT NULL DEFAULT '[]',
  cooldown_days INTEGER NOT NULL,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL,
  result TEXT
);

-- Add SMS opt-out column to students
ALTER TABLE students ADD COLUMN sms_opt_out INTEGER NOT NULL DEFAULT 0;

-- Create indexes for performance
CREATE INDEX IF NOT EXISTS idx_sms_logs_campus_created ON sms_logs(campus, created_at);
CREATE INDEX IF NOT EXISTS idx_sms_logs_recipient_created ON sms_logs(recipient_id, created_at);
CREATE INDEX IF NOT EXISTS idx_sms_logs_provider_message_id ON sms_logs(provider_message_id);
CREATE INDEX IF NOT EXISTS idx_retention_schedules_status_run_at ON retention_schedules(status, run_at);
