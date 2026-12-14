-- POMQUEST — Permissões explícitas de tabela para a Data API (PostgREST)
-- A autorização por linha permanece controlada pelas políticas de RLS.

grant usage on schema public to anon, authenticated;

grant select, insert, update, delete on table
  public.profiles,
  public.boards,
  public.board_members,
  public.invites,
  public.lists,
  public.cards,
  public.card_assignees,
  public.checklist_items,
  public.pomodoro_sessions,
  public.daily_focus
to authenticated;

grant select on table public.xp_events to authenticated;

alter default privileges in schema public
  grant select, insert, update, delete on tables to authenticated;
