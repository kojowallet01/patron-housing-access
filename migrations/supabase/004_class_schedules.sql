-- Migration 004: Class Schedules and Bookings (Supabase)
-- Description: Add class timetable, booking, and attendance tracking with stored functions
-- Date: 2024-10-15

-- Academic terms table
CREATE TABLE IF NOT EXISTS public.academic_terms (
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
CREATE TABLE IF NOT EXISTS public.class_schedules (
  id TEXT PRIMARY KEY,
  term_id TEXT NOT NULL REFERENCES public.academic_terms(id),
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
CREATE TABLE IF NOT EXISTS public.class_bookings (
  id TEXT PRIMARY KEY,
  class_id TEXT NOT NULL REFERENCES public.class_schedules(id),
  student_id TEXT NOT NULL REFERENCES public.students(id),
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
CREATE TABLE IF NOT EXISTS public.class_attendance (
  id TEXT PRIMARY KEY,
  booking_id TEXT NOT NULL UNIQUE REFERENCES public.class_bookings(id),
  class_id TEXT NOT NULL REFERENCES public.class_schedules(id),
  student_id TEXT NOT NULL REFERENCES public.students(id),
  class_date TEXT NOT NULL,
  status TEXT NOT NULL,
  verified_by TEXT NOT NULL,
  verified_at TEXT NOT NULL
);

-- Class notifications table
CREATE TABLE IF NOT EXISTS public.class_notifications (
  id TEXT PRIMARY KEY,
  booking_id TEXT NOT NULL REFERENCES public.class_bookings(id),
  student_id TEXT NOT NULL REFERENCES public.students(id),
  event TEXT NOT NULL,
  status TEXT NOT NULL,
  provider TEXT,
  provider_message_id TEXT,
  error TEXT,
  created_at TEXT NOT NULL
);

-- Create indexes for performance
CREATE UNIQUE INDEX IF NOT EXISTS idx_academic_terms_one_active
  ON public.academic_terms(campus) WHERE status = 'active';

CREATE INDEX IF NOT EXISTS idx_class_schedules_term_status
  ON public.class_schedules(term_id, status);

CREATE UNIQUE INDEX IF NOT EXISTS idx_class_bookings_one_active_per_date
  ON public.class_bookings(class_id, student_id, class_date) WHERE status = 'booked';

CREATE INDEX IF NOT EXISTS idx_class_bookings_campus_date
  ON public.class_bookings(class_date, status);

CREATE INDEX IF NOT EXISTS idx_class_bookings_student_date
  ON public.class_bookings(student_id, class_date);

CREATE INDEX IF NOT EXISTS idx_class_attendance_date_status
  ON public.class_attendance(class_date, status);

-- Enable Row Level Security
ALTER TABLE public.academic_terms ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.class_schedules ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.class_bookings ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.class_attendance ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.class_notifications ENABLE ROW LEVEL SECURITY;

-- Security: Revoke public access
REVOKE ALL ON TABLE public.academic_terms, public.class_schedules,
  public.class_bookings, public.class_attendance, public.class_notifications
  FROM anon, authenticated;

-- Security: Grant access to service role only
GRANT ALL ON TABLE public.academic_terms, public.class_schedules,
  public.class_bookings, public.class_attendance, public.class_notifications
  TO service_role;

-- Stored function for creating class bookings with validation
CREATE OR REPLACE FUNCTION public.create_class_booking(
  p_id TEXT,
  p_class_id TEXT,
  p_student_id TEXT,
  p_class_date TEXT,
  p_today TEXT,
  p_created_at TEXT
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_class public.class_schedules%ROWTYPE;
  v_term public.academic_terms%ROWTYPE;
  v_booking public.class_bookings%ROWTYPE;
  v_booked INTEGER;
BEGIN
  SELECT * INTO v_class FROM public.class_schedules WHERE id = p_class_id FOR UPDATE;
  IF NOT FOUND OR v_class.status <> 'published' THEN
    RAISE EXCEPTION 'Class is not open for booking';
  END IF;

  SELECT * INTO v_term FROM public.academic_terms WHERE id = v_class.term_id;
  IF NOT FOUND OR v_term.status <> 'active' THEN
    RAISE EXCEPTION 'Academic term is not active';
  END IF;

  IF p_class_date < p_today
    OR p_class_date < v_term.start_date
    OR p_class_date > v_term.end_date
    OR EXTRACT(DOW FROM p_class_date::DATE)::INTEGER <> v_class.day_of_week THEN
    RAISE EXCEPTION 'Class date is outside the schedule';
  END IF;

  SELECT COUNT(*) INTO v_booked FROM public.class_bookings
  WHERE class_id = p_class_id AND class_date = p_class_date AND status = 'booked';
  IF v_booked >= v_class.capacity THEN
    RAISE EXCEPTION 'Class is full';
  END IF;

  INSERT INTO public.class_bookings (
    id, class_id, student_id, campus, class_date, status,
    class_title_snapshot, description_snapshot, day_of_week_snapshot,
    start_time_snapshot, end_time_snapshot, classroom_snapshot,
    instructor_snapshot, created_at, updated_at
  ) VALUES (
    p_id, v_class.id, p_student_id, v_class.campus, p_class_date, 'booked',
    v_class.title, v_class.description, v_class.day_of_week,
    v_class.start_time, v_class.end_time, v_class.classroom,
    v_class.instructor, p_created_at, p_created_at
  ) RETURNING * INTO v_booking;

  RETURN TO_JSONB(v_booking);
END;
$$;

REVOKE ALL ON FUNCTION public.create_class_booking(TEXT, TEXT, TEXT, TEXT, TEXT, TEXT)
  FROM public, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.create_class_booking(TEXT, TEXT, TEXT, TEXT, TEXT, TEXT)
  TO service_role;

-- Stored function for registering student with class bookings
CREATE OR REPLACE FUNCTION public.register_student_with_class_bookings(
  p_student JSONB,
  p_bookings JSONB,
  p_today TEXT,
  p_current_time TEXT
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_student public.students%ROWTYPE;
  v_class public.class_schedules%ROWTYPE;
  v_term public.academic_terms%ROWTYPE;
  v_booking public.class_bookings%ROWTYPE;
  v_selected JSONB;
  v_date TEXT;
  v_booked INTEGER;
  v_created_bookings JSONB := '[]'::JSONB;
BEGIN
  IF JSONB_TYPEOF(p_bookings) <> 'array' OR JSONB_ARRAY_LENGTH(p_bookings) < 1 THEN
    RAISE EXCEPTION 'Select at least one valid class session to complete registration';
  END IF;

  INSERT INTO public.students (id, name, phone, purpose, date_of_birth, campus, created_at)
  VALUES (
    p_student->>'id', p_student->>'name', p_student->>'phone', p_student->>'purpose',
    p_student->>'date_of_birth', p_student->>'campus', p_student->>'created_at'
  ) RETURNING * INTO v_student;

  FOR v_selected IN SELECT value FROM JSONB_ARRAY_ELEMENTS(p_bookings)
  LOOP
    v_date := v_selected->>'class_date';
    SELECT * INTO v_class FROM public.class_schedules
    WHERE id = v_selected->>'class_id' AND campus = v_student.campus FOR UPDATE;
    IF NOT FOUND OR v_class.status <> 'published' THEN
      RAISE EXCEPTION 'Class is not open for booking';
    END IF;

    SELECT * INTO v_term FROM public.academic_terms
    WHERE id = v_class.term_id AND campus = v_student.campus;
    IF NOT FOUND OR v_term.status <> 'active' THEN
      RAISE EXCEPTION 'Academic term is not active';
    END IF;

    IF v_date < p_today
      OR v_date::DATE < v_term.start_date::DATE
      OR v_date::DATE > v_term.end_date::DATE
      OR EXTRACT(DOW FROM v_date::DATE)::INTEGER <> v_class.day_of_week THEN
      RAISE EXCEPTION 'Class date is outside the schedule';
    END IF;
    IF v_date = p_today AND p_current_time >= v_class.end_time THEN
      RAISE EXCEPTION 'This class session has already ended and cannot be booked';
    END IF;

    SELECT COUNT(*) INTO v_booked FROM public.class_bookings
    WHERE class_id = v_class.id AND class_date = v_date AND status = 'booked';
    IF v_booked >= v_class.capacity THEN
      RAISE EXCEPTION 'Class is full';
    END IF;

    INSERT INTO public.class_bookings (
      id, class_id, student_id, campus, class_date, status,
      class_title_snapshot, description_snapshot, day_of_week_snapshot,
      start_time_snapshot, end_time_snapshot, classroom_snapshot,
      instructor_snapshot, created_at, updated_at
    ) VALUES (
      v_selected->>'id', v_class.id, v_student.id, v_student.campus, v_date, 'booked',
      v_class.title, v_class.description, v_class.day_of_week,
      v_class.start_time, v_class.end_time, v_class.classroom,
      v_class.instructor, v_student.created_at, v_student.created_at
    ) RETURNING * INTO v_booking;
    v_created_bookings := v_created_bookings || JSONB_BUILD_ARRAY(TO_JSONB(v_booking));
  END LOOP;

  RETURN JSONB_BUILD_OBJECT('student', TO_JSONB(v_student), 'bookings', v_created_bookings);
END;
$$;

REVOKE ALL ON FUNCTION public.register_student_with_class_bookings(JSONB, JSONB, TEXT, TEXT)
  FROM public, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.register_student_with_class_bookings(JSONB, JSONB, TEXT, TEXT)
  TO service_role;
