# Guia Prático: Como continuar o POMQUEST no seu PC de casa

Tudo o que você precisa já está salvo na nuvem:
- **Código:** https://github.com/caburito/POMQUEST
- **Preview online (Web + Simulador Android):** https://caburito.github.io/POMQUEST/

> Como a URL e a *Publishable key* (chave pública) do Supabase já estão configuradas como padrão no código, você **não precisa criar `env.json`** para rodar em casa.

---

## Opção mais fácil (deixar o Antigravity fazer tudo por você)

1. Abra o **Antigravity** no seu PC de casa.
2. Inicie uma nova conversa e cole este texto:

```text
Quero continuar meu projeto POMQUEST que está no meu GitHub: https://github.com/caburito/POMQUEST.

Por favor:
1. Verifique se Git, GitHub CLI (gh) e Flutter estão instalados aqui (se faltar algum, instale para mim e me dê o código de login do GitHub).
2. Clone o repositório caburito/POMQUEST em uma pasta local e rode `flutter pub get`.
3. Leia `docs/ESPECIFICACAO_MVP.md` e `README.md` para ver tudo que já concluímos (Fases 0 a 5 + deploy automático no GitHub Pages).
4. Suba o app localmente para conferirmos e vamos iniciar a Fase 6 (Polimento, logo definitivo, Google Login e build Android).
```

3. Se o GitHub pedir login, ele vai mostrar um código de 8 letras — basta abrir https://github.com/login/device, colar o código e clicar em **Authorize**.

---

## Se quiser fazer manualmente no Terminal (Windows, Mac ou Linux)

1. Instale **Git** (https://git-scm.com) e **Flutter** (https://docs.flutter.dev/get-started/install).
2. Baixe o projeto e instale as bibliotecas:
   ```bash
   git clone https://github.com/caburito/POMQUEST.git
   cd POMQUEST
   flutter pub get
   ```
3. Rode no navegador:
   ```bash
   flutter run -d chrome
   ```

---

## Rotina rápida quando alternar entre trabalho e casa

- **Antes de começar a mexer:**
  ```bash
  git pull
  ```
- **Quando terminar de mexer:**
  ```bash
  git add .
  git commit -m "descreva o que foi feito"
  git push
  ```

---

## Dica: se quiser desconectar sua conta do PC do trabalho depois
No Terminal do Mac do trabalho:
```bash
~/.local/bin/gh auth logout
```
E depois pode apagar as pastas locais `pomoquest` e `POMQUEST` — tudo continuará salvo com segurança no GitHub e no Supabase.
