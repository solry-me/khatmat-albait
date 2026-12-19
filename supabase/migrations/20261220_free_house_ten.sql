-- Owner decision, 20 Dec 2026: a free house holds up to 10 people (it was 5). Plus stays at 30.
-- Idempotent; safe to apply more than once.
alter table public.circles alter column max_members set default 10;
-- Houses made under the old free limit grow with it. Plus houses (30) are untouched.
update public.circles set max_members = 10 where max_members = 5;
-- Same body as before; only the default cap changes. Replacing keeps the existing grants.
create or replace function public.create_circle(circle_name text, member_name text, invite_code text default null,
  dedication text default null, max_members int default 10, request_id uuid default null)
returns uuid language plpgsql security definer set search_path = '' as $$
declare c uuid; new_code text;
begin
  if auth.uid() is null then raise exception 'not signed in'; end if;
  -- Shared with join_circle and delete_my_account: a house created during account deletion
  -- waits for it instead of slipping past its loop.
  perform pg_advisory_xact_lock(hashtextextended(auth.uid()::text, 0));
  if request_id is not null then
    select id into c from public.circles where created_by = auth.uid() and create_request_id = request_id;
    if found then return c; end if;
  end if;
  -- The same account lock protects both checks. A retry above costs nothing.
  -- Inheritance is never blocked, even if it takes an owner over the Plus ceiling.
  if (select count(*) from public.circles where created_by = auth.uid()) >= 10 then
    raise exception 'house limit';
  end if;
  if (select count(*) from public.circle_creations
      where user_id = auth.uid() and created_at > now() - interval '1 hour') >= 10 then
    raise exception 'creation rate limit';
  end if;
  delete from public.circle_creations where created_at <= now() - interval '1 hour';
  insert into public.circle_creations(user_id) values(auth.uid());
  new_code := public.new_circle_code();
  -- Plus receipts cannot yet be verified server-side. Never accept a cap above 30.
  insert into public.circles(name, dedication, code, max_members, created_by, create_request_id)
    values(circle_name, dedication, new_code, least(greatest(max_members, 2), 30), auth.uid(), request_id) returning id into c;
  insert into public.circle_members(circle_id, user_id, name) values(c, auth.uid(), member_name);
  perform public.redistribute_juz(c);
  return c;
end $$;
