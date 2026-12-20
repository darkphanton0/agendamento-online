begin;

drop policy if exists agendamento_agendamentos_anon_insert
  on public.agendamento_agendamentos;

revoke insert on public.agendamento_agendamentos from anon;

commit;
