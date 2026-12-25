-- Keep extension functions outside the app schema. The historical migration
-- revoked permissions on every public function, including any extensions there.
create schema extensions;
create extension if not exists pgcrypto with schema extensions;
create schema auth;
create table auth.users(id uuid primary key, raw_user_meta_data jsonb);
create function auth.uid() returns uuid language sql stable as $$ select nullif(current_setting('request.jwt.claim.sub', true),'')::uuid $$;
create role authenticated; create role anon;
grant usage on schema public to authenticated, anon;
-- As on a hosted project: every new table and function is granted to the API roles.
alter default privileges in schema public grant all on tables to anon, authenticated;
alter default privileges in schema public grant all on functions to anon, authenticated;
insert into auth.users values ('11111111-1111-1111-1111-111111111111'),('22222222-2222-2222-2222-222222222222'),('33333333-3333-3333-3333-333333333333');
grant usage on schema auth to authenticated, anon;
