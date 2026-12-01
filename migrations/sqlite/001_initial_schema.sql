-- Migration 001: Initial Schema
-- Description: Create base tables for AIFSP system
-- Date: 2024-10-15

-- Settings table for system configuration
CREATE TABLE IF NOT EXISTS settings (
  key TEXT PRIMARY KEY,
  value TEXT NOT NULL
);

-- Students table for visitor registration
CREATE TABLE IF NOT EXISTS students (
  id TEXT PRIMARY KEY,
  name TEXT NOT NULL,
  phone TEXT NOT NULL,
  purpose TEXT NOT NULL,
  campus TEXT NOT NULL DEFAULT 'TESANO CAMPUS',
  created_at TEXT NOT NULL,
  flagged INTEGER NOT NULL DEFAULT 0,
  flag_note TEXT,
  UNIQUE(phone, campus)
);

-- Access tokens for daily visitor access
CREATE TABLE IF NOT EXISTS access_tokens (
  id TEXT PRIMARY KEY,
  student_id TEXT NOT NULL,
  campus TEXT NOT NULL DEFAULT 'TESANO CAMPUS',
  token TEXT NOT NULL,
  valid_date TEXT NOT NULL,
  created_at TEXT NOT NULL,
  used_at TEXT NOT NULL,
  verified_at TEXT,
  FOREIGN KEY(student_id) REFERENCES students(id)
);

-- Sessions table for authentication
CREATE TABLE IF NOT EXISTS sessions (
  id TEXT PRIMARY KEY,
  role TEXT NOT NULL,
  campus TEXT NOT NULL,
  is_super_admin INTEGER NOT NULL DEFAULT 0,
  created_at TEXT NOT NULL,
  expires_at TEXT NOT NULL
);

-- Feedback table for visitor feedback
CREATE TABLE IF NOT EXISTS feedback (
  id TEXT PRIMARY KEY,
  student_id TEXT,
  phone TEXT,
  campus TEXT NOT NULL DEFAULT 'TESANO CAMPUS',
  rating INTEGER NOT NULL,
  category TEXT,
  comment TEXT,
  created_at TEXT NOT NULL
);

-- Create indexes for performance
CREATE INDEX IF NOT EXISTS idx_students_campus ON students(campus);
CREATE INDEX IF NOT EXISTS idx_access_tokens_campus ON access_tokens(campus);
CREATE INDEX IF NOT EXISTS idx_access_tokens_student ON access_tokens(student_id);
CREATE INDEX IF NOT EXISTS idx_access_tokens_token ON access_tokens(token, valid_date);
CREATE INDEX IF NOT EXISTS idx_sessions_expires ON sessions(expires_at);
CREATE INDEX IF NOT EXISTS idx_feedback_campus ON feedback(campus);
