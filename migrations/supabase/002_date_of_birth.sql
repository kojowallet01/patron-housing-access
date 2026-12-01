-- Migration 002: Date of Birth (Supabase)
-- Description: Add date_of_birth field to students table
-- Date: 2024-10-15

-- Add date_of_birth column to students
ALTER TABLE public.students ADD COLUMN IF NOT EXISTS date_of_birth TEXT;
