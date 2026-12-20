begin;

alter table public.agendamento_configuracoes
  add column if not exists whatsapp_telefone text not null default '',
  add column if not exists hora_abertura time not null default time '09:00',
  add column if not exists hora_fechamento time not null default time '18:00',
  add column if not exists hora_fechamento_sabado time not null default time '14:00',
  add column if not exists intervalo_minutos integer not null default 60,
  add column if not exists dias_atendimento smallint[] not null default array[1,2,3,4,5,6]::smallint[];

alter table public.agendamento_configuracoes
  drop constraint if exists agendamento_configuracoes_horario_valido,
  add constraint agendamento_configuracoes_horario_valido
    check (
      hora_abertura < hora_fechamento
      and hora_fechamento_sabado > hora_abertura
      and hora_fechamento_sabado <= hora_fechamento
      and intervalo_minutos between 5 and 480
      and mod(intervalo_minutos, 5) = 0
      and cardinality(dias_atendimento) between 1 and 7
      and dias_atendimento <@ array[1,2,3,4,5,6,7]::smallint[]
    );

create table if not exists public.agendamento_datas_bloqueadas (
  data date primary key,
  motivo text not null default '',
  created_at timestamptz not null default now()
);

alter table public.agendamento_datas_bloqueadas enable row level security;

drop policy if exists agendamento_datas_bloqueadas_admin_manage on public.agendamento_datas_bloqueadas;
create policy agendamento_datas_bloqueadas_admin_manage
  on public.agendamento_datas_bloqueadas
  for all
  to authenticated
  using (public.agendamento_is_admin())
  with check (public.agendamento_is_admin());

revoke all on public.agendamento_datas_bloqueadas from public, anon, authenticated;
grant select, insert, update, delete on public.agendamento_datas_bloqueadas to authenticated;

create or replace view public.agendamento_datas_bloqueadas_publicas as
  select data
  from public.agendamento_datas_bloqueadas;

revoke all on public.agendamento_datas_bloqueadas_publicas from public;
grant select on public.agendamento_datas_bloqueadas_publicas to anon, authenticated;

create or replace view public.agendamento_horarios_ocupados as
  select data, horario_inicio, servico_id, duracao_min
  from public.agendamento_agendamentos
  where status in ('pendente', 'confirmado', 'agendado');

grant select on public.agendamento_horarios_ocupados to anon, authenticated;

create index if not exists agendamento_agendamentos_data_status_idx
  on public.agendamento_agendamentos (data, status);

create or replace function public.agendamento_validar_disponibilidade()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_config public.agendamento_configuracoes%rowtype;
  v_hora_fechamento time;
  v_data_lock date;
  v_inicio_minutos integer;
begin
  if new.status not in ('pendente', 'confirmado', 'agendado') then
    return new;
  end if;

  if new.duracao_min < 5 or new.duracao_min > 480 then
    raise exception using errcode = '22023', message = 'A duração do agendamento deve ser entre 5 e 480 minutos.';
  end if;

  select *
    into v_config
  from public.agendamento_configuracoes
  where id = 'site';

  if not found then
    raise exception using errcode = '55000', message = 'A configuração de horários do ateliê não foi encontrada.';
  end if;

  if extract(isodow from new.data)::smallint <> all(v_config.dias_atendimento) then
    raise exception using errcode = '22023', message = 'O ateliê não atende neste dia da semana.';
  end if;

  if exists (
    select 1
    from public.agendamento_datas_bloqueadas as bloqueios
    where bloqueios.data = new.data
  ) then
    raise exception using errcode = '22023', message = 'O ateliê não atende nesta data.';
  end if;

  v_hora_fechamento := case
    when extract(isodow from new.data) = 6 then v_config.hora_fechamento_sabado
    else v_config.hora_fechamento
  end;
  v_inicio_minutos := floor(extract(epoch from (new.horario_inicio - v_config.hora_abertura)) / 60)::integer;

  if new.horario_inicio < v_config.hora_abertura
     or new.data + new.horario_inicio + make_interval(mins => new.duracao_min) > new.data + v_hora_fechamento then
    raise exception using errcode = '22023', message = 'O horário está fora do expediente configurado.';
  end if;

  if mod(v_inicio_minutos, v_config.intervalo_minutos) <> 0 then
    raise exception using errcode = '22023', message = 'O horário não corresponde ao intervalo de agendamento configurado.';
  end if;

  if tg_op = 'UPDATE' and old.data < new.data then
    v_data_lock := old.data;
    perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(v_data_lock::text, 77421));
    v_data_lock := new.data;
    perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(v_data_lock::text, 77421));
  elsif tg_op = 'UPDATE' and old.data > new.data then
    v_data_lock := new.data;
    perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(v_data_lock::text, 77421));
    v_data_lock := old.data;
    perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(v_data_lock::text, 77421));
  else
    perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(new.data::text, 77421));
  end if;

  if exists (
    select 1
    from public.agendamento_agendamentos as existentes
    where existentes.data = new.data
      and existentes.id <> new.id
      and existentes.status in ('pendente', 'confirmado', 'agendado')
      and tsrange(
        existentes.data + existentes.horario_inicio,
        existentes.data + existentes.horario_inicio + make_interval(mins => existentes.duracao_min),
        '[)'
      ) && tsrange(
        new.data + new.horario_inicio,
        new.data + new.horario_inicio + make_interval(mins => new.duracao_min),
        '[)'
      )
  ) then
    raise exception using errcode = '23P01', message = 'Este horário se sobrepõe a outro agendamento ativo.';
  end if;

  return new;
end;
$$;

revoke all on function public.agendamento_validar_disponibilidade() from public, anon, authenticated;

drop trigger if exists agendamento_validar_disponibilidade_trigger on public.agendamento_agendamentos;
create trigger agendamento_validar_disponibilidade_trigger
  before insert or update of data, horario_inicio, duracao_min, status
  on public.agendamento_agendamentos
  for each row
  execute function public.agendamento_validar_disponibilidade();

commit;
