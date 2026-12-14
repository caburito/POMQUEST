# POMQUEST

Aplicativo de gestão de tempo em cards (estilo Trello) + Pomodoro + gamificação minimalista de RPG, feito para pessoas com TDAH (**Web + Android**).

## Stack
- **Flutter** (Web e Android em uma única base de código)
- **Riverpod** (estado) + **go_router** (rotas)
- **Supabase** (Auth com Google e e-mail/senha, Postgres com RLS, Realtime)

## Como rodar

1. Copie `env.example.json` para `env.json` e preencha com as credenciais do seu projeto no [Supabase](https://supabase.com):
   ```bash
   cp env.example.json env.json
   ```
2. Aplique a migração inicial em `supabase/migrations/20261214000001_init_pomquest.sql` no SQL Editor do Supabase (ou via CLI).
3. No painel do Supabase (**Authentication → URL Configuration**), adicione o redirect mobile:
   - `com.pomquest.pomquest://login-callback`
4. Rode no navegador ou Android:
   ```bash
   flutter run -d chrome --dart-define-from-file=env.json
   ```

> Sem `env.json`, o app abre em **modo preview** para testar o tema e a navegação.

## Roadmap do MVP
- [x] **Fase 0 — Fundação:** projeto Flutter, tema grafite/cards, schema Supabase + RLS em schema `private`, login Google e e-mail/senha, shell responsivo.
- [ ] **Fase 1 — Quadros:** CRUD de quadros, colunas, cards, checklist, compartilhamento e realtime.
- [ ] **Fase 2 — Hoje + ritual:** seleção automática das 3 urgências + animação "um passo de cada vez".
- [ ] **Fase 3 — Pomodoro:** botão flutuante contextual, mini timer, sincronização entre dispositivos e notificações.
- [ ] **Fase 4 — Gestos + XP:** gestos nos cards, arrastar e soltar, XP/níveis, raids e animação de "dano de boss".
- [ ] **Fase 5 — Offline + lembretes:** cache local (Drift) no Android + lembretes de entrega.
- [ ] **Fase 6 — Polimento:** acessibilidade, testes com usuários e publicação.
