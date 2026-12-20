begin;

-- Administrative changes must be authorized inside the database.
create or replace function public.agendamento_admin_list()
returns table (user_id uuid, email text, created_at timestamptz)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if not public.agendamento_is_admin() then
    raise exception using errcode = '42501', message = 'Administrative access required';
  end if;

  return query
  select admins.user_id, users.email::text, admins.created_at
  from public.agendamento_admins as admins
  join auth.users as users on users.id = admins.user_id
  order by users.email;
end;
$$;

create or replace function public.agendamento_admin_grant_by_email(p_email text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid;
begin
  if not public.agendamento_is_admin() then
    raise exception using errcode = '42501', message = 'Administrative access required';
  end if;

  select users.id
  into v_user_id
  from auth.users as users
  where lower(users.email) = lower(btrim(p_email))
  limit 1;

  if v_user_id is null then
    raise exception using errcode = 'P0002', message = 'No account is registered with this email';
  end if;

  insert into public.agendamento_admins (user_id)
  values (v_user_id)
  on conflict (user_id) do nothing;

  return v_user_id;
end;
$$;

create or replace function public.agendamento_admin_revoke(p_user_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_admin_count integer;
begin
  if not public.agendamento_is_admin() then
    raise exception using errcode = '42501', message = 'Administrative access required';
  end if;

  perform admins.user_id
  from public.agendamento_admins as admins
  order by admins.user_id
  for update;

  select count(*) into v_admin_count
  from public.agendamento_admins;

  if v_admin_count <= 1 then
    raise exception using errcode = '23514', message = 'The last administrator cannot be removed';
  end if;

  delete from public.agendamento_admins as admins
  where admins.user_id = p_user_id;

  if not found then
    raise exception using errcode = 'P0002', message = 'Administrator not found';
  end if;
end;
$$;

revoke all on function public.agendamento_admin_list() from public, anon;
revoke all on function public.agendamento_admin_grant_by_email(text) from public, anon;
revoke all on function public.agendamento_admin_revoke(uuid) from public, anon;
grant execute on function public.agendamento_admin_list() to authenticated;
grant execute on function public.agendamento_admin_grant_by_email(text) to authenticated;
grant execute on function public.agendamento_admin_revoke(uuid) to authenticated;

commit;
