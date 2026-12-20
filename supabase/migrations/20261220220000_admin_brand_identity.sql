begin;

create table if not exists public.agendamento_configuracoes (
  id text primary key check (id = 'site'),
  nome_atelie text not null default 'Ateliê Aurora',
  logo_data_url text not null default '',
  updated_at timestamptz not null default now()
);

alter table public.agendamento_configuracoes enable row level security;

insert into public.agendamento_configuracoes (id, nome_atelie)
values ('site', 'Ateliê Aurora')
on conflict (id) do nothing;

drop policy if exists agendamento_configuracoes_public_read on public.agendamento_configuracoes;
drop policy if exists agendamento_configuracoes_admin_manage on public.agendamento_configuracoes;

create policy agendamento_configuracoes_public_read
  on public.agendamento_configuracoes
  for select
  to anon, authenticated
  using (true);

create policy agendamento_configuracoes_admin_manage
  on public.agendamento_configuracoes
  for all
  to authenticated
  using (public.agendamento_is_admin())
  with check (public.agendamento_is_admin());

revoke all on public.agendamento_configuracoes from public, anon, authenticated;
grant select on public.agendamento_configuracoes to anon, authenticated;
grant update on public.agendamento_configuracoes to authenticated;

commit;
