-- POMQUEST — Fase 4: Conclusão de cards (com Raids x1,5 e estorno ao desfazer) e XP por checklist

create or replace function public.toggle_card_completion(
  p_card_id uuid,
  p_complete boolean
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_board_id uuid;
  v_urgency text;
  v_was_completed boolean;
  v_target_list_id uuid;
  v_assignee_ids uuid[];
  v_is_raid boolean := false;
  v_base_xp integer := 20;
  v_award integer := 0;
  v_user_earned integer := 0;
  v_recipient uuid;
  v_prev_xp integer := 0;
begin
  if v_uid is null then
    raise exception 'Usuário não autenticado';
  end if;

  select l.board_id, c.urgency, (c.completed_at is not null)
    into v_board_id, v_urgency, v_was_completed
    from public.cards c
    join public.lists l on l.id = c.list_id
   where c.id = p_card_id;

  if v_board_id is null then
    raise exception 'Card não encontrado';
  end if;

  if not private.can_edit_board(v_board_id) then
    raise exception 'Sem permissão para editar este quadro';
  end if;

  if p_complete and not v_was_completed then
    select id into v_target_list_id
      from public.lists
     where board_id = v_board_id and kind = 'done'
     order by position asc
     limit 1;

    update public.cards
       set completed_at = now(),
           list_id = coalesce(v_target_list_id, list_id),
           updated_at = now()
     where id = p_card_id;

    if v_urgency = 'high' then
      v_base_xp := 30;
    else
      v_base_xp := 20;
    end if;

    select array_agg(user_id)
      into v_assignee_ids
      from public.card_assignees
     where card_id = p_card_id;

    if coalesce(array_length(v_assignee_ids, 1), 0) >= 2 then
      v_is_raid := true;
      v_award := round(v_base_xp * 1.5)::integer;
      foreach v_recipient in array v_assignee_ids loop
        perform private.record_xp_event(v_recipient, 'raid', p_card_id, v_award);
        if v_recipient = v_uid then
          v_user_earned := v_award;
        end if;
      end loop;
      if v_user_earned = 0 then
        perform private.record_xp_event(v_uid, 'raid', p_card_id, v_award);
        v_user_earned := v_award;
      end if;
    else
      v_award := v_base_xp;
      perform private.record_xp_event(v_uid, 'card', p_card_id, v_award);
      v_user_earned := v_award;
    end if;

    return jsonb_build_object(
      'earned_xp', v_user_earned,
      'is_raid', v_is_raid
    );
  elsif not p_complete and v_was_completed then
    select id into v_target_list_id
      from public.lists
     where board_id = v_board_id and kind = 'todo'
     order by position asc
     limit 1;

    update public.cards
       set completed_at = null,
           list_id = coalesce(v_target_list_id, list_id),
           updated_at = now()
     where id = p_card_id;

    select coalesce(sum(amount), 0)
      into v_prev_xp
      from public.xp_events
     where user_id = v_uid
       and ref_id = p_card_id
       and source in ('card', 'raid', 'undo');

    if v_prev_xp > 0 then
      perform private.record_xp_event(v_uid, 'undo', p_card_id, -v_prev_xp);
    end if;

    return jsonb_build_object(
      'earned_xp', -v_prev_xp,
      'is_raid', false
    );
  end if;

  return jsonb_build_object('earned_xp', 0, 'is_raid', false);
end;
$$;

revoke execute on function public.toggle_card_completion(uuid, boolean) from public, anon;
grant execute on function public.toggle_card_completion(uuid, boolean) to authenticated;

create or replace function public.toggle_checklist_item_xp(
  p_item_id uuid,
  p_done boolean
)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_board_id uuid;
  v_was_done boolean;
begin
  if v_uid is null then
    raise exception 'Usuário não autenticado';
  end if;

  select l.board_id, ci.done
    into v_board_id, v_was_done
    from public.checklist_items ci
    join public.cards c on c.id = ci.card_id
    join public.lists l on l.id = c.list_id
   where ci.id = p_item_id;

  if v_board_id is null then
    raise exception 'Item de checklist não encontrado';
  end if;

  if not private.can_edit_board(v_board_id) then
    raise exception 'Sem permissão para editar este quadro';
  end if;

  update public.checklist_items
     set done = p_done
   where id = p_item_id;

  if p_done and not v_was_done then
    perform private.record_xp_event(v_uid, 'checklist_item', p_item_id, 5);
    return 5;
  elsif not p_done and v_was_done then
    perform private.record_xp_event(v_uid, 'undo', p_item_id, -5);
    return -5;
  end if;

  return 0;
end;
$$;

revoke execute on function public.toggle_checklist_item_xp(uuid, boolean) from public, anon;
grant execute on function public.toggle_checklist_item_xp(uuid, boolean) to authenticated;
