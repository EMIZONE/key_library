# Publicar una versión

El repositorio es privado: `https://github.com/EMIZONE/key_library`.

## Requisitos

- Flutter 3.47 o superior (el proyecto usa Flutter 3.50.3).
- Git para Windows con Git Credential Manager.
- La primera vez que se hace `git push`, Windows abre el navegador para
  iniciar sesión en GitHub. La credencial queda guardada en el Administrador
  de credenciales de Windows y los siguientes envíos no piden nada.

## Publicar con un comando

Desde la raíz del proyecto:

```powershell
# Sube la versión de parche y el número de compilación (0.28.2 -> 0.28.3)
.\tool\release.ps1

# Versión concreta y nota para el commit
.\tool\release.ps1 -Version 0.29.0 -Message "Ajuste de llaves de puntos"

# Compilar APKs por ABI en lugar del App Bundle (AAB)
.\tool\release.ps1 -Apk

# Sin compilar (más rápido)
.\tool\release.ps1 -SkipBuild

# Crear commit y etiqueta solo en local, sin subir
.\tool\release.ps1 -NoPush

# Ver qué haría sin modificar nada
.\tool\release.ps1 -DryRun
```

La política de ejecución `RemoteSigned` del usuario permite ejecutar el script
directamente. Si algún día se bloquea, el envoltorio `tool\release.cmd` hace lo
mismo habilitando los scripts solo para ese proceso.

Si se ejecuta sin `-Version`, se incrementa la versión de parche
(`x.y.(z+1)`). El número de compilación (`+N`) siempre se incrementa.

## Qué hace el script

1. Comprueba que estás en `main`, que la etiqueta `vX.Y.Z` no existe y que no
   hay archivos sensibles (`key.properties`, `*.jks`, `*.keystore`, `samples/`,
   `.env`) entre los cambios.
2. `dart format lib test tool`
3. `flutter analyze`
4. `flutter test`
5. `dart run tool/bump_version.dart X.Y.Z`
6. Compila la versión release: `appbundle` (por defecto) o APK con `-Apk`.
7. Hace `git add -A` y el commit `Release vX.Y.Z` (con el texto de `-Message`
   si se indica).
8. Crea la etiqueta anotada `vX.Y.Z`.
9. Sube `main` y la etiqueta a `origin`.

Si algo falla, el script se detiene antes de subir nada. Los cambios
pendientes que haya en ese momento se incluyen en el commit de la versión.

## Si falla el push

El commit y la etiqueta quedan en local. Reintenta:

```powershell
git push -u origin main
git push origin vX.Y.Z
```

## Deshacer una publicación local (antes de subirla)

```powershell
git tag -d vX.Y.Z
git reset --hard HEAD~1
```

No reescribas el historial si la etiqueta ya se subió: publica una versión
nueva. Para deshacer un commit ya subido sin reescribir historial usa
`git revert <commit>`.

## Firma de release (beta APK / Play Store)

Las compilaciones `release` usan un keystore propio de subida (`key_library_upload.jks`),
configurado en `android/app/build.gradle.kts` a partir de `android/key.properties`
(excluido de git). Si falta `key.properties`, un build release falla con un error claro
en vez de firmar con la clave debug.

Ubicación usada en este equipo:

- Keystore: `C:\Users\Emili\Documents\key_library_keystore\key_library_upload.jks`
- Copia de `key.properties`: `C:\Users\Emili\Documents\key_library_keystore\key.properties`

Guarda **dos copias de seguridad** del `.jks` y de las contraseñas fuera del repo. Si se
pierde la clave, no se pueden publicar actualizaciones de la app con la misma firma.
No subas `key.properties`, `*.jks` ni `*.keystore` a git.

El APK release firmado con este keystore **no se puede instalar encima del APK debug**
anterior en el mismo teléfono porque la firma cambia; hay que exportar una copia
`.klbak`, desinstalar el build debug e instalar el release (e importar la copia).

Para compilar la beta arm64:

```powershell
flutter build apk --release --split-per-abi --target-platform android-arm64
```

El APK queda en `build\app\outputs\flutter-apk\app-arm64-v8a-release.apk`.

## Pendiente para Play Store

- Crear cuenta de desarrollador en Play Console y verificación de identidad.
- Subir un AAB firmado (`flutter build appbundle --release`) y completar ficha,
  Data Safety, Content Rating y Target Audience.
- Publicar una URL pública con la política de privacidad.
- Prueba cerrada con 12 testers durante 14 días si la cuenta es nueva.
- Icono adaptativo (`mipmap-anydpi-v26`) y splash recomendados antes de producción.
