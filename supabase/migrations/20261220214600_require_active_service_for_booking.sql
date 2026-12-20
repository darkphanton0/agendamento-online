begin;

drop policy if exists agendamento_agendamentos_owner_insert on public.agendamento_agendamentos;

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
    and exists (
      select 1
      from public.agendamento_servicos as services
      where services.id = servico_id
        and services.ativo
    )
  );

commit;
