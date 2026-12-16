# POMQUEST

Aplicativo de gestão de tempo em cards (estilo Trello) + Pomodoro + gamificação minimalista de RPG, feito para pessoas com TDAH (**Web + Android**).

👉 **Preview online (Versão Web + Simulador do App Android):** https://caburito.github.io/POMQUEST/

## Stack
- **Flutter** (Web e Android em uma única base de código)
- **Riverpod** (estado) + **go_router** (rotas)
- **Supabase** (Auth com Google e e-mail/senha, Postgres com RLS, Realtime)

## Documentação
- [Especificação do MVP](docs/ESPECIFICACAO_MVP.md)
- [Guia prático para continuar em casa](docs/GUIA_CONTINUAR_EM_CASA.md)

## Como rodar

Como a URL e a *Publishable key* (pública) do Supabase já estão como padrão em `lib/core/config/env.dart`, basta rodar:
```bash
flutter pub get
flutter run -d chrome
```

## Roadmap do MVP
- [x] **Fase 0 — Fundação:** projeto Flutter, tema grafite/cards, schema Supabase + RLS em schema `private`, login Google e e-mail/senha, shell responsivo.
- [x] **Fase 1 — Quadros:** CRUD de quadros, colunas, cards, checklist com próximo passo, compartilhamento por convite e realtime.
- [x] **Fase 2 — Hoje + ritual:** seleção automática das 3 urgências (atrasadas de ontem → urgência → prazo/horário), ajuste manual e animação "Um passo de cada vez".
- [x] **Fase 3 — Pomodoro:** botão flutuante contextual ao card aberto, mini timer flutuante, durações configuráveis (10/2, 25/5, 50/10), sincronização em tempo real no Supabase (+10 XP por foco) e alertas/aba web.
- [x] **Fase 4 — Gestos + XP:** gestos nos cards (→ concluir com animação minimalista de dano de boss + XP + Desfazer, ← atacar com Pomodoro, ↑ curto + segurar abrir, segurar menu rápido), drag & drop entre colunas, hover/atalhos Web, responsáveis/Raids (`×1,5`) e histórico de XP.
- [x] **Fase 5 — Offline + lembretes:** cache local + fila de sincronização offline (checklist e conclusão de cards), banner de status offline, lembretes agendados antes do horário de entrega (antecedência configurável) e bônus diário `+30 XP`.
- [x] **Fase 6 — Polimento:** acessibilidade (`Semantics`, ações de leitor de tela e alvos ≥ 48 dp), permissões/desugaring Android 13+, guia de produção ([docs/PRODUCAO_E_LOGO.md](docs/PRODUCAO_E_LOGO.md)) e build automático de `.apk` no GitHub Actions.
