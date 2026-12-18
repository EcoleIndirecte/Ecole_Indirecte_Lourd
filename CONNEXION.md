# Connexion au Léger depuis Flutter

Le client Android/iOS utilise les routes de la branche [sqlversion du Léger](https://github.com/EcoleIndirecte/Ecole_Indirecte_Leger/tree/f2937bd26b1758e6d518731c3f712ed59524b3f0).
La branche dev du Léger examinée (33a856f) ne fournit pas /authentification.
Il faut que le serveur ciblé expose les routes de sqlversion. Aucun fichier
à ajouter dans le projet Symfony et aucune seconde API PHP à installer.

## Lancer la version Web sur ordinateur

Installer Python 3.9 ou ultérieur et Docker avec les conteneurs Linux.
Démarrer Docker et se connecter au réseau du lycée ou à FortiClient.
Depuis la racine du dépôt, choisir la commande adaptée au système.

| Système | Première compilation ou code modifié | Relancer sans compiler |
| --- | --- | --- |
| macOS | `bash lancer-mac.sh` | `bash lancer-mac.sh --rapide` |
| Linux | `bash lancer-linux.sh` | `bash lancer-linux.sh --rapide` |
| Windows PowerShell | `.\lancer-windows.bat` | `.\lancer-windows.bat --rapide` |

Le script vérifie le formulaire du Léger depuis l’ordinateur, compile Flutter
dans Docker puis sert le site à http://127.0.0.1:8090. Garder le terminal
ouvert. Utiliser Ctrl+C pour arrêter le serveur. En mode rapide, le dossier
build/web doit déjà contenir une compilation. Les fichiers sources restent
en lecture seule dans Docker. Si de nouveaux dossiers de ressources sont
déclarés dans pubspec.yaml, les inclure dans la commande de copie du fichier
outil/lancer_web.py.

Le navigateur utilise /api sur la même origine. Le relais local passe par le VPN
de l’ordinateur et transmet uniquement le cookie de session attendu. Le navigateur
conserve ce cookie HttpOnly. Les redirections Symfony sont traduites en 401
après expiration ou en 204 à la déconnexion. Les modifications restent côté Lourd.

Le réseau de TP utilise HTTP par défaut. Utiliser uniquement des comptes fictifs
car le mot de passe et la session circulent en clair au niveau HTTP.
Pour un serveur HTTPS, fournir son URL réelle au lancement, par exemple

```sh
API_URL=https://votre-serveur/AP/Ecole_Indirecte/public bash lancer-mac.sh
```

Pour isoler les erreurs, lancer python3 outil/relais.py --verifier.
Un délai dépassé indique un problème d’accès réseau ou de disponibilité.
Un HTTP 404 indique une URL incorrecte ou une route absente sur le serveur.
Si le cookie PHP est renommé, définir SESSION_COOKIE avant le lancement.
Pour tester le relais sans le VPN, lancer python3 outil/test_relais.py.

## Construire un APK Android de test

Installer Flutter, le SDK Android et un JDK compatible avec Gradle sur
l’ordinateur. Vérifier la configuration avec `flutter doctor`.
Le conteneur Web ne contient pas forcément le SDK Android.

- Sous macOS ou Linux, exécuter `bash build-android.sh`.
- Sous Windows PowerShell, exécuter `.\build-android.bat`.

Récupérer `build/app/outputs/flutter-apk/app-debug.apk` et le transférer
sur le téléphone de test. L’APK fonctionne directement avec Symfony.
La compilation ne nécessite pas le VPN. Le téléphone doit lui-même pouvoir
joindre le serveur pour se connecter. Le VPN de l’ordinateur n’est pas
automatiquement partagé par USB.

Les scripts de test utilisent l’adresse HTTP du TP par défaut. Pour changer
d’adresse, définir API_URL avant de compiler. Exemple sous PowerShell

```powershell
$env:API_URL = "https://votre-serveur/AP/Ecole_Indirecte/public"
.\build-android.bat
```

Le fichier produit est un APK de débogage. Ne pas le publier sur un store.

## Lancer l’application native

À la racine du Lourd, récupérer les dépendances, dont html, puis lancer les tests simulés.

```sh
flutter pub get
flutter test
```

L’adresse de base doit pointer vers le dossier public du serveur Symfony,
sans /authentification à la fin. Par défaut, le client utilise HTTPS sur
172.16.200.254. Remplacer l’adresse si le déploiement est ailleurs.

```sh
flutter run --dart-define=API_URL=https://votre-serveur/AP/Ecole_Indirecte/public
```

Pour la VM du lycée si elle est encore en HTTP, utiliser uniquement un compte
fictif sur un réseau de test isolé. Le mot de passe et la session sont lisibles
sur le réseau en HTTP. Ce mode est limité au débogage sur l’adresse du TP.

```sh
flutter run --debug --dart-define=API_URL=http://172.16.200.254/AP/Ecole_Indirecte/public
```

En production, utiliser HTTPS avec un certificat reconnu par le téléphone.
Fournir le même paramètre API_URL à flutter build. Pour un cookie PHP renommé,
ajouter par exemple `--dart-define=SESSION_COOKIE=MONCOOKIE`. La valeur par
défaut est PHPSESSID. Cette gestion du cookie vise les clients natifs.

## Vérifier le branchement

1. Depuis le téléphone sur le réseau du lycée, ouvrir l’adresse de base suivie
   de /authentification. Le formulaire du Léger doit apparaître. Une erreur 404
   indique une mauvaise adresse, une réécriture Apache manquante ou une version
   du serveur sans cette route. Si nécessaire, essayer une base finissant par
   /public/index.php selon la configuration Symfony.
2. Essayer un mot de passe incorrect puis un compte élève de test valide.
   Le client envoie identifiant et motDePasse en JSON à POST /authentification.
   Le serveur compare le SHA-512 avec utilisateur.mot_de_passe et valide le rôle.
   Le client exige success=true, un identifiant et le cookie de session.
   Il ne conserve ni le mot de passe ni le hachage sur disque.
3. Vérifier Mes notes et Messages. Le client appelle GET /notes/{id} et
   GET /message/{id} avec l’identifiant renvoyé par Symfony et le cookie.
   Le serveur vérifie la correspondance avec la session. Les vues Twig sont
   lues comme du texte via les sélecteurs de lib/api.dart. Si le balisage change,
   ces sélecteurs devront être adaptés.
4. Appuyer sur Se déconnecter. Le client appelle POST /deconnexion puis oublie
   la session, y compris si le réseau a été coupé. Dans ce dernier cas la session
   distante peut subsister. Vérifier avec un second compte que les anciennes
   données ne sont plus visibles. Après 30 minutes sans activité, la prochaine
   consultation doit ramener à la connexion.
