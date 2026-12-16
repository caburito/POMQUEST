-- POMQUEST — Etapa 2: Anexos reais (Supabase Storage) + Capa do card + HP híbrido (Checklist + Pomodoros)

-- 1) Tabela de anexos dos cards
create table if not exists public.card_attachments (
  id uuid primary key default gen_random_uuid(),
  card_id uuid not null references public.cards(id) on delete cascade,
  board_id uuid not null references public.boards(id) on delete cascade,
  file_name text not null,
  mime_type text not null default 'application/octet-stream',
  size_bytes bigint not null default 0 check (size_bytes >= 0),
  storage_path text not null unique,
  is_image boolean not null default false,
  uploaded_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now()
);

create index if not exists idx_card_attachments_card_id
  on public.card_attachments (card_id, created_at desc);

create index if not exists idx_card_attachments_board_id
  on public.card_attachments (board_id);

alter table public.card_attachments enable row level security;

drop policy if exists "card_attachments_select_member" on public.card_attachments;
create policy "card_attachments_select_member"
  on public.card_attachments
  for select
  to authenticated
  using (private.is_board_member(board_id));

drop policy if exists "card_attachments_insert_editor" on public.card_attachments;
create policy "card_attachments_insert_editor"
  on public.card_attachments
  for insert
  to authenticated
  with check (private.can_edit_board(board_id));

drop policy if exists "card_attachments_delete_editor" on public.card_attachments;
create policy "card_attachments_delete_editor"
  on public.card_attachments
  for delete
  to authenticated
  using (private.can_edit_board(board_id));

grant select, insert, delete on public.card_attachments to authenticated;

-- 2) Colunas de HP (pomodoros concluídos) e capa em public.cards
alter table public.cards
  add column if not exists pomodoros_completed integer not null default 0
    check (pomodoros_completed >= 0);

alter table public.cards
  add column if not exists cover_attachment_id uuid
    references public.card_attachments(id) on delete set null;

-- Backfill de pomodoros concluídos já registrados em pomodoro_sessions
update public.cards c
   set pomodoros_completed = sub.cnt
  from (
    select card_id, count(*)::integer as cnt
      from public.pomodoro_sessions
     where card_id is not null
       and phase = 'focus'
       and status = 'completed'
     group by card_id
  ) sub
 where c.id = sub.card_id
   and c.pomodoros_completed < sub.cnt;

-- 3) Atualizar RPC complete_pomodoro_session para causar dano no HP (incrementar pomodoros_completed)
create or replace function public.complete_pomodoro_session(p_session_id uuid)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_phase text;
  v_card_id uuid;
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
  returning phase, card_id into v_phase, v_card_id;

  if not found then
    return 0;
  end if;

  if v_phase = 'focus' then
    v_xp := 10;
    perform private.record_xp_event(v_uid, 'pomodoro', p_session_id, v_xp);

    if v_card_id is not null then
      update public.cards
         set pomodoros_completed = pomodoros_completed + 1
       where id = v_card_id;
    end if;
  end if;

  return v_xp;
end;
$$;

revoke execute on function public.complete_pomodoro_session(uuid) from public, anon;
grant execute on function public.complete_pomodoro_session(uuid) to authenticated;

-- 4) Bucket privado card-attachments no Supabase Storage (limite 15 MB por arquivo)
insert into storage.buckets (id, name, public, file_size_limit)
values ('card-attachments', 'card-attachments', false, 15728640)
on conflict (id) do update
  set file_size_limit = excluded.file_size_limit;

drop policy if exists "card_attachments_storage_select" on storage.objects;
create policy "card_attachments_storage_select"
  on storage.objects
  for select
  to authenticated
  using (
    bucket_id = 'card-attachments'
    and (storage.foldername(name))[1] ~ '^[0-9a-fA-F-]{36}$'
    and private.is_board_member(((storage.foldername(name))[1])::uuid)
  );

drop policy if exists "card_attachments_storage_insert" on storage.objects;
create policy "card_attachments_storage_insert"
  on storage.objects
  for insert
  to authenticated
  with check (
    bucket_id = 'card-attachments'
    and (storage.foldername(name))[1] ~ '^[0-9a-fA-F-]{36}$'
    and private.can_edit_board(((storage.foldername(name))[1])::uuid)
  );

drop policy if exists "card_attachments_storage_delete" on storage.objects;
create policy "card_attachments_storage_delete"
  on storage.objects
  for delete
  to authenticated
  using (
    bucket_id = 'card-attachments'
    and (storage.foldername(name))[1] ~ '^[0-9a-fA-F-]{36}$'
    and private.can_edit_board(((storage.foldername(name))[1])::uuid)
  );
