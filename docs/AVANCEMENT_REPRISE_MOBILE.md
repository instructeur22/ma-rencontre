# État d'avancement et guide de reprise — AKWABA Mobile (Flutter Android & iOS)

**Dernière mise à jour :** 2026-12-06  
**Dépôt principal :** `/mnt/c/wamp64/www/ma-rencontre` (branche `main`, dernier commit backend/cloud `d026393`)  
**Projet Flutter :** `/mnt/c/wamp64/www/ma-rencontre/mobile` (**suivi par Git depuis le commit `c832eb2`**)

---

## 1. Synthèse exécutive (vérifiée en direct)

| Indicateur | État observé |
| :--- | :--- |
| **`flutter analyze`** (`mobile/`) | **0 erreur / 0 avertissement** (`No issues found!`) |
| **`flutter test`** (`mobile/`) | **198 réussis / 0 échec** (198 tests au total) — M4 corrigé le 2026-12-06 |
| **`flutter build apk --debug`** | ✅ `mobile/build/app/outputs/flutter-apk/app-debug.apk` recompilé le 2026-12-06 (inclut M2–M7) |
| **M6 / M7** | ✅ Routeur câblé (6 onglets réels + badges + `/chat/:matchId`), `tool/verify_sandbox_live.dart` 4/4 HTTP 200 |
| **iOS (prêt pour Xcode)** | `mobile/ios/Podfile` + `mobile/ios/Runner/Info.plist` configurés (`NSMicrophoneUsageDescription`, `NSCameraUsageDescription`, `NSPhotoLibraryUsageDescription`, `LSApplicationQueriesSchemes: https`) |
| **Backend Render Sandbox** | `https://akwaba-api-oc6l.onrender.com/api/v1` \| WS `wss://akwaba-api-oc6l.onrender.com/ws` (PostgreSQL Neon Francfort, démo & GeniusPay Sandbox actifs) |

---

## 2. Environnement technique & règles critiques de reprise

1. **SDK Linux obligatoire dans `PATH` :**
   ```bash
   export PATH="/home/instructeur/dev/flutter/bin:/home/instructeur/Android/Sdk/cmdline-tools/latest/bin:/home/instructeur/Android/Sdk/platform-tools:$PATH"
   ```
   *(Ne pas utiliser `/mnt/c/dev/flutter/bin/flutter` sous WSL2.)*
