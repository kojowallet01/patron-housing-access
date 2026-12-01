-- Migration 002: Date of Birth
-- Description: Add date_of_birth field to students table
-- Date: 2024-10-15

-- Add date_of_birth column to students
ALTER TABLE students ADD COLUMN date_of_birth TEXT;
