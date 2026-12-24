-- Not yet on the live project (written 25 Dec 2026, tested on a local copy only).
--
-- For the launch week and Ramadan's evenings on the free plan. No row is changed or deleted, and every app already
-- installed keeps working: the calls keep their names, arguments and kinds of answer.
--  1. An index for «which houses am I in», which every look at the family starts from.
--  2. An account can't be deleted from under its houses (a clean-up of old anonymous users emptied them).
--  3. `my_circles` keeps its plan between calls: about a third of the time.
--  4. `my_circles_since`, new: a third of the size, and a few bytes when nothing changed.
--  5. `join_circle`: a right code no longer uses up the hour's ten tries, and an eleventh is refused as what it is
--     (`join rate limit`) instead of as a wrong code. An older app says «try later» there.
--
-- Run as the database owner, after 20261224_fair_rounds_and_day_ends.sql. Idempotent. Undo: put back `my_circles` and
-- `join_circle` from the migrations before this one and drop `my_circles_since`; the index and the rule can stay.
-- Keep supabase/schema.sql in sync (supabase/tests/run.sh diffs the two).
begin;
-- Give up rather than hold the family's phones behind a busy table; run it again then.
set local lock_timeout = '5s';

-- An account can't be deleted from under its houses. Supabase's own sample for clearing out anonymous users older than
-- 30 days (and the sign-in server's built-in one, off unless it's switched on) took everyone but the owners out of
-- their houses: families who joined at the launch, in the middle of Ramadan. `delete_my_account` leaves the houses
-- first, and any manual clean-up must do the same.
alter table public.circle_members drop constraint if exists circle_members_user_id_fkey;
alter table public.circle_members add constraint circle_members_user_id_fkey foreign key (user_id)
  references auth.users(id) on delete restrict;
-- Every look at the family starts from «which houses am I in». The primary key begins with the house, so each look
-- read the whole table, and slower with every family that joined.
create index if not exists circle_members_user on public.circle_members(user_id);

create or replace function public.join_circle(invite_code text, member_name text)
returns uuid language plpgsql security definer set search_path = '' as $$
declare c uuid; cap int; cnt int;
begin
  if auth.uid() is null then raise exception 'not signed in'; end if;
  -- Shared with create_circle and delete_my_account (see there).
  perform pg_advisory_xact_lock(hashtextextended(auth.uid()::text, 0));
  select count(*) into cnt from public.circle_join_attempts where user_id = auth.uid() and attempted_at > now() - interval '1 hour';
  -- Said as what it is: answered like a wrong code, it told a family with the right one that there is no such house.
  if cnt >= 10 then raise exception 'join rate limit'; end if;
  -- Expired rows are pruned on the next eligible attempt.
  delete from public.circle_join_attempts where attempted_at <= now() - interval '1 hour';
  insert into public.circle_join_attempts(user_id) values(auth.uid());
  -- Count malformed guesses too. A constraint error would roll back the attempt.
  if member_name is null or char_length(member_name) not between 1 and 40
     or member_name !~ '[^[:space:]]' or invite_code is null or octet_length(invite_code) > 64 then
    return null;
  end if;
  select id, max_members into c, cap from public.circles where code = upper(regexp_replace(invite_code, '[[:space:]-]', '', 'g')) for update;
  if c is null then return null; end if;
  if public.is_member(c) then
    update public.circle_members set name = member_name where circle_id = c and user_id = auth.uid();
    -- A right code is no guess. Its answer lost on a slow line, the same code tried again and again used up the hour.
    delete from public.circle_join_attempts where user_id = auth.uid() and attempted_at = now();
    return c;
  end if;
  select count(*) into cnt from public.circle_members where circle_id = c;
  if cnt >= cap then return null; end if;
  insert into public.circle_members(circle_id, user_id, name) values(c, auth.uid(), member_name);
  perform public.redistribute_juz(c);
  delete from public.circle_join_attempts where user_id = auth.uid() and attempted_at = now();
  return c;
end $$;

-- In plpgsql, which keeps its plan between calls: planning it anew each time cost more than answering.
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

revoke execute on function public.my_circles_since(date,text) from public, anon;
grant execute on function public.my_circles_since(date,text) to authenticated;
commit;
