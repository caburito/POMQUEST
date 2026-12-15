-- POMQUEST — Fase 3: Conclusão atômica de sessão de Pomodoro + crédito server-side de XP (+10 XP por foco)

create or replace function public.complete_pomodoro_session(p_session_id uuid)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_phase text;
  v_xp integer := 0;
begin
  if v_uid is null then
    raise exception 'Usuário não autenticado';
  end if;

  update public.pomodoro_sessions
     set status = 'completed',
         paused_at = null,
         ended_at = now()
   where id = p_session_id
     and user_id = v_uid
     and status in ('active', 'paused')
  returning phase into v_phase;

  if not found then
    return 0;
  end if;

  if v_phase = 'focus' then
    v_xp := 10;
    perform private.record_xp_event(v_uid, 'pomodoro', p_session_id, v_xp);
  end if;

  return v_xp;
end;
$$;

revoke execute on function public.complete_pomodoro_session(uuid) from public, anon;
grant execute on function public.complete_pomodoro_session(uuid) to authenticated;
