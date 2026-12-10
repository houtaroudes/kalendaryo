-- Let the public booking flow see WHICH slots are taken, without ever seeing WHO
-- booked them.
--
-- The bug: the public flow called takenOn(), which selects from public.bookings.
-- Anon has no select policy on that table, so the query returned zero rows and
-- every slot looked free. The real booking was still protected by the unique
-- index on starts_at, so the clash only surfaced as an error on the last step.
--
-- The constraint: row level security is per ROW, not per column. Adding a plain
-- anon select policy would expose customer_name, customer_email and
-- customer_phone for every booking, because the policy cannot hide columns.
--
-- The fix: take back anon's table wide select and hand back only the three
-- columns the slot engine needs, then allow anon to see confirmed rows only.
-- This is the canonical approach and avoids a security definer view, which
-- Supabase flags as an error because it runs with the owner's privileges.

-- Supabase grants anon select on the whole table by default, so that has to go
-- before the narrow grant means anything.
revoke select on public.bookings from anon;

grant select (starts_at, duration_minutes, status) on public.bookings to anon;

-- Confirmed rows only: a cancelled booking must free its slot again.
drop policy if exists "anyone reads taken slots" on public.bookings;
create policy "anyone reads taken slots" on public.bookings
  for select to anon using (status = 'confirmed');

-- The owner keeps the full row, unchanged.
drop policy if exists "owner reads bookings" on public.bookings;
create policy "owner reads bookings" on public.bookings
  for select to authenticated using (true);