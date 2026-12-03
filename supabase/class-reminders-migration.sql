-- Run this once in the Supabase SQL Editor to enable optional class SMS reminders.
-- Existing students remain opted out, and existing bookings start as pending.
alter table public.students
  add column if not exists class_reminders_opt_in integer not null default 0;

alter table public.class_bookings
  add column if not exists reminder_status text not null default 'pending',
  add column if not exists reminder_attempts integer not null default 0,
  add column if not exists reminder_last_attempt_at text;

create index if not exists idx_class_bookings_reminders
  on public.class_bookings (class_date, start_time_snapshot)
  where status = 'booked' and reminder_status in ('pending', 'failed', 'sending');
