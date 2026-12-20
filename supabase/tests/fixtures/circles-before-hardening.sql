-- ختمة البيت: circles backend (Supabase free tier).
-- Run once in the Supabase SQL editor. Then enable "Anonymous sign-ins" under
-- Authentication → Providers, and put the project URL + anon key in App/Model/AppSettings.swift (Config).
--
-- Privacy: only a display name and today's page count are shared, and only with the people in
-- the same circle. No email, no location, no reading history.

create table if not exists circles (
  id uuid primary key default gen_random_uuid(),
  name text not null check (char_length(name) between 1 and 60),
  dedication text check (char_length(dedication) <= 80),        -- e.g. «ختمة لروح الوالد»
  code text not null unique check (code ~ '^[A-HJ-NP-Z2-9]{6}$'),
  max_members int not null default 5 check (max_members between 2 and 30),
  khatmahs_completed int not null default 0,
  created_by uuid not null references auth.users(id) on delete cascade,
  created_at timestamptz not null default now()
);

create table if not exists circle_members (
  circle_id uuid not null references circles(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  name text not null check (char_length(name) between 1 and 40),
  avatar text check (avatar in ('baba','mama','son','daughter','jadd','jaddah')),
  day text not null default '',            -- the member's wird day, e.g. 2027-02-19
  today_pages int not null default 0 check (today_pages between 0 and 604),
  today_target int not null default 0 check (today_target between 0 and 604),
  streak int not null default 0,
  joined_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  primary key (circle_id, user_id)
);

create table if not exists circle_juz (
  circle_id uuid not null references circles(id) on delete cascade,
  juz int not null check (juz between 1 and 30),
  user_id uuid references auth.users(id) on delete set null,
  done boolean not null default false,
  primary key (circle_id, juz)
);

alter table circles enable row level security;
alter table circle_members enable row level security;
alter table circle_juz enable row level security;

create or replace function is_member(c uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists(select 1 from circle_members where circle_id = c and user_id = auth.uid());
$$;

-- Members can read everything in their circles; writes go through the functions below,
-- except updating your own progress row.
create policy "read own circles" on circles for select using (is_member(id));
create policy "read members" on circle_members for select using (is_member(circle_id));
create policy "read juz" on circle_juz for select using (is_member(circle_id));
create policy "update own progress" on circle_members for update
  using (user_id = auth.uid()) with check (user_id = auth.uid());

-- Splits the 30 juz into contiguous blocks between current members (same rule as the app).
create or replace function redistribute_juz(c uuid) returns void
language plpgsql security definer set search_path = public as $$
declare
  ids uuid[];
  n int;
  j int;
  idx int;
  base int;
  extra int;
  bound int;
begin
  select array_agg(user_id order by joined_at) into ids from circle_members where circle_id = c;
  n := coalesce(array_length(ids, 1), 0);
  if n = 0 then return; end if;
  base := 30 / n; extra := 30 % n;
  idx := 1; bound := base + (case when extra > 0 then 1 else 0 end);
  for j in 1..30 loop
    if j > bound then
      idx := idx + 1;
      bound := bound + base + (case when idx <= extra then 1 else 0 end);
    end if;
    insert into circle_juz (circle_id, juz, user_id, done) values (c, j, ids[idx], false)
      on conflict (circle_id, juz) do update set user_id = excluded.user_id
      where circle_juz.done = false;
  end loop;
end $$;

create or replace function create_circle(circle_name text, member_name text, invite_code text, dedication text default null, max_members int default 5)
returns uuid language plpgsql security definer set search_path = public as $$
declare c uuid;
begin
  if auth.uid() is null then raise exception 'not signed in'; end if;
  insert into circles (name, dedication, code, max_members, created_by)
    values (circle_name, dedication, invite_code, least(greatest(max_members, 2), 30), auth.uid())
    returning id into c;
  insert into circle_members (circle_id, user_id, name) values (c, auth.uid(), member_name);
  perform redistribute_juz(c);
  return c;
end $$;

create or replace function join_circle(invite_code text, member_name text)
returns uuid language plpgsql security definer set search_path = public as $$
declare c uuid; cap int; cnt int;
begin
  if auth.uid() is null then raise exception 'not signed in'; end if;
  select id, max_members into c, cap from circles where code = upper(invite_code);
  if c is null then raise exception 'no such circle'; end if;
  select count(*) into cnt from circle_members where circle_id = c;
  if cnt >= cap and not is_member(c) then raise exception 'circle full'; end if;
  insert into circle_members (circle_id, user_id, name) values (c, auth.uid(), member_name)
    on conflict (circle_id, user_id) do update set name = excluded.name;
  perform redistribute_juz(c);
  return c;
end $$;

create or replace function toggle_juz(c uuid, j int) returns void
language plpgsql security definer set search_path = public as $$
begin
  update circle_juz set done = not done where circle_id = c and juz = j and user_id = auth.uid();
  if (select bool_and(done) from circle_juz where circle_id = c) then
    update circles set khatmahs_completed = khatmahs_completed + 1 where id = c;
    update circle_juz set done = false where circle_id = c;
  end if;
end $$;

-- Helping: a member takes a juz nobody has finished (someone else's, or one left free).
create or replace function take_juz(c uuid, j int) returns void
language plpgsql security definer set search_path = public as $$
begin
  if not exists(select 1 from circle_members where circle_id = c and user_id = auth.uid()) then
    raise exception 'not a member';
  end if;
  update circle_juz set user_id = auth.uid() where circle_id = c and juz = j and not done;
end $$;

-- Giving a juz back without explaining why: it becomes free for anyone to take.
create or replace function release_juz(c uuid, j int) returns void
language plpgsql security definer set search_path = public as $$
begin
  update circle_juz set user_id = null where circle_id = c and juz = j and user_id = auth.uid() and not done;
end $$;

create or replace function leave_circle(c uuid) returns void
language plpgsql security definer set search_path = public as $$
begin
  delete from circle_members where circle_id = c and user_id = auth.uid();
  if not exists(select 1 from circle_members where circle_id = c) then
    delete from circles where id = c;
  else
    update circle_juz set user_id = null where circle_id = c and user_id = auth.uid();
    perform redistribute_juz(c);
  end if;
end $$;

-- Everything the app needs in one call.
create or replace function my_circles() returns json
language sql stable security definer set search_path = public as $$
  select coalesce(json_agg(json_build_object(
    'id', c.id, 'name', c.name, 'dedication', c.dedication, 'code', c.code,
    'max_members', c.max_members, 'khatmahs_completed', c.khatmahs_completed,
    'members', (select json_agg(json_build_object('id', m.user_id, 'name', m.name, 'avatar', m.avatar, 'day', m.day,
                  'today_pages', m.today_pages, 'today_target', m.today_target, 'streak', m.streak)
                  order by m.joined_at) from circle_members m where m.circle_id = c.id),
    'juz', (select json_agg(json_build_object('juz', j.juz, 'user_id', j.user_id, 'done', j.done) order by j.juz)
            from circle_juz j where j.circle_id = c.id)
  ) order by c.created_at), '[]'::json)
  from circles c where is_member(c.id);
$$;

grant execute on function create_circle, join_circle, toggle_juz, take_juz, release_juz, leave_circle, my_circles to authenticated;
revoke execute on function redistribute_juz from public, anon, authenticated;
