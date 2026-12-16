-- POMQUEST — Fase 5: Bônus diário (+30 XP) ao concluir as 3 urgências do dia (máx. 1 vez por dia)

create or replace function public.claim_daily_focus_bonus(p_day date default current_date)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_already_claimed boolean;
begin
  if v_uid is null then
    raise exception 'Usuário não autenticado';
  end if;

  select exists (
    select 1
      from public.xp_events
     where user_id = v_uid
       and source = 'daily_bonus'
       and created_at::date = p_day
  ) into v_already_claimed;

  if v_already_claimed then
    return 0;
  end if;

  perform private.record_xp_event(v_uid, 'daily_bonus', null, 30);
  return 30;
end;
$$;

revoke execute on function public.claim_daily_focus_bonus(date) from public, anon;
grant execute on function public.claim_daily_focus_bonus(date) to authenticated;
