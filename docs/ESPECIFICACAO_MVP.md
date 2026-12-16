# Especificação do MVP: POMQUEST (Pomo Quest)

## 1. Visão
App de tarefas em cards (estilo Trello), **web + Android**, pensado para pessoas com TDAH. Reduz a sobrecarga mostrando **"um passo de cada vez"**, tem Pomodoro sempre à mão (botão flutuante contextual) e usa gamificação minimalista de RPG (XP, níveis, raids e "dano no boss") para dar recompensa imediata.

**Princípios:** pouca carga cognitiva · recompensa instantânea · sem punição nem comparação · tudo ao alcance do polegar.

## 2. Decisões de produto
| Tema | Decisão |
|---|---|
| Nome | **POMQUEST** (*Pomo Quest*) |
| Modelo | Gratuito por enquanto (revisar depois) |
| Público | Uso pessoal e colaborativo, foco em TDAH, conta obrigatória |
| Stack | Flutter (Web + Android) + Supabase (Auth, Postgres + RLS, Realtime) |
| Login | Google + e-mail/senha; convite para quadros por e-mail ou link |
| Hierarquia | Usuário → Quadros (pessoais/compartilhados) → Colunas → Cards |
| Papéis | Dono (`owner`), editor (`editor`), leitor (`viewer`) por quadro |
| Card | Título, descrição, checklist, urgência (Alta/Média/Baixa), prazo (data), horário de entrega, responsáveis |
| Colunas padrão | A fazer (`todo`) · Fazendo (`doing`) · Concluído (`done`) — editáveis |
| Gamificação | XP e níveis individuais, sem ranking. **Raid** = card com 2+ responsáveis → XP ×1,5 para cada um |
| Ritual diário | 1ª abertura do dia: loading com tarefas + **"Um passo de cada vez"** → 3 urgências do dia (pode pular/desativar) |
| Seleção das 3 | Automática: atrasadas de ontem → urgência → prazo/horário. Usuário pode trocar, reordenar e fixar |
| Quadros compartilhados | Só entram nas "minhas 3" os cards atribuídos a mim |
| Pomodoro | 25/5, pausa longa de 15 a cada 4 ciclos, tudo configurável (ex.: 10/2) |
| Botão flutuante | Visível em todas as telas. Sem card aberto: "Só iniciar" ou "Escolher tarefa". Com card aberto: pergunta se é para a tarefa atual. Em andamento: vira mini timer flutuante |
| Segundo plano | Android: notificação persistente com timer + alerta. Web: timer no título da aba + notificação do navegador |
| Sincronização | 1 sessão ativa por usuário no servidor (`pomodoro_sessions`), controlável de qualquer dispositivo |
| Offline | Android: leitura + concluir checklist/cards com fila de sync. Web: online |
| Notificações (MVP) | Lembrete antes do horário de entrega (antecedência configurável) |

## 3. Identidade visual
- **Fundo grafite:** `#1F2026` (nunca preto puro) · Superfícies `#2A2C33` / `#34363F`
- **Cards coloridos por urgência** (texto escuro `#1A1B20` sobre o card, raio `28`):
  - Alta: `#FF6B57` coral · espada
  - Média: `#FFD45C` amarelo · escudo
  - Baixa: `#8EE6B5` menta · folha
  - Raid (2+ responsáveis): `#C9A7F5` lilás · estandarte
  - XP/destaque: `#FFB547` âmbar
- **Tipografia:** Space Grotesk, títulos grandes e limpos.
- **Logo (pendente):** escrita "PomQuest" fundindo **O + Q** em um único glifo (escudo + espada). O usuário vai enviar a versão final.

## 4. Gestos no card (Android) e Web
- Rolar ↑↓: rola a lista
- Arrastar ↑ e segurar (~400 ms após deslize curto < ~60 dp sobre o card): abre o card completo
- Arrastar ↓ e segurar: atualiza os cards (sync)
- Arrastar →: concluir → confirmação → animação abstrata/minimalista de "dano de boss" (card pisca/treme, "+XP" sobe) → vai para Concluído
- Arrastar ←: "atacar o boss" — inicia um Pomodoro nesta tarefa e move para Fazendo
- Tocar: abre o detalhe · Segurar: menu rápido (Concluir · Pomodoro · Editar · Mover para…) · Segurar mais e arrastar: drag & drop entre colunas/posições
- **Web:** clique abre, botões no hover, drag & drop entre colunas, atalhos `Enter`, `C`, `P`.

## 5. XP (versão inicial — revisar após Fase 4)
- Item de checklist: `5 XP`
- Card concluído: `20 XP` (`+10 XP` se urgência alta)
- Pomodoro de foco completo: `10 XP`
- Bônus 3 do dia concluídas: `30 XP`
- Raid: XP do card × `1,5` para cada responsável
- Nível *n* exige `100 × n` XP para subir. Tudo calculado no servidor (`private.record_xp_event`).

## 6. Roadmap e status atual
- [x] **Fase 0 — Fundação:** Flutter, tema, Supabase + RLS (`private.*`) + `GRANT`s, auth Google/e-mail/usuário Admin, troca de e-mail e senha na conta, botão "Continuar sem conta", shell responsivo e deploy automático no GitHub Pages (com simulador Web ↔ App Android exclusivo da conta Admin no desktop e abertura 100% nativa em celulares reais).
- [x] **Fase 1 — Quadros:** CRUD de quadros, colunas, cards, checklist com próximo passo em destaque, compartilhamento/convites e realtime.
- [x] **Fase 2 — Hoje + ritual:** algoritmo das 3 urgências (atrasadas de ontem → urgência → prazo/horário), ajuste manual e animação "Um passo de cada vez" (com opção de pular e desativar nas configurações).
- [x] **Fase 3 — Pomodoro:** FAB contextual (identifica card aberto ou permite escolher tarefa / só iniciar), mini timer flutuante, durações configuráveis (25/5/15, 10/2, 50/10, etc.), sessão única sincronizada no Supabase (+10 XP por foco), timer no título da aba web + som/notificação e notificação persistente no Android.
- [x] **Fase 4 — Gestos + XP:** gestos nos cards (↑+segurar abre, ↓+segurar sync, → concluir com animação abstrata/minimalista de dano de boss + XP subindo + Desfazer, ← atacar o boss iniciando pomodoro), menu de segurar, drag & drop entre colunas, hover/atalhos Web, responsáveis/Raids (`×1,5`) e histórico de XP no Perfil.
- [x] **Fase 5 — Offline + lembretes:** cache local + fila de sincronização offline para leitura, checklist e conclusão de cards (com banner e botão "Sincronizar"), lembretes locais antes do horário de entrega (configurável em Config.) e bônus diário `+30 XP` (`claim_daily_focus_bonus`).
- [x] **Fase 6 — Polimento:** acessibilidade (`Semantics` + `CustomSemanticsAction` + alvos ≥ 48 dp), permissões e desugaring Android 13+, workflow de build automático do APK Android (`build-android.yml`) e guia de produção/logo (`docs/PRODUCAO_E_LOGO.md`). Pendentes de entrega pelo usuário: arte final do logo e ativação do Google OAuth no painel Supabase.
