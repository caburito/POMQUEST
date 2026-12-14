-- POMQUEST — Schema inicial (Fase 0)
-- Inclui tabelas, índices, funções auxiliares em schema privado, RLS, XP server-side e Realtime.

create extension if not exists "pgcrypto";

create schema if not exists private;
grant usage on schema private to authenticated;

-- ============================================================================
-- 1. Tabelas
-- ============================================================================

create table if not exists public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  name text not null default '',
  avatar_url text,
  xp_total integer not null default 0 check (xp_total >= 0),
  level integer not null default 1 check (level >= 1),
  pomodoro_settings jsonb not null default '{
    "focus_min": 25,
    "short_break_min": 5,
    "long_break_min": 15,
    "cycles_before_long_break": 4
  }'::jsonb,
  prefs jsonb not null default '{
    "daily_ritual_enabled": true,
    "deadline_reminder_min": 60
  }'::jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.boards (
  id uuid primary key default gen_random_uuid(),
  title text not null,
  owner_id uuid not null references public.profiles (id) on delete cascade,
  is_personal boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.board_members (
  board_id uuid not null references public.boards (id) on delete cascade,
  user_id uuid not null references public.profiles (id) on delete cascade,
  role text not null check (role in ('owner', 'editor', 'viewer')),
  created_at timestamptz not null default now(),
  primary key (board_id, user_id)
);

create table if not exists public.invites (
  id uuid primary key default gen_random_uuid(),
  board_id uuid not null references public.boards (id) on delete cascade,
  email text,
  token text not null unique default encode(extensions.gen_random_bytes(16), 'hex'),
  role text not null check (role in ('editor', 'viewer')),
  created_by uuid not null references public.profiles (id) on delete cascade,
  expires_at timestamptz not null default (now() + interval '7 days'),
  accepted_at timestamptz,
  created_at timestamptz not null default now()
);

create table if not exists public.lists (
  id uuid primary key default gen_random_uuid(),
  board_id uuid not null references public.boards (id) on delete cascade,
  title text not null,
  kind text not null default 'custom' check (kind in ('todo', 'doing', 'done', 'custom')),
  position double precision not null default 0,
  created_at timestamptz not null default now()
);

