-- Applied to the live project on 24 Dec 2026 (the owner: "yes for the database changes").
--
-- Three changes. No row is changed or deleted, and every app already installed keeps working: the
-- calls keep their names, arguments and kinds of answer.
--  1. When a khatmah finishes, the next one shares the thirty parts out again between everyone in
--     the house. They used to stay as the last round left them: a leaver's finished parts belonged
--     to nobody, and someone who joined late never got any.
--  2. A relative in another country no longer looks as if they had not read. Reports may carry when
--     the member's own day ends (`day_ends`, to the whole hour); until then the report shows, even
--     where the date is already another. Every report shown today is still shown.
--  3. The API roles lose table permissions the app never uses. Row security already refused them.
--
-- Run as the database owner, after 20261220_round_checked_parts.sql (20261221_owner_handover.sql may
-- come before or after). Idempotent. Undo: put back both functions from the migrations before this
-- one; the empty column can stay.
-- Keep supabase/schema.sql in sync (supabase/tests/run.sh diffs the two).
begin;
-- Give up rather than hold the family's phones behind a busy table; run it again then.
set local lock_timeout = '5s';

-- When the reported day ends on the member's phone, to the whole hour (the phone rounds it down).
-- Null from an app that doesn't send it.
alter table public.circle_members add column if not exists day_ends timestamptz;

-- Same signature and grants as before; only the line after the reset is new.
create or replace function public.set_juz_done(c uuid, j int, d boolean, expected_khatmah int default null) returns boolean
language plpgsql security definer set search_path = '' as $$
declare round_number int;
begin
  if j is null or j not between 1 and 30 or d is null then return false; end if;
  select khatmahs_completed into round_number from public.circles where id = c and public.is_member(c) for update;
  if not found or (expected_khatmah is not null and expected_khatmah <> round_number) then return false; end if;
  if not public.is_member(c) then return false; end if;
  update public.circle_juz set done = d where circle_id = c and juz = j and user_id = auth.uid();
  if not found then return false; end if;
  if (select count(*) = 30 and bool_and(done) from public.circle_juz where circle_id = c) then
    update public.circles set khatmahs_completed = khatmahs_completed + 1 where id = c;
    update public.circle_juz set done = false where circle_id = c;
    -- A new round shares all thirty out again. The parts used to stay as the last round left them:
    -- a leaver's finished parts belonged to nobody, and someone who joined late never got any.
    perform public.redistribute_juz(c);
  end if;
  return true;
end $$;

-- A report shows while its day has the viewer's date (as before), or while that day still runs where
-- the member lives. Never more than 26 hours after the report, so a phone with a wrong clock can't
-- keep an old one on show. `day_ends` itself is never sent to the house.
create or replace function public.my_circles(viewer_day date default null) returns json
language sql stable security definer set search_path = '' as $$
  with visible_day as (
    select to_char(viewer_day, 'YYYY-MM-DD') as day
    where viewer_day between (now() at time zone 'UTC' - interval '12 hours')::date - 1
                         and (now() at time zone 'UTC' + interval '14 hours')::date
  )
  select coalesce(json_agg(json_build_object(
    'created_by', owner.member_id, 'my_member_id', me.member_id,
    'id', c.id, 'name', c.name, 'dedication', c.dedication, 'code', c.code,
    'khatmahs_completed', c.khatmahs_completed,
    'members', (select json_agg(json_build_object('id', m.member_id, 'name', m.name, 'avatar', m.avatar,
                  'today_pages', case when r.shown and m.today_target > 0 then m.today_pages else 0 end,
                  'today_target', case when r.shown then m.today_target else 0 end)
                  order by m.joined_at, m.member_id)
                from public.circle_members m left join visible_day v on v.day = m.day
                  cross join lateral (select v.day is not null
                    or coalesce(m.day_ends > now() and m.day_ends <= m.updated_at + interval '26 hours', false) as shown) r
                where m.circle_id = c.id),
    'juz', (select json_agg(json_build_object('juz', j.juz, 'user_id', a.member_id, 'done', j.done) order by j.juz)
            from public.circle_juz j left join public.circle_members a
              on a.circle_id = j.circle_id and a.user_id = j.user_id where j.circle_id = c.id)
  ) order by c.created_at), '[]'::json)
  from public.circle_members me join public.circles c on c.id = me.circle_id
    join public.circle_members owner on owner.circle_id = c.id and owner.user_id = c.created_by
  where me.user_id = auth.uid();
$$;

-- A hosted project grants every new table to the API roles. Taking everything back also drops the
-- column grants, so the few the app needs are given again in the same transaction.
revoke all on public.circles, public.circle_members, public.circle_juz from public, anon, authenticated;
grant select (circle_id, user_id) on public.circle_members to authenticated;
grant update(avatar, day, today_pages, today_target, day_ends) on public.circle_members to authenticated;

-- The API learns of the new column at once instead of at its next restart.
notify pgrst, 'reload schema';
commit;
