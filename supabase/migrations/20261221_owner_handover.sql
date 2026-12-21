-- r43 #8: a house is tied to the phone each member joined on. An owner who moved phones (or
-- stopped using the app) kept the house for good, and nobody could remove a member or change the
-- code. Now an owner gone 30 days hands it on, the next time any member reports: to the
-- earliest-joined member active in those 30 days. Server-only; idempotent.
-- "Active" means the member's row moved (a progress report, an avatar, a rejoin): an owner who
-- uses the app without sharing progress counts as away (r44 #6, accepted: sharing is the norm).
create or replace function public.hand_on_inactive_owner() returns trigger
language plpgsql security definer set search_path = '' as $$
declare successor uuid;
begin
  if not exists(select 1 from public.circles c
                join public.circle_members o on o.circle_id = c.id and o.user_id = c.created_by
                where c.id = new.circle_id and o.updated_at < statement_timestamp() - interval '30 days') then
    return null;
  end if;
  select user_id into successor from public.circle_members
    where circle_id = new.circle_id and updated_at >= statement_timestamp() - interval '30 days'
    order by joined_at, user_id limit 1;
  if successor is not null then
    -- The retry token belongs to the original creator, as in leave_circle.
    update public.circles set created_by = successor, create_request_id = null where id = new.circle_id;
  end if;
  return null;
end $$;
drop trigger if exists hand_on_inactive_owner on public.circle_members;
create trigger hand_on_inactive_owner after update on public.circle_members
  for each row execute function public.hand_on_inactive_owner();
revoke execute on function public.hand_on_inactive_owner() from public, anon, authenticated;
