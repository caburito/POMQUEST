-- POMQUEST — Migração Fase 1
-- 1) Trigger ao criar um quadro: adiciona o criador como owner em board_members
--    e cria as 3 colunas padrão (A fazer · Fazendo · Concluído).
-- 2) Função RPC segura para aceitar convite por link/token.

create or replace function private.handle_new_board()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.board_members (board_id, user_id, role)
  values (new.id, new.owner_id, 'owner')
  on conflict (board_id, user_id) do nothing;

  insert into public.lists (board_id, title, kind, position) values
    (new.id, 'A fazer', 'todo', 1000),
    (new.id, 'Fazendo', 'doing', 2000),
    (new.id, 'Concluído', 'done', 3000);

  return new;
end;
$$;

revoke execute on function private.handle_new_board() from public, anon, authenticated;

drop trigger if exists on_board_created on public.boards;
create trigger on_board_created
  after insert on public.boards
  for each row execute procedure private.handle_new_board();

-- Evita duplicar colunas/membro no handle_new_user (agora o trigger on_board_created cuida disso)
create or replace function private.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_name text;
begin
  v_name := coalesce(
    new.raw_user_meta_data ->> 'full_name',
    new.raw_user_meta_data ->> 'name',
    split_part(coalesce(new.email, ''), '@', 1),
    'Aventureiro'
  );

  insert into public.profiles (id, name, avatar_url)
  values (
    new.id,
    v_name,
    new.raw_user_meta_data ->> 'avatar_url'
  )
  on conflict (id) do nothing;

  insert into public.boards (title, owner_id, is_personal)
  values ('Meu Quadro', new.id, true);

  return new;
end;
$$;

-- Aceita um convite válido pelo token e retorna o board_id.
create or replace function public.accept_board_invite(p_token text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_invite public.invites%rowtype;
begin
  if v_uid is null then
    raise exception 'Usuário não autenticado';
  end if;

  select *
    into v_invite
    from public.invites
   where token = p_token
     and accepted_at is null
     and expires_at > now()
   limit 1;

  if not found then
    raise exception 'Convite inválido ou expirado';
  end if;

  insert into public.board_members (board_id, user_id, role)
  values (v_invite.board_id, v_uid, v_invite.role)
  on conflict (board_id, user_id) do update
    set role = excluded.role;

  update public.boards
     set is_personal = false,
         updated_at = now()
   where id = v_invite.board_id;

  update public.invites
     set accepted_at = now()
   where id = v_invite.id;

  return v_invite.board_id;
end;
$$;

revoke execute on function public.accept_board_invite(text) from public, anon;
grant execute on function public.accept_board_invite(text) to authenticated;
