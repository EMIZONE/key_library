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
.\tool\release.cmd

# Versión concreta y nota para el commit
.\tool\release.cmd -Version 0.29.0 -Message "Ajuste de llaves de puntos"

# Compilar APKs por ABI en lugar del App Bundle (AAB)
.\tool\release.cmd -Apk

# Sin compilar (más rápido)
.\tool\release.cmd -SkipBuild

# Crear commit y etiqueta solo en local, sin subir
.\tool\release.cmd -NoPush

# Ver qué haría sin modificar nada
.\tool\release.cmd -DryRun
```

El envoltorio `release.cmd` ejecuta el script de PowerShell con permisos
solo para ese proceso, aunque la ejecución de scripts esté deshabilitada en el
sistema. También puedes ejecutar `tool\release.ps1` directamente si tienes la
política de ejecución permitida (`Set-ExecutionPolicy -Scope CurrentUser RemoteSigned`).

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

## Pendiente para Play Store

Las compilaciones release siguen firmadas con la clave de depuración
(`android/app/build.gradle.kts`). Antes de publicar en Play Store hay que
crear un keystore propio, configurar `android/key.properties` (excluido de
git) y guardar una copia de seguridad de la clave.
