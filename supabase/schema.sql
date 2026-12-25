-- ============================================================
-- 내 계정·비밀번호 보관함 · Supabase 스키마 (2026-12-25)
-- Supabase 대시보드 → SQL Editor 에 통째로 붙여 실행한다.
--
--   · public.account_vault      : 계정 1건 = 1행. 비밀번호는 브라우저에서
--                                 PBKDF2-SHA256 + AES-GCM 256으로 암호화한 문자열만 저장한다.
--                                 (형식: v1$pbkdf2-sha256$<반복수>$<salt>$<iv>$<ciphertext>)
--   · public.account_vault_meta : 잠금 암호 검증용(verifier) 1행.
--                                 잠금 암호 자체는 DB에 저장하지 않는다 — salt·반복수·암호문만.
--   · RLS: 로그인한 cbsk1126@gmail.com 한 사람만 SELECT/INSERT/UPDATE/DELETE. anon 완전 차단.
-- ============================================================

create extension if not exists pgcrypto;

-- ------------------------------------------------------------
-- 1) 계정 보관함 테이블
-- ------------------------------------------------------------
create table if not exists public.account_vault (
  id                 uuid primary key default gen_random_uuid(),
  site_name          text not null,
  site_url           text,
  login_id           text not null,
  encrypted_password text not null,
  category           text not null default '기타',
  memo               text,
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now(),
  constraint account_vault_site_name_not_blank check (length(btrim(site_name)) > 0),
  constraint account_vault_login_id_not_blank check (length(btrim(login_id)) > 0)
);

create index if not exists account_vault_created_idx
  on public.account_vault (created_at desc);

-- ------------------------------------------------------------
-- 2) 잠금 암호 검증(verifier) 테이블 — 'master' 1행만
-- ------------------------------------------------------------
create table if not exists public.account_vault_meta (
  id         text primary key default 'master' check (id = 'master'),
  verifier   text not null,
  kdf        text not null default 'PBKDF2-SHA256',
  iterations integer not null default 310000 check (iterations >= 100000),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- ------------------------------------------------------------
-- 3) RLS · 권한
-- ------------------------------------------------------------
alter table public.account_vault enable row level security;
alter table public.account_vault_meta enable row level security;

-- anon 은 아무 권한도 없다
revoke all on table public.account_vault from anon, public;
revoke all on table public.account_vault_meta from anon, public;

-- 로그인 계정은 CRUD 가능하되, 정책(이메일 조건)이 통과할 때만
grant select, insert, update, delete on table public.account_vault to authenticated;
grant select, insert, update, delete on table public.account_vault_meta to authenticated;
grant all on table public.account_vault to service_role;
grant all on table public.account_vault_meta to service_role;

-- --- account_vault 정책: 허용 이메일 1명만 ---
drop policy if exists account_vault_owner_select on public.account_vault;
create policy account_vault_owner_select on public.account_vault
  for select to authenticated
  using (auth.role() = 'authenticated' and (auth.jwt() ->> 'email') = 'cbsk1126@gmail.com');

drop policy if exists account_vault_owner_insert on public.account_vault;
create policy account_vault_owner_insert on public.account_vault
  for insert to authenticated
  with check (auth.role() = 'authenticated' and (auth.jwt() ->> 'email') = 'cbsk1126@gmail.com');

drop policy if exists account_vault_owner_update on public.account_vault;
create policy account_vault_owner_update on public.account_vault
  for update to authenticated
  using (auth.role() = 'authenticated' and (auth.jwt() ->> 'email') = 'cbsk1126@gmail.com')
  with check (auth.role() = 'authenticated' and (auth.jwt() ->> 'email') = 'cbsk1126@gmail.com');

drop policy if exists account_vault_owner_delete on public.account_vault;
create policy account_vault_owner_delete on public.account_vault
  for delete to authenticated
  using (auth.role() = 'authenticated' and (auth.jwt() ->> 'email') = 'cbsk1126@gmail.com');

-- --- account_vault_meta 정책: 같은 허용 이메일 1명만 ---
drop policy if exists account_vault_meta_owner_select on public.account_vault_meta;
create policy account_vault_meta_owner_select on public.account_vault_meta
  for select to authenticated
  using (auth.role() = 'authenticated' and (auth.jwt() ->> 'email') = 'cbsk1126@gmail.com');

drop policy if exists account_vault_meta_owner_insert on public.account_vault_meta;
create policy account_vault_meta_owner_insert on public.account_vault_meta
  for insert to authenticated
  with check (auth.role() = 'authenticated' and (auth.jwt() ->> 'email') = 'cbsk1126@gmail.com');

drop policy if exists account_vault_meta_owner_update on public.account_vault_meta;
create policy account_vault_meta_owner_update on public.account_vault_meta
  for update to authenticated
  using (auth.role() = 'authenticated' and (auth.jwt() ->> 'email') = 'cbsk1126@gmail.com')
  with check (auth.role() = 'authenticated' and (auth.jwt() ->> 'email') = 'cbsk1126@gmail.com');

drop policy if exists account_vault_meta_owner_delete on public.account_vault_meta;
create policy account_vault_meta_owner_delete on public.account_vault_meta
  for delete to authenticated
  using (auth.role() = 'authenticated' and (auth.jwt() ->> 'email') = 'cbsk1126@gmail.com');

-- ------------------------------------------------------------
-- 4) updated_at 자동 갱신
-- ------------------------------------------------------------
create or replace function public.account_vault_touch() returns trigger
language plpgsql as $$
begin
  new.updated_at := now();
  return new;
end $$;

drop trigger if exists account_vault_touch on public.account_vault;
create trigger account_vault_touch
  before update on public.account_vault
  for each row execute function public.account_vault_touch();

create or replace function public.account_vault_meta_touch() returns trigger
language plpgsql as $$
begin
  new.updated_at := now();
  return new;
end $$;

drop trigger if exists account_vault_meta_touch on public.account_vault_meta;
create trigger account_vault_meta_touch
  before update on public.account_vault_meta
  for each row execute function public.account_vault_meta_touch();

-- ------------------------------------------------------------
-- 5) 확인용 결과 (SQL Editor 결과 창에 나온다)
-- ------------------------------------------------------------
select
  c.relname                                            as table_name,
  c.relrowsecurity                                     as rls_enabled,
  has_table_privilege('anon', 'public.' || c.relname, 'select')          as anon_can_select,
  has_table_privilege('authenticated', 'public.' || c.relname, 'select') as auth_can_select
from pg_class c
join pg_namespace n on n.oid = c.relnamespace
where n.nspname = 'public' and c.relname in ('account_vault', 'account_vault_meta')
order by c.relname;

select tablename, policyname, cmd, roles, qual, with_check
from pg_policies
where schemaname = 'public' and tablename in ('account_vault', 'account_vault_meta')
order by tablename, cmd, policyname;
