-- Migration 001: Initial Schema (Supabase)
-- Description: Create base tables for AIFSP system with RLS
-- Date: 2024-10-15

-- Settings table for system configuration
CREATE TABLE IF NOT EXISTS public.settings (
  key TEXT PRIMARY KEY,
  value TEXT NOT NULL
);

-- Students table for visitor registration
CREATE TABLE IF NOT EXISTS public.students (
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
CREATE TABLE IF NOT EXISTS public.access_tokens (
  id TEXT PRIMARY KEY,
  student_id TEXT NOT NULL REFERENCES public.students(id),
  campus TEXT NOT NULL DEFAULT 'TESANO CAMPUS',
  token TEXT NOT NULL,
  valid_date TEXT NOT NULL,
  created_at TEXT NOT NULL,
  used_at TEXT NOT NULL,
  verified_at TEXT
);

-- Sessions table for authentication
CREATE TABLE IF NOT EXISTS public.sessions (
  id TEXT PRIMARY KEY,
  role TEXT NOT NULL,
  campus TEXT NOT NULL,
  is_super_admin BOOLEAN NOT NULL DEFAULT FALSE,
  created_at TEXT NOT NULL,
  expires_at TEXT NOT NULL
);

-- Feedback table for visitor feedback
CREATE TABLE IF NOT EXISTS public.feedback (
  id TEXT PRIMARY KEY,
  student_id TEXT REFERENCES public.students(id),
  phone TEXT,
  campus TEXT NOT NULL DEFAULT 'TESANO CAMPUS',
  rating INTEGER NOT NULL,
  category TEXT,
  comment TEXT,
  created_at TEXT NOT NULL
);

-- Create indexes for performance
CREATE INDEX IF NOT EXISTS idx_students_campus ON public.students(campus);
CREATE INDEX IF NOT EXISTS idx_access_tokens_campus ON public.access_tokens(campus);
CREATE INDEX IF NOT EXISTS idx_access_tokens_student ON public.access_tokens(student_id);
CREATE INDEX IF NOT EXISTS idx_access_tokens_token ON public.access_tokens(token, valid_date);
CREATE INDEX IF NOT EXISTS idx_sessions_expires ON public.sessions(expires_at);
CREATE INDEX IF NOT EXISTS idx_feedback_campus ON public.feedback(campus);

-- Enable Row Level Security
ALTER TABLE public.settings ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.students ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.access_tokens ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.sessions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.feedback ENABLE ROW LEVEL SECURITY;

-- Security: Revoke public access
REVOKE ALL ON TABLE public.settings, public.students, public.access_tokens,
  public.sessions, public.feedback FROM anon, authenticated;

-- Security: Grant access to service role only
GRANT ALL ON TABLE public.settings, public.students, public.access_tokens,
  public.sessions, public.feedback TO service_role;
