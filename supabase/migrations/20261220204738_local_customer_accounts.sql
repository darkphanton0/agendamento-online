begin;

alter table public.agendamento_agendamentos
  add column if not exists cliente_auth_id uuid references auth.users(id) on delete set null;

create index if not exists agendamento_agendamentos_cliente_auth_id_idx
  on public.agendamento_agendamentos (cliente_auth_id)
  where cliente_auth_id is not null;

create table if not exists public.agendamento_cliente_perfis (
  user_id uuid primary key references auth.users(id) on delete cascade,
  nome text not null,
  email text not null,
  telefone text not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

alter table public.agendamento_cliente_perfis enable row level security;

create table if not exists public.agendamento_admins (
  user_id uuid primary key references auth.users(id) on delete cascade,
  created_at timestamptz not null default now()
);

alter table public.agendamento_admins enable row level security;

insert into public.agendamento_admins (user_id)
values ('b555efbf-b946-4381-bbec-f22ebaa3d88f')
on conflict (user_id) do nothing;

create or replace function public.agendamento_is_admin()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.agendamento_admins as admins
    where admins.user_id = (select auth.uid())
  );
$$;

revoke all on function public.agendamento_is_admin() from public, anon;
grant execute on function public.agendamento_is_admin() to authenticated;

create or replace function public.vincular_agendamento_por_codigo(p_codigo_acompanhamento uuid)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := auth.uid();
begin
  if v_user_id is null then
    raise exception using errcode = '42501', message = 'Authentication required';
  end if;

  update public.agendamento_agendamentos as agendamentos
  set cliente_auth_id = v_user_id
  where agendamentos.codigo_acompanhamento = p_codigo_acompanhamento
    and agendamentos.cliente_auth_id is null;

  if found then
    return true;
  end if;

  return exists (
    select 1
    from public.agendamento_agendamentos as agendamentos
    where agendamentos.codigo_acompanhamento = p_codigo_acompanhamento
      and agendamentos.cliente_auth_id = v_user_id
  );
end;
$$;

revoke all on function public.vincular_agendamento_por_codigo(uuid) from public, anon;
grant execute on function public.vincular_agendamento_por_codigo(uuid) to authenticated;

drop policy if exists agendamento_agendamentos_auth_read on public.agendamento_agendamentos;
drop policy if exists agendamento_agendamentos_auth_update on public.agendamento_agendamentos;
drop policy if exists agendamento_agendamentos_anon_insert on public.agendamento_agendamentos;
drop policy if exists agendamento_agendamentos_owner_or_admin_read on public.agendamento_agendamentos;
drop policy if exists agendamento_agendamentos_owner_insert on public.agendamento_agendamentos;
drop policy if exists agendamento_agendamentos_admin_update on public.agendamento_agendamentos;

create policy agendamento_agendamentos_owner_or_admin_read
  on public.agendamento_agendamentos
  for select
  to authenticated
  using (
    cliente_auth_id = (select auth.uid())
    or public.agendamento_is_admin()
  );

create policy agendamento_agendamentos_anon_insert
  on public.agendamento_agendamentos
  for insert
  to anon
  with check (
    cliente_auth_id is null
    and status = 'pendente'
  );

create policy agendamento_agendamentos_owner_insert
  on public.agendamento_agendamentos
  for insert
  to authenticated
  with check (
    cliente_auth_id = (select auth.uid())
    and status = 'pendente'
    and exists (
      select 1
      from public.agendamento_cliente_perfis as profiles
      where profiles.user_id = (select auth.uid())
        and profiles.nome = cliente_nome
        and profiles.telefone = cliente_telefone
    )
  );

create policy agendamento_agendamentos_admin_update
  on public.agendamento_agendamentos
  for update
  to authenticated
  using (public.agendamento_is_admin())
  with check (public.agendamento_is_admin());

drop policy if exists agendamento_cliente_perfis_select_own on public.agendamento_cliente_perfis;
drop policy if exists agendamento_cliente_perfis_insert_own on public.agendamento_cliente_perfis;
drop policy if exists agendamento_cliente_perfis_update_own on public.agendamento_cliente_perfis;

create policy agendamento_cliente_perfis_select_own
  on public.agendamento_cliente_perfis
  for select
  to authenticated
  using (user_id = (select auth.uid()));

create policy agendamento_cliente_perfis_insert_own
  on public.agendamento_cliente_perfis
  for insert
  to authenticated
  with check (user_id = (select auth.uid()));

create policy agendamento_cliente_perfis_update_own
  on public.agendamento_cliente_perfis
  for update
  to authenticated
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()));

revoke all on public.agendamento_admins from public, anon, authenticated;
revoke all on public.agendamento_cliente_perfis from public, anon, authenticated;
grant select, insert, update on public.agendamento_cliente_perfis to authenticated;

revoke all on public.agendamento_agendamentos from anon;
grant insert on public.agendamento_agendamentos to anon;
revoke all on public.agendamento_agendamentos from authenticated;
grant select, insert, update on public.agendamento_agendamentos to authenticated;

commit;