2. **SDK & dépendances (`mobile/pubspec.yaml`) :**
   - Flutter `3.47.7` / Dart `3.13.5` (`sdk: ^3.13.0`), Android SDK 36 (`minSdk 24`, `compileSdk 36`, `targetSdk 36`), iOS `15.0`.
   - `flutter_riverpod: ^3.5.0` (utiliser `Notifier` / `AsyncNotifier` ; `StateNotifierProvider` n'est pas exporté).
   - `dio: ^5.11.1`, `go_router: ^18.1.4`, `web_socket_channel: ^3.0.3`, `flutter_secure_storage: ^11.2.0`, `just_audio: ^0.10.6`, `record: ^7.2.0`, `image_picker: ^1.2.4`, `geniuspay_flutter: ^1.0.0`, `in_app_purchase: ^3.3.1`, `url_launcher: ^6.3.3`, `webview_flutter: ^4.14.1`, `cached_network_image: ^4.0.7`, `google_fonts: ^9.0.0`, `mocktail: ^1.0.5`.
3. **Règles de parité API / WebSocket :**
   - **WebSocket (`RealtimeSocket`) :** Render tourne avec `NODE_ENV=production` → toujours appeler `POST /api/v1/auth/ws-ticket` puis ouvrir `wss://akwaba-api-oc6l.onrender.com/ws?ticket=<ticket>`. Arrêter la reconnexion sur close `4004`.
   - **Audio (`Voix d'Abidjan`) :** `server/routes/chat.js` accepte `wav` ou `mp4` (pas `m4a` comme sous-chaîne MIME) → envoyer `mimeType: 'audio/mp4'` ou `'audio/wav'`.
   - **Check-in quotidien :** `POST /api/v1/wallet/daily-checkin` renvoie HTTP `400` avec `{success: false, data: {ok: false, alreadyClaimed: true, message}}` sans objet `error`.
   - **GeniusPay Sandbox :** `publicConfig.paymentSandboxUi` vaut `false` sur Render → utiliser le flux réel `checkoutUrl` + polling `GET /payments/:reference/status` + événement WS `payment_completed`.
   - **Timeouts `Dio` :** `>= 45s` pour absorber le réveil à froid de Render Free (~50 s).

---

## 3. Avancement détaillé par jalon

### Jalons terminés et validés (`Gate PASS & CLEAN`)

- **Étape 0 — Survey & Architecture :** 43 fonctionnalités mappées sur M1–M7 dans `PROJECT.md`.
- **M1 — Fondation, plateformes, `core/` & `auth/` :**
  - `lib/main.dart`, `lib/app/app.dart`, `lib/app/router.dart` (squelette `go_router` avec placeholders sur les onglets Découvrir/Safe Dates/Matchs/Salon/Cauris/Profil).
  - `lib/core/` (`app_config.dart`, `api_client.dart`, `api_exception.dart`, `secure_storage.dart`, `realtime_socket.dart`, `akwaba_theme.dart`, `akwaba_logo.dart`, `french_formatters.dart`, `legal_modal.dart`, `trust_badge.dart`).
  - `lib/features/auth/` (`auth_models.dart`, `auth_repository.dart`, `auth_controller.dart`, `phone_validator.dart`, `welcome_auth_screen.dart`, `whatsapp_otp_screen.dart`, `forgot_password_screen.dart`, `login_form.dart`, `register_form.dart`, `sandbox_status_pill.dart`, `profile_m1_placeholder_screen.dart`).
  - **Tests :** 6 fichiers dans `test/core/` + 6 fichiers dans `test/features/auth/` (dont `test_fixtures.dart`), 100 % verts.
- **M2 — Voix d'Abidjan, Profil & Bouclier Babi :**
  - `lib/features/voice/` (`voice_models.dart`, `voice_recorder_service.dart`, `voice_player_controller.dart`, `voice_player_widget.dart`).
  - `lib/features/profile/` (`profile_models.dart`, `profile_repository.dart`, `profile_controller.dart`, `profile_tab_screen.dart`, `account_security_card.dart`, `passport_babi_card.dart`, `profile_edit_form.dart`, `voice_bio_studio_card.dart`).
  - `lib/features/safety/` (`safety_models.dart`, `safety_repository.dart`, `safety_controller.dart`, `safety_image_validator.dart`, `safety_verification_screen.dart`, `safety_selfie_card.dart`, `safety_sheet_helper.dart`).
  - **Tests :** 9 fichiers dans `test/features/{voice,profile,safety}/`, 100 % verts.
- **M5 — Portefeuille Cauris, Check-in, GeniusPay Sandbox & abstraction IAP :**
  - `lib/features/payments/` (`payments.dart`, `payment_models.dart`, `wallet_repository.dart`, `wallet_controller.dart`, `payment_orchestrator.dart`, `geniuspay_checkout_launcher.dart`, `iap_billing_adapter.dart`, `wallet_tab_screen.dart`, `geniuspay_checkout_sheet.dart`, `iap_readiness_card.dart`).
  - **Tests :** 8 fichiers dans `test/features/payments/` (dont `payment_fixtures.dart`), 100 % verts.

### Jalons partiellement terminés sur disque (sans Gate final)

- **M3 — Découvrir, Alchimie « Vrai Babi » & Matchs / Admirateurs :**
  - **Fichiers implémentés :**
    - `lib/features/discover/` (`discover.dart`, `discover_models.dart`, `discover_repository.dart`, `discover_controller.dart`, `discover_tab_screen.dart`, `profile_detail_screen.dart`, `compatibility_insights_panel.dart`, `discover_avatar_image.dart`, `discover_card_stack.dart`, `discover_filters_sheet.dart`, `match_celebration_dialog.dart`, `reaction_note_modal.dart`)
    - `lib/features/likes/` (`likes.dart`, `likes_models.dart`, `likes_repository.dart`, `likes_controller.dart`, `likes_tab_screen.dart`, `admirer_card.dart`, `match_card.dart`)
    - **Tests :** 6 fichiers dans `test/features/discover/` + 3 fichiers dans `test/features/likes/`.
  - **État :** tous les tests M3 passent (`0` erreur d'analyse) ; il reste la **revue/audit de validation** avant intégration dans le routeur (`M6`).
- **M4 — Salon Privé (WebSocket) & Safe Dates / Ce Soir :**
  - **Fichiers implémentés :**
    - `lib/features/chat/` (`chat.dart`, `chat_models.dart`, `chat_repository.dart`, `chat_controller.dart`, `chat_tab_screen.dart`, `chat_conversation_screen.dart`, `date_invite_sheet.dart`, `direct_message_dialog.dart`)
    - `lib/features/dates/` (`dates.dart`, `dates_models.dart`, `dates_repository.dart`, `dates_controller.dart`, `dates_tab_screen.dart`, `date_booking_details_sheet.dart`)
    - **Tests :** 5 fichiers dans `test/features/chat/` + 5 fichiers dans `test/features/dates/`.
  - **3 échecs M4 corrigés le 2026-12-06 (Gate PASS) :**
    1. `chat_screens_test.dart` — « Accepté ✓ » invisible après réponse : la carte acceptée sortait du viewport à cause du `_scrollToBottom()`. Le test remonte la liste (`jumpTo(0)`) avant l'assertion ; cadeaux (liste horizontale) et enregistrement vocal réordonnancés pour éviter les recouvrements de SnackBar.
    2. `dates_tab_screen_test.dart` (booking) — `pumpAndSettle()` après l'ouverture du sheet (animation ~300 ms) + viewport 320×800.
    3. `dates_tab_screen_test.dart` (radar) — overflow `TrustBadge` corrigé dans `core/widgets/trust_badge.dart` (`Flexible` + `TextOverflow.ellipsis`).
  - **Gate M4 : `flutter analyze` 0 issue + `flutter test` 198/198 verts.**

### Jalons non démarrés / à finaliser

- **Piste E2E (`mobile/test/e2e/` & `mobile/dart_test.yaml`) — NON faite :**
  - Les spécifications de 127 scénarios (43/43 fonctionnalités, paliers 1 à 4) sont rédigées dans les artefacts Teamwork (`TEST_INFRA.md`, `TIER_1_4_SPECS.md`), mais aucun fichier n'a encore été généré dans `mobile/test/e2e/`.
- **M6 — Intégration App Shell & Compilation finale :** ✅ **terminé le 2026-12-06** — `mobile/lib/app/router.dart` branche les 6 vrais écrans (`DiscoverTabScreen`, `DatesTabScreen`, `LikesTabScreen`, `ChatTabScreen`, `WalletTabScreen`, `ProfileTabScreen`) + route `/chat/:matchId`, callbacks inter-onglets, redirection `402` vers `/store` et badges temps réel (admirateurs + messages non lus). Test du shell mis à jour (`app_shell_router_test.dart`). **198/198 tests verts.**
- **M7 — Vérification en direct Render Sandbox & durcissement :** ✅ `mobile/tool/verify_sandbox_live.dart` créé et exécuté — `GET /health`, `GET /public-config`, `POST /auth/demo`, `POST /auth/ws-ticket` : **4/4 HTTP 200** (token + ticket WS présents).

---

## 4. Plan d'action exact pour la reprise — ✅ EXÉCUTÉ (2026-12-06)

1. **Corriger les 3 échecs M4 (`chat` & `dates`) :** ✅ fait — 198/198 tests verts.
   ```powershell
   cd C:\wamp64\www\ma-rencontre\mobile
   C:\dev\flutter\bin\flutter.bat test test\features\chat\presentation\chat_screens_test.dart test\features\dates\presentation\dates_tab_screen_test.dart
   ```
   Correctifs : réorganisation des étapes du test chat (carte acceptée remontée dans le viewport, cadeaux + vocal après les snackbars), `pumpAndSettle()` sur le sheet GeniusPay, `TrustBadge` flexible dans `core/widgets/trust_badge.dart`.
2. **Finaliser M6 (`mobile/lib/app/router.dart`) :** ✅ fait — 6 onglets réels, route `/chat/:matchId`, callbacks inter-onglets, badges temps réel (admirateurs + messages non lus) et redirection `402` vers `/store`. Le test du shell existant (`app_shell_router_test.dart`) a été adapté pour vérifier les écrans réels au lieu des placeholders.
3. **Finaliser M7 (Vérification complète) :** ✅ fait — `mobile/tool/verify_sandbox_live.dart` créé et exécuté (4/4 HTTP 200). Commandes : `flutter analyze` (0 erreur), `flutter test` (198/198), `flutter build apk --debug` (APK généré) ; `ios/Runner/Info.plist` + `ios/Podfile` vérifiés.
4. **Committer `mobile/` sur Git (`main`) :** ✅ fait — commit `c832eb2`, arbre de travail propre.

---

## 5. Points futurs pour la finalisation & mise en production publique

Une fois l'application mobile **M6 + M7** terminée et testée en mode Sandbox :

1. **Purge des données démo et bascule Production sur Render + Neon :**
   - Récupérer `ADMIN_MODERATION_SECRET` dans **Render → `akwaba-api` → Environment**.
   - Ouvrir `https://akwaba-api-oc6l.onrender.com/admin`, déverrouiller et cliquer sur **Purger les comptes démo** (`POST /api/v1/safety/admin/purge-demo` — supprime les comptes `@akwaba.ci` et leurs médias/messages tout en gardant les lieux Safe Date et les vrais utilisateurs).
   - Dans les variables d'environnement Render : passer `SEED_DEMO_PROFILES=false`, `ALLOW_DEMO_LOGIN=false`, `ALLOW_SANDBOX_SIMULATORS=false`, `GENIUSPAY_ENV=live`, et renseigner les clés GeniusPay Live (`pk_live_...`, `sk_live_...`, `whsec_...`) + WhatsApp Cloud API / Resend si activés.
2. **Job anti-veille Render Free (`cron-job.org`) :**
   - Configurer un moniteur gratuit sur `GET https://akwaba-api-oc6l.onrender.com/api/v1/health` (sans requête SQL vers Neon pour préserver le quota de 100 CU-h/mois).
   - **Attention au quota Render Free de 750 h/mois partagées** sur votre workspace (où tourne déjà `mon-fisc-ohada`) : ne pas pinger en 24h/24 les deux apps simultanément (~1 460 h/mois). Privilégier le schéma `finomis` : un tir de pré-réveil 10 min avant ouverture (alertes désactivées) + un ping toutes les 10 min sur une plage de 12 h/jour (lun–sam, fuseau `Africa/Abidjan`, ~315 h/mois).
3. **Finalisation Store IAP (`in_app_purchase`) :**
   - Côté mobile, l'abstraction `DigitalStoreBillingPort` / `IapBillingAdapter` est prête dans `lib/features/payments/data/iap_billing_adapter.dart`.
   - Pour les achats numériques sur Google Play / App Store, ajouter l'endpoint serveur de validation de reçu (`POST /api/v1/payments/iap/verify`), créer les produits/abonnements dans Google Play Console et App Store Connect, puis y brancher `IapBillingAdapter`.
4. **Builds finaux de publication (Android & iOS) :**
   - **Android (Google Play Store) :** créer le keystore de signature + `android/key.properties` et générer le bundle signé (`flutter build appbundle --release`).
   - **iOS (App Store / TestFlight sur macOS) :** exécuter `pod install` dans `mobile/ios/`, configurer le Team & Bundle Identifier dans Xcode, puis archiver et tester sur simulateur/iPhone physique.

---

## 6. Références & fichiers d'état Teamwork conservés

- Spécifications backend/mobile du dépôt : `docs/FLUTTER_ARCHITECTURE.md`, `docs/api-openapi.yaml`, `docs/SYNTHESE_ET_PLAN_MODULES.md`
- Rapport de clôture Teamwork : `/home/instructeur/.gemini/antigravity/brain/d3f79217-76c1-4535-818c-eca71f0c4ebd/scratch/.agents/teamwork/sentinel/handoff.md`
- Plan & contrat technique Teamwork : `/home/instructeur/.gemini/antigravity/brain/d3f79217-76c1-4535-818c-eca71f0c4ebd/scratch/.agents/teamwork/PROJECT.md`
- Spécifications E2E : `/home/instructeur/.gemini/antigravity/brain/d3f79217-76c1-4535-818c-eca71f0c4ebd/scratch/.agents/teamwork/TEST_INFRA.md`
