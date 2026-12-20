begin;

revoke execute on function public.consultar_agendamento(uuid) from anon;
grant execute on function public.consultar_agendamento(uuid) to authenticated;

commit;
