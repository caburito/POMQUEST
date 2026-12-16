# Checklist Final de Produção (Google Login, Logo e Play Store)

## 1. Como baixar e instalar o App Android (.apk) agora
A cada `git push` na branch `main`, o workflow **Build POMQUEST Android APK** gera automaticamente o arquivo `app-release.apk`:
1. Acesse https://github.com/caburito/POMQUEST/actions
2. Abra a execução mais recente de **Build POMQUEST Android APK**
3. Baixe o artifact **`pomquest-android-apk`** e instale o `app-release.apk` no seu celular Android.

## 2. Como ativar o Login com Google no Supabase
1. No [Google Cloud Console](https://console.cloud.google.com), crie um **OAuth Client ID** (Web) com Redirect URI:
   - `https://pqmdirdeiachrlyayipg.supabase.co/auth/v1/callback`
2. No painel do Supabase (**Authentication → Providers → Google**), ative o provedor e cole o **Client ID** e **Client Secret**.
3. Em **Authentication → URL Configuration**:
   - **Site URL:** `https://caburito.github.io/POMQUEST/`
   - **Redirect URLs:** adicione `https://caburito.github.io/POMQUEST/` e `com.pomquest.pomquest://login-callback`

## 3. Como aplicar o Logo definitivo (PomQuest)
Assim que você enviar a arte final do logo (escudo + espada fundindo O+Q), basta gerar os ícones em:
- `android/app/src/main/res/mipmap-*/ic_launcher.png`
- `web/icons/Icon-192.png`, `web/icons/Icon-512.png`, `web/favicon.png`
