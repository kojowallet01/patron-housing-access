-- Migration 004: Class Schedules and Bookings
-- Description: Add class timetable, booking, and attendance tracking
-- Date: 2024-10-15

-- Academic terms table
CREATE TABLE IF NOT EXISTS academic_terms (
  id TEXT PRIMARY KEY,
  campus TEXT NOT NULL,
  name TEXT NOT NULL,
  start_date TEXT NOT NULL,
  end_date TEXT NOT NULL,
  status TEXT NOT NULL DEFAULT 'inactive',
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL
);

-- Class schedules table
CREATE TABLE IF NOT EXISTS class_schedules (
  id TEXT PRIMARY KEY,
  term_id TEXT NOT NULL REFERENCES academic_terms(id),
  campus TEXT NOT NULL,
  title TEXT NOT NULL,
  description TEXT NOT NULL DEFAULT '',
  day_of_week INTEGER NOT NULL,
  start_time TEXT NOT NULL,
  end_time TEXT NOT NULL,
  classroom TEXT NOT NULL,
  capacity INTEGER NOT NULL,
  instructor TEXT NOT NULL DEFAULT '',
  status TEXT NOT NULL DEFAULT 'draft',
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL
);

-- Class bookings table
CREATE TABLE IF NOT EXISTS class_bookings (
  id TEXT PRIMARY KEY,
  class_id TEXT NOT NULL REFERENCES class_schedules(id),
  student_id TEXT NOT NULL REFERENCES students(id),
  campus TEXT NOT NULL,
  class_date TEXT NOT NULL,
  status TEXT NOT NULL DEFAULT 'booked',
  class_title_snapshot TEXT NOT NULL,
  description_snapshot TEXT NOT NULL DEFAULT '',
  day_of_week_snapshot INTEGER NOT NULL,
  start_time_snapshot TEXT NOT NULL,
  end_time_snapshot TEXT NOT NULL,
  classroom_snapshot TEXT NOT NULL,
  instructor_snapshot TEXT NOT NULL DEFAULT '',
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL,
  calendar_added_at TEXT
);

-- Class attendance table
CREATE TABLE IF NOT EXISTS class_attendance (
  id TEXT PRIMARY KEY,
  booking_id TEXT NOT NULL UNIQUE REFERENCES class_bookings(id),
  class_id TEXT NOT NULL REFERENCES class_schedules(id),
  student_id TEXT NOT NULL REFERENCES students(id),
  class_date TEXT NOT NULL,
  status TEXT NOT NULL,
  verified_by TEXT NOT NULL,
  verified_at TEXT NOT NULL
);

-- Class notifications table
CREATE TABLE IF NOT EXISTS class_notifications (
  id TEXT PRIMARY KEY,
  booking_id TEXT NOT NULL REFERENCES class_bookings(id),
  student_id TEXT NOT NULL REFERENCES students(id),
  event TEXT NOT NULL,
  status TEXT NOT NULL,
  provider TEXT,
  provider_message_id TEXT,
  error TEXT,
  created_at TEXT NOT NULL
);

-- Create indexes for performance
CREATE UNIQUE INDEX IF NOT EXISTS idx_academic_terms_one_active
  ON academic_terms(campus) WHERE status = 'active';

CREATE INDEX IF NOT EXISTS idx_class_schedules_term_status
  ON class_schedules(term_id, status);

CREATE UNIQUE INDEX IF NOT EXISTS idx_class_bookings_one_active_per_date
  ON class_bookings(class_id, student_id, class_date) WHERE status = 'booked';

CREATE INDEX IF NOT EXISTS idx_class_bookings_campus_date
  ON class_bookings(class_date, status);

CREATE INDEX IF NOT EXISTS idx_class_bookings_student_date
  ON class_bookings(student_id, class_date);

CREATE INDEX IF NOT EXISTS idx_class_attendance_date_status
  ON class_attendance(class_date, status);
