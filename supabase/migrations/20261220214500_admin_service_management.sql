begin;

alter table public.agendamento_servicos
  add column if not exists descricao text not null default '';

update public.agendamento_servicos
set descricao = case nome
  when 'Design de sobrancelhas' then 'Realce natural com desenho personalizado para o seu rosto.'
  when 'Cuidados faciais' then 'Uma pausa revigorante para devolver viço e luminosidade.'
  when 'Ritual de relaxamento' then 'Toques delicados e aromas suaves para renovar as energias.'
  else 'Agende seu atendimento personalizado.'
end
where coalesce(descricao, '') = '';

drop policy if exists agendamento_servicos_authenticated_read on public.agendamento_servicos;
drop policy if exists agendamento_servicos_admin_manage on public.agendamento_servicos;

create policy agendamento_servicos_authenticated_read
  on public.agendamento_servicos
  for select
  to authenticated
  using (ativo or public.agendamento_is_admin());

create policy agendamento_servicos_admin_manage
  on public.agendamento_servicos
  for all
  to authenticated
  using (public.agendamento_is_admin())
  with check (public.agendamento_is_admin());

revoke all on public.agendamento_servicos from public, anon, authenticated;
grant select on public.agendamento_servicos to anon;
grant select, insert, update on public.agendamento_servicos to authenticated;

commit;
