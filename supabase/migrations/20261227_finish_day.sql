-- On the live project since 25 Dec 2026.
--
-- For the picture a family sends when they finish a khatmah together: the day it was finished, and who was there.
-- Until now the picture had the day it was opened, and someone who joined afterwards stood in a khatmah they hadn't read.
--
--  1. `circles.finished_at`, set as the last part is accepted. Empty for khatmahs finished before this.
--  2. `my_circles`, and so `my_circles_since`: `finished_at` for the house, `joined_since` for a member who came after
--     it. An older app ignores both; no name, argument or other answer changes.
--
-- Run as the database owner, after 20261226_limits_that_hold.sql. Idempotent. Undo: put back `set_juz_done` and `my_circles` from
-- the migrations before this one; the column can stay. Keep supabase/schema.sql in sync (supabase/tests/run.sh diffs the two).
begin;
-- Give up rather than hold the family's phones behind a busy table; run it again then.
set local lock_timeout = '5s';
alter table public.circles add column if not exists finished_at timestamptz;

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
    update public.circles set khatmahs_completed = khatmahs_completed + 1, finished_at = now() where id = c;
    update public.circle_juz set done = false where circle_id = c;
    -- A new round shares all thirty out again. The parts used to stay as the last round left them:
    -- a leaver's finished parts belonged to nobody, and someone who joined late never got any.
    perform public.redistribute_juz(c);
  end if;
  return true;
end $$;

create or replace function public.my_circles(viewer_day date default null) returns json
language plpgsql stable security definer set search_path = '' as $$
begin return (
  with visible_day as (
    select to_char(viewer_day, 'YYYY-MM-DD') as day
    where viewer_day between (now() at time zone 'UTC' - interval '12 hours')::date - 1
                         and (now() at time zone 'UTC' + interval '14 hours')::date
  )
  select coalesce(json_agg(json_build_object(
    'created_by', owner.member_id, 'my_member_id', me.member_id,
    'id', c.id, 'name', c.name, 'dedication', c.dedication, 'code', c.code,
    'khatmahs_completed', c.khatmahs_completed, 'finished_at', extract(epoch from c.finished_at)::bigint,
    'members', (select json_agg(json_strip_nulls(json_build_object('id', m.member_id, 'name', m.name, 'avatar', m.avatar,
                  'joined_since', case when m.joined_at > c.finished_at then true end,
                  'today_pages', case when r.shown and m.today_target > 0 then m.today_pages else 0 end,
                  'today_target', case when r.shown then m.today_target else 0 end))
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
  where me.user_id = auth.uid()
); end $$;

-- What the app asks: the same houses, or only that nothing changed since the answer it already has (`known` is that
-- answer's stamp). The whole list again at every look would have used up the free plan's traffic first (25 Dec 2026).
-- A house's parts are one line, in order: the holder's place in `members` from 0, «-» for no one, «+» once read.
create or replace function public.my_circles_since(viewer_day date, known text) returns json
language plpgsql stable security definer set search_path = '' as $$
declare houses jsonb; stamp text;
begin
  select coalesce(jsonb_agg((h - 'juz') || jsonb_build_object('parts',
      (select string_agg(coalesce((m.place - 1)::text, '-') || case when (j->>'done')::boolean then '+' else '' end, ' '
                         order by (j->>'juz')::int)
       from jsonb_array_elements(h->'juz') j
         left join jsonb_array_elements(h->'members') with ordinality m(who, place) on m.who->>'id' = j->>'user_id'))
    order by x.place), '[]'::jsonb) into houses
  from jsonb_array_elements(public.my_circles(viewer_day)::jsonb) with ordinality x(h, place);
  stamp := md5(houses::text);
  if stamp = known then return json_build_object('stamp', stamp); end if;
  return json_build_object('stamp', stamp, 'houses', houses);
end $$;
commit;
