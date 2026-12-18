# École Indirecte · Client lourd

École Indirecte est une application Flutter développée en BTS SIO, option SLAM.
Elle permet aux élèves de consulter leurs notes et les messages de leur classe
depuis un navigateur ou un téléphone Android.

L’application utilise les mêmes comptes que le [client léger](https://github.com/EcoleIndirecte/Ecole_Indirecte_Leger/tree/sqlversion).
Le serveur Symfony vérifie le mot de passe et gère la session. Après 30 minutes
d’inactivité, l’élève doit se reconnecter.

## Récupérer le projet

```bash
git clone -b dev https://github.com/EcoleIndirecte/Ecole_Indirecte_Lourd.git
cd Ecole_Indirecte_Lourd
```

Pour te connecter, utilise le réseau du lycée ou le VPN FortiClient.
Vérifie que le [formulaire de connexion du lycée](http://172.16.200.254/AP/Ecole_Indirecte/public/authentification)
s’ouvre sur l’appareil utilisé.

> Le serveur de TP utilise HTTP. Utilise uniquement un compte de test.

## Lancer la version Web

Installe Python 3.9 ou plus récent et démarre Docker. À la racine du projet,
lance la commande correspondant à ton système.

| Système | Premier lancement ou après une modification | Relance sans compilation |
| --- | --- | --- |
| macOS | `bash lancer-mac.sh` | `bash lancer-mac.sh --rapide` |
| Linux | `bash lancer-linux.sh` | `bash lancer-linux.sh --rapide` |
| Windows PowerShell | `.\lancer-windows.bat` | `.\lancer-windows.bat --rapide` |

Quand le terminal indique que le serveur est prêt, ouvre **[127.0.0.1:8090](http://127.0.0.1:8090)**.
Garde le terminal ouvert pendant l’utilisation. Pour arrêter le serveur, appuie sur `Ctrl+C`.

## Générer l’APK Android

**Avant la première compilation**, vérifie la ligne `com.android.application`
dans [android/settings.gradle.kts](android/settings.gradle.kts). Si elle indique
`9.1.0`, remplace-la par la version utilisée pour le test sur Mac.

```kotlin
id("com.android.application") version "9.1.1" apply false
```

Si Flutter et le SDK Android sont installés sur ton ordinateur, lance
`bash build-android.sh` sur macOS ou Linux, ou `.\build-android.bat` dans PowerShell.

<details>
<summary>Compiler sur Mac avec Docker, sans installer Flutter</summary>

Démarre Docker Desktop et exécute cette commande à la racine du projet.
Elle limite la mémoire utilisée par Gradle et conserve son cache entre deux compilations.

```bash
docker run --rm -it --platform linux/amd64 \
  -v "$PWD:/app" -w /app \
  -v ecole-gradle:/root/.gradle \
  plugfox/flutter:stable-android \
  sh -ec '
    mkdir -p /root/.gradle
    printf "%s\n" \
      "org.gradle.jvmargs=-Xmx2048m -XX:MaxMetaspaceSize=768m" \
      "org.gradle.daemon=false" \
      "org.gradle.parallel=false" \
      "org.gradle.workers.max=2" \
      "org.gradle.vfs.watch=false" \
      "kotlin.compiler.execution.strategy=in-process" \
      > /root/.gradle/gradle.properties
    bash build-android.sh
  '
```

</details>

L’APK de test se trouve dans `build/app/outputs/flutter-apk/app-debug.apk`.

## Installer l’application sur Android

Branche le téléphone en USB, active le débogage USB et accepte la demande
d’autorisation sur le téléphone. Avec ADB installé, exécute ces commandes.

```bash
adb devices
adb install -r build/app/outputs/flutter-apk/app-debug.apk
```

Le téléphone doit avoir son propre accès au réseau du lycée.
Le câble USB ne partage pas automatiquement le VPN de l’ordinateur.

Pour changer l’adresse du serveur, vérifier le VPN ou résoudre une erreur de
connexion, consulte le [guide de connexion](CONNEXION.md).