create table if not exists public.cards (
  id uuid primary key default gen_random_uuid(),
  list_id uuid not null references public.lists (id) on delete cascade,
  title text not null,
  description text not null default '',
  urgency text not null default 'medium' check (urgency in ('high', 'medium', 'low')),
  due_date date,
  due_time time,
  completed_at timestamptz,
  position double precision not null default 0,
  created_by uuid references public.profiles (id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.card_assignees (
  card_id uuid not null references public.cards (id) on delete cascade,
  user_id uuid not null references public.profiles (id) on delete cascade,
  assigned_at timestamptz not null default now(),
  primary key (card_id, user_id)
);

create table if not exists public.checklist_items (
  id uuid primary key default gen_random_uuid(),
  card_id uuid not null references public.cards (id) on delete cascade,
  text text not null,
  done boolean not null default false,
  position double precision not null default 0,
  created_at timestamptz not null default now()
);

create table if not exists public.pomodoro_sessions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles (id) on delete cascade,
  card_id uuid references public.cards (id) on delete set null,
  phase text not null check (phase in ('focus', 'short_break', 'long_break')),
  status text not null check (status in ('active', 'paused', 'completed', 'cancelled')),
  duration_s integer not null check (duration_s > 0),
  started_at timestamptz not null default now(),
  paused_at timestamptz,
  pause_total_s integer not null default 0 check (pause_total_s >= 0),
  ended_at timestamptz
);

create unique index if not exists idx_one_running_pomodoro_per_user
  on public.pomodoro_sessions (user_id)
  where status in ('active', 'paused');

create table if not exists public.xp_events (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles (id) on delete cascade,
  source text not null check (
    source in ('checklist_item', 'card', 'raid', 'pomodoro', 'daily_bonus', 'undo')
  ),
  ref_id uuid,
  amount integer not null,
  created_at timestamptz not null default now()
);

create table if not exists public.daily_focus (
  user_id uuid not null references public.profiles (id) on delete cascade,
  day date not null,
  card_ids uuid[] not null default '{}',
  customized boolean not null default false,
  updated_at timestamptz not null default now(),
  primary key (user_id, day)
);

-- Índices
create index if not exists idx_boards_owner on public.boards (owner_id);
create index if not exists idx_board_members_user on public.board_members (user_id);
create index if not exists idx_invites_board on public.invites (board_id);
create index if not exists idx_invites_created_by on public.invites (created_by);
create index if not exists idx_lists_board on public.lists (board_id, position);
create index if not exists idx_cards_list on public.cards (list_id, position);
create index if not exists idx_cards_created_by on public.cards (created_by);
create index if not exists idx_cards_due on public.cards (due_date, due_time) where completed_at is null;
create index if not exists idx_card_assignees_user on public.card_assignees (user_id);
create index if not exists idx_checklist_card on public.checklist_items (card_id, position);
create index if not exists idx_pomodoro_user_started on public.pomodoro_sessions (user_id, started_at desc);
create index if not exists idx_pomodoro_card on public.pomodoro_sessions (card_id);
create index if not exists idx_xp_user_created on public.xp_events (user_id, created_at desc);

-- ============================================================================
-- 2. Funções auxiliares (schema private) & XP
-- ============================================================================

create or replace function private.is_board_member(p_board_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.board_members bm
    where bm.board_id = p_board_id
      and bm.user_id = (select auth.uid())
  );
$$;

create or replace function private.can_edit_board(p_board_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.board_members bm
    where bm.board_id = p_board_id
      and bm.user_id = (select auth.uid())
      and bm.role in ('owner', 'editor')
  );
$$;

create or replace function private.is_board_owner(p_board_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.board_members bm
    where bm.board_id = p_board_id
      and bm.user_id = (select auth.uid())
      and bm.role = 'owner'
  );
$$;

revoke execute on function private.is_board_member(uuid) from public, anon;
grant execute on function private.is_board_member(uuid) to authenticated;

revoke execute on function private.can_edit_board(uuid) from public, anon;
grant execute on function private.can_edit_board(uuid) to authenticated;

revoke execute on function private.is_board_owner(uuid) from public, anon;
grant execute on function private.is_board_owner(uuid) to authenticated;

create or replace function public.level_for_xp(p_xp integer)
returns integer
language plpgsql
immutable
set search_path = ''
as $$
declare
  v_level integer := 1;
  v_remaining integer := greatest(p_xp, 0);
begin
  while v_remaining >= (100 * v_level) loop
    v_remaining := v_remaining - (100 * v_level);
    v_level := v_level + 1;
  end loop;
  return v_level;
end;
$$;

create or replace function private.record_xp_event(
  p_user_id uuid,
  p_source text,
  p_ref_id uuid,
  p_amount integer
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_new_total integer;
begin
  insert into public.xp_events (user_id, source, ref_id, amount)
  values (p_user_id, p_source, p_ref_id, p_amount);

  update public.profiles
     set xp_total = greatest(0, xp_total + p_amount),
         updated_at = now()
   where id = p_user_id
  returning xp_total into v_new_total;

  update public.profiles
     set level = public.level_for_xp(v_new_total)
   where id = p_user_id;
end;
$$;

revoke execute on function private.record_xp_event(uuid, text, uuid, integer) from public, anon, authenticated;

create or replace function private.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_board_id uuid;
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
  values ('Meu Quadro', new.id, true)
  returning id into v_board_id;

  insert into public.board_members (board_id, user_id, role)
  values (v_board_id, new.id, 'owner');

  insert into public.lists (board_id, title, kind, position) values
    (v_board_id, 'A fazer', 'todo', 1000),
    (v_board_id, 'Fazendo', 'doing', 2000),
    (v_board_id, 'Concluído', 'done', 3000);

  return new;
end;
$$;

revoke execute on function private.handle_new_user() from public, anon, authenticated;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute procedure private.handle_new_user();

-- ============================================================================
-- 3. Row Level Security (RLS)
-- ============================================================================

alter table public.profiles enable row level security;
alter table public.boards enable row level security;
alter table public.board_members enable row level security;
alter table public.invites enable row level security;
alter table public.lists enable row level security;
alter table public.cards enable row level security;
alter table public.card_assignees enable row level security;
alter table public.checklist_items enable row level security;
alter table public.pomodoro_sessions enable row level security;
alter table public.xp_events enable row level security;
alter table public.daily_focus enable row level security;

create policy "profiles_select_own_or_teammates" on public.profiles
  for select to authenticated
  using (
    id = (select auth.uid())
    or exists (
      select 1
      from public.board_members bm1
      join public.board_members bm2 on bm1.board_id = bm2.board_id
      where bm1.user_id = (select auth.uid())
        and bm2.user_id = profiles.id
    )
  );

create policy "profiles_update_own" on public.profiles
  for update to authenticated
  using (id = (select auth.uid()))
  with check (id = (select auth.uid()));

create policy "boards_select_members" on public.boards
  for select to authenticated
  using (private.is_board_member(id));

create policy "boards_insert_owner" on public.boards
  for insert to authenticated
  with check (owner_id = (select auth.uid()));

create policy "boards_update_editors" on public.boards
  for update to authenticated
  using (private.can_edit_board(id))
  with check (private.can_edit_board(id));

create policy "boards_delete_owner" on public.boards
  for delete to authenticated
  using (private.is_board_owner(id));

create policy "board_members_select" on public.board_members
  for select to authenticated
  using (private.is_board_member(board_id));

create policy "board_members_insert_owner" on public.board_members
  for insert to authenticated
  with check (private.is_board_owner(board_id));

create policy "board_members_update_owner" on public.board_members
  for update to authenticated
  using (private.is_board_owner(board_id))
  with check (private.is_board_owner(board_id));

create policy "board_members_delete_owner" on public.board_members
  for delete to authenticated
  using (private.is_board_owner(board_id));

create policy "invites_select_owner" on public.invites
  for select to authenticated
  using (private.is_board_owner(board_id));

create policy "invites_insert_owner" on public.invites
  for insert to authenticated
  with check (private.is_board_owner(board_id) and created_by = (select auth.uid()));

create policy "invites_update_owner" on public.invites
  for update to authenticated
  using (private.is_board_owner(board_id))
  with check (private.is_board_owner(board_id));

create policy "invites_delete_owner" on public.invites
  for delete to authenticated
  using (private.is_board_owner(board_id));

create policy "lists_select_members" on public.lists
  for select to authenticated
  using (private.is_board_member(board_id));

create policy "lists_insert_editors" on public.lists
  for insert to authenticated
  with check (private.can_edit_board(board_id));

create policy "lists_update_editors" on public.lists
  for update to authenticated
  using (private.can_edit_board(board_id))
  with check (private.can_edit_board(board_id));

create policy "lists_delete_editors" on public.lists
  for delete to authenticated
  using (private.can_edit_board(board_id));

create policy "cards_select_members" on public.cards
  for select to authenticated
  using (
    exists (
      select 1 from public.lists l
      where l.id = cards.list_id and private.is_board_member(l.board_id)
    )
  );

create policy "cards_insert_editors" on public.cards
  for insert to authenticated
  with check (
    exists (
      select 1 from public.lists l
      where l.id = cards.list_id and private.can_edit_board(l.board_id)
    )
  );

create policy "cards_update_editors" on public.cards
  for update to authenticated
  using (
    exists (
      select 1 from public.lists l
      where l.id = cards.list_id and private.can_edit_board(l.board_id)
    )
  )
  with check (
    exists (
      select 1 from public.lists l
      where l.id = cards.list_id and private.can_edit_board(l.board_id)
    )
  );

create policy "cards_delete_editors" on public.cards
  for delete to authenticated
  using (
    exists (
      select 1 from public.lists l
      where l.id = cards.list_id and private.can_edit_board(l.board_id)
    )
  );

create policy "card_assignees_select" on public.card_assignees
  for select to authenticated
  using (
    exists (
      select 1
      from public.cards c
      join public.lists l on l.id = c.list_id
      where c.id = card_assignees.card_id
        and private.is_board_member(l.board_id)
    )
  );

create policy "card_assignees_insert" on public.card_assignees
  for insert to authenticated
  with check (
    exists (
      select 1
      from public.cards c
      join public.lists l on l.id = c.list_id
      where c.id = card_assignees.card_id
        and private.can_edit_board(l.board_id)
    )
  );

create policy "card_assignees_delete" on public.card_assignees
  for delete to authenticated
  using (
    exists (
      select 1
      from public.cards c
      join public.lists l on l.id = c.list_id
      where c.id = card_assignees.card_id
        and private.can_edit_board(l.board_id)
    )
  );

create policy "checklist_select" on public.checklist_items
  for select to authenticated
  using (
    exists (
      select 1
      from public.cards c
      join public.lists l on l.id = c.list_id
      where c.id = checklist_items.card_id
        and private.is_board_member(l.board_id)
    )
  );

create policy "checklist_insert" on public.checklist_items
  for insert to authenticated
  with check (
    exists (
      select 1
      from public.cards c
      join public.lists l on l.id = c.list_id
      where c.id = checklist_items.card_id
        and private.can_edit_board(l.board_id)
    )
  );

create policy "checklist_update" on public.checklist_items
  for update to authenticated
  using (
    exists (
      select 1
      from public.cards c
      join public.lists l on l.id = c.list_id
      where c.id = checklist_items.card_id
        and private.can_edit_board(l.board_id)
    )
  )
  with check (
    exists (
      select 1
      from public.cards c
      join public.lists l on l.id = c.list_id
      where c.id = checklist_items.card_id
        and private.can_edit_board(l.board_id)
    )
  );

create policy "checklist_delete" on public.checklist_items
  for delete to authenticated
  using (
    exists (
      select 1
      from public.cards c
      join public.lists l on l.id = c.list_id
      where c.id = checklist_items.card_id
        and private.can_edit_board(l.board_id)
    )
  );

create policy "pomodoro_own" on public.pomodoro_sessions
  for all to authenticated
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()));

create policy "xp_events_select_own" on public.xp_events
  for select to authenticated
  using (user_id = (select auth.uid()));

create policy "daily_focus_own" on public.daily_focus
  for all to authenticated
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()));

-- ============================================================================
-- 4. Realtime
-- ============================================================================

alter publication supabase_realtime add table public.cards;
alter publication supabase_realtime add table public.checklist_items;
alter publication supabase_realtime add table public.pomodoro_sessions;
