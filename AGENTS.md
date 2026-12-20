# AGENTS.md — Key Library

Guía para agentes que trabajen en este repositorio. Léela antes de tocar código.

## Qué es

**Key Library** es una app Flutter **Android, 100 % offline** para fotografiar, catalogar e identificar llaves físicas:

- **Llaves de dientes** (teeth): compara el perfil de los dientes de la hoja.
- **Llaves de puntos** (dimple): compara el patrón de puntos/ Canal profundo de una cara.

No hay red, ni backend, ni modelos de IA: todo el reconocimiento es visión por computador determinista en Dart, ejecutada en un isolate de trabajo. El usuario fotografía la llave con la cámara del teléfono, sin tapetes ni marcadores impresos.

- Application ID: `com.keylibrary.offline_key_identifier` (no cambiar).
- Nombre visible: `Key Library`.
- Repo privado: `https://github.com/EMIZONE/key_library` (rama `main`).
- Versión actual en `pubspec.yaml`: `0.28.2+34`.

## Entorno

- Windows, PowerShell. Flutter 3.50.3 / Dart 3.14.3 en `$HOME\flutter\bin`.
- Android SDK en `%LOCALAPPDATA%\Android\Sdk` (`ANDROID_HOME` definido); `adb` en `platform-tools`.
- Teléfono de pruebas: Samsung S24 (`RFCY204GERB`, SM-S921B), paquete `com.keylibrary.offline_key_identifier`.
- `gh` CLI instalado en `C:\Program Files\GitHub CLI\gh.exe`, autenticado como `EMIZONE` (token en keyring, se renueva solo).
- No hay Python en la PC. PowerShell `Set-Content` puede escribir UTF-16: para Dart usa las herramientas `write`/`edit`.
- Git usa `core.autocrlf=true`; `.gitattributes` fuerza LF en el repo. No pelees con los finales de línea.

## Comandos

```powershell
flutter analyze                         # debe quedar "No issues found!"
flutter test                            # suite completa (188+ pruebas, todas verdes)
dart format .                           # formato
flutter test tool/dimple_eval.dart --reporter expanded   # evaluación con fotos reales de puntos
```

Instalar en el S24:

```powershell
flutter build apk --release --split-per-abi
& "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe" -s RFCY204GERB install -r build\app\outputs\flutter-apk\app-arm64-v8a-release.apk
```

Nota: los APK split pueden mostrar `versionCode` con offset (p. ej. 2033 para `+33`).

Publicar versión (un solo comando, hace formato, analyze, tests, bump, build AAB, commit, tag y push):

```powershell
.\tool\release.ps1                                   # sube patch (0.28.2 -> 0.28.3)
.\tool\release.ps1 -Version 0.29.0 -Message "texto"
.\tool\release.ps1 -Apk                              # split APKs en vez de AAB
.\tool\release.ps1 -DryRun                           # solo muestra lo que haría
```

Opciones: `-SkipBuild`, `-NoPush`, `-Force`. Respaldo si la política de ejecución falla: `.\tool\release.cmd`. Detalles y recuperación ante fallos en `docs/PUBLISHING.md`. El script bumpea `pubspec.yaml`, commitea, crea tag `vX.Y.Z` y hace push de `main` + tag.

## Estructura

```
lib/
  main.dart, app/        arranque, bootstrap, dependencias, tema, home shell, settings
  domain/                modelos, puertos (interfaces), casos de uso (IdentifyKey, EnrollKey)
  data/                  SQLite (drift + sqflite), repositorios, codec float32
  services/
    ml/                  pipeline de dientes (segmentación, geometría, preprocesado, descriptor)
      dimple/            pipeline de puntos (banda, descriptor de canal, motor, círculos)
    matching/            comparadores, ranker coseno, políticas de umbrales, calibración
    camera/              adaptador de cámara, geometría de captura, calidad de preview
    backup/              export/import .klbak
    security/            PIN + biometría
    debug_log.dart       log rotativo de diagnóstico
  features/              UI: capture, identify, catalog, history, settings, lock
  l10n/app_strings.dart  textos ES (clave) -> EN; UI por defecto en español
test/                    pruebas por área; fakes en test/support/fakes.dart
tool/                    release.ps1, release.cmd, bump_version.dart, dimple_eval.dart
docs/PUBLISHING.md       publicación y Play Store
samples/                 (gitignored) fotos reales para evaluación; se esperan en samples/puntos/<llave>/*.jpg
```

Dependencias de UI: usar `package:material_ui/material_ui.dart` (1.14.0) y `package:cupertino_ui/cupertino_ui.dart` (1.1.8). **No** importar `package:flutter/material.dart` ni `cupertino.dart` (en migración por deprecación; el analyzer falla). Restricciones: Dart `>=3.12.0 <4.0.0`, Flutter `>=3.47.0`.

Base de datos: SQLite schema v7 (`lib/data/sqlite/`), tablas `app_settings`, `key_profiles`, `key_reference_photos`, `key_reference_samples`, `profile_embeddings`, `keyrings`, `keyring_members`, `scan_history`. Si cambias tablas genera con `dart run build_runner build --delete-conflicting-outputs` y añade migración + sube `schemaVersion`.

## Pipelines de reconocimiento

Toda la configuración en `lib/services/ml/pipeline_config.dart` y el cableado en `lib/app/bootstrap.dart`.

### Dientes — `key-blade-geometry-v12.p1`

- Preprocesado: `quality-gated-contrast-grouped-v12`.
- Hoja enderezada 384×384; comparación en banda central; alineación fraccional (traslación, escala, flip, reversed); 384 puntos por borde (768 valores).
- Similitud mostrada: `strictSimilarity` lineal `0.52 -> 0 %`, `0.98 -> 100 %`.
- Umbrales: `MatchThresholds.provisional` (`minTopScore 0.60`, `minTopTwoMargin 0.05`); inscripción con similitud mínima `0.72`.
- Reconoce llaves rotadas, invertidas, boca abajo y giradas de cara (flip). Usa dientes antes que cabeza/color/tamaño.

### Puntos — `key-dimple-v4.p1` (Beta)

- Preprocesado: `dimple-channel-gradient-v4`. Cara enderezada 512×512.
- **No** depende de detectar círculos: `DimpleBandDetector` busca pares de bordes opuestos persistentes -> líneas-guía longitudinales (surcos); si falla, banda central de respaldo.
- La franja entre guías (inset 6 % por lado) se remuestrea a 64×256, se pasa a luma, CLAHE (4×16 tiles, 64 bins, clip 2.0), magnitud de gradiente, pooling 16×48 = 768, recorte de atípicos `media + 2.5·std`, centrado y normalizado L2.
- `DimpleComparator`: desplazamientos `maxShiftX=1`, `maxShiftY=2`, rotación 180°, **nunca** espeja la cara (solo se reconoce la cara inscrita).
- `DimpleDetector` (círculos) se conserva solo para el overlay de “Detección” y el filtro de captura `noDimples`; no interviene en la comparación.
- Calibración **provisional** (falta validar con fotos reales): `dimpleSimilarity` piso `0.10`, techo `0.80`; `MatchThresholds.dimple` `0.55 / 0.06`; inscripción dimple `0.35`. En sintético misma llave ~0.97 vs distinta ~0.36.
- Etiquetas UI: “Puntos · Beta” / “Dimples · Beta”.

### Diagnóstico y evaluación

- Logs `[Key...]` (`DebugLog`): en debug siempre; en release solo si se activa el interruptor oculto (7 toques en la versión dentro de Ajustes, crea `.key_library_diagnostics_enabled`). Archivo `key_library_debug.log` (512 KB, rota a `.1`) en el directorio de bases de datos. Prefijos: `[KeyCapture]`, `[KeyMatch]`, `[KeyOverlay]`, `[KeyPerf]`, `[KeyGeometry]`, `[KeyProfile]`, `[KeyDimple]`, etc.
- La app release **no** permite leer sus datos por `adb` (`run-as` falla, logcat no muestra prints). Para analizar datos del teléfono: **Ajustes -> Copia de seguridad -> Exportar** y copiar el `.klbak` (gzip JSON con catálogo, fotos de referencia con `thumbnail_jpeg`/`diagnostic_jpeg`, e historial de escaneos con sus diagnósticos y similitudes).
- Las imágenes de diagnóstico de puntos tienen 3 paneles: recorte, cara enderezada con líneas de banda cian y círculos verdes, y franja CLAHE (la “foto larga en blanco y negro” del canal).
- `samples/puntos/<llave>/*.jpg` para `tool/dimple_eval.dart`. `samples/` está en `.gitignore`.
- En `%LOCALAPPDATA%\Temp\opencode\keylib_diag` hay copias de BD/logs/imágenes de sesiones de análisis previas y `sqlite_lite.cs` (helper C# para consultar SQLite desde PowerShell con `Add-Type` usando `build\native_assets\windows\sqlite3.dll`). Es temporal; no asumir que siga ahí.

## Requisitos de producto (invariantes)

- **Offline total.** Sin red ni telemetría. Guardar solo descriptores y las fotos/diagnósticos de baja resolución guardados deliberadamente. El historial general (`scan_history`) caduca a los 7 días.
- **Fotografía guiada** a pantalla completa, poco texto, feedback compacto y persistente; etapa de metadatos separada. Sin tapetes impresos; tolerar llaves en mano/llavero.
- **Inscripción:** 2–5 referencias por llave (recomendado 3). Fotos muy similares se aceptan con aviso no bloqueante; existe `Keep shot` para forzar. Si una captura/guardado posterior falla, **conservar** las capturas ya aceptadas.
- **Resultados:** mostrar porcentajes como “Similitud” (no probabilidad) con etiquetas “Mejor coincidencia” / “Coincidencias posibles” / “Sugerencias ordenadas”. Cámara en pausa mientras se muestran resultados. Auto-captura desactivada por defecto. Reducción de calor: hoja 384×384, 384 puntos/borde.
- **Perfil de llave:** biblioteca de referencias y pestañas Foto / Perfil de dientes / Detección (y visor).
- **Catálogo:** llaveros muchos-a-muchos, secciones colapsables, renombrar/color/eliminar, búsqueda, menú rápido, hoja “+” con Llave/Llavero, iconos con color. El catálogo entra deslizándose desde la derecha y sale por la derecha al salir de Identificar.
- **Ajustes:** PIN opcional de 6 dígitos + biometría solo al abrir la app; tema claro/oscuro/auto; idioma español/inglés/auto (por defecto español); exportar/importar `.klbak`; borrar todo el catálogo exige escribir `BORRAR`, conserva ajustes/PIN y permite deshacer; hápticos y accesibilidad.
- **Robustez:** los diagnósticos nunca deben bloquear el arranque, la captura ni el matching (todo va dentro de `try/catch` best-effort).

## Convenciones

- UI y textos nuevos: añadir la cadena en `lib/l10n/app_strings.dart` (clave en español + traducción al inglés); nada de strings sueltos en widgets.
- Respetar la arquitectura por capas: `domain` sin dependencias de Flutter/plataforma; `data` implementa puertos; `services` lógica pura testeable; `features` UI/controladores.
- El procesamiento pesado vive en el isolate (`services/ml/ml_worker*.dart`, `worker_protocol.dart`); no bloquear el hilo de UI.
- Al cambiar un pipeline, subir su id de versión (`key-...-vN.p1`) y su preprocessing; los vectores de la versión anterior quedan obsoletos y la llave pide re-inscripción (comportamiento esperado).
- Añadir/actualizar pruebas en `test/` junto al área tocada; `flutter analyze` limpio y `flutter test` verde antes de publicar.
- No commitear `key.properties`, `*.jks`, `*.keystore`, `samples/`, `build/`, APK/AAB (ya en `.gitignore`).

## Estado y pendientes

- Publicado hasta **v0.28.2+34** (`main` en `ebfc320` como último commit de docs; el tag `v0.28.2` apunta al commit de release). `flutter analyze` limpio; 188 pruebas en verde.
- **Reconocimiento de puntos:** mejoró con v4 pero falta calibrar con fotos reales. No hay fotos originales en `samples/puntos/`; solo una llave de puntos real (“puntos 13”) inscrita. Plan acordado para el siguiente salto (v5): anclar la franja en la **línea profunda** del canal, subir resolución lateral (rejilla 24×48, franja 96×256, dimensiones 1152), marcar el ancla en el diagnóstico, registrar puntajes de líneas en `[KeyDimple]` y recalibrar con `tool/dimple_eval.dart`.
- **Play Store:** bloqueado. `android/app/build.gradle.kts` aún firma release con la clave **debug**. Faltan keystore de subida + `key.properties`, icono adaptativo/splash, política de privacidad, formulario Data Safety, capturas/feature graphic/textos, AAB firmado y prueba cerrada (12 testers/14 días si la cuenta es nueva).
- Opcional: crear GitHub Releases por tag con `gh` adjuntando APK/AAB.
- No hay README ni CHANGELOG en la raíz; `docs/PUBLISHING.md` documenta publicación.

## Al analizar resultados de reconocimiento

1. Buscar en los diagnósticos/logs `[KeyMatch]` (teeth: `top`, `second`, `margin`, `status`, `threshold`, `alignShift`, `alignScale`, `flip`, `alignAtLimit`) y `[KeyDimple]` (banda, líneas, energía).
2. Un `status=noConfidentMatch` con `top >= 0.60` y margen bajo indica ambigüedad entre llaves parecidas; `top < 0.60` indica problema de captura/recorte/alineación.
3. Los vectores guardados en `key_reference_samples` están en float32 little-endian (768 o los que correspondan); útil para recalcular similitudes entre referencias.
4. No inventar calibraciones sin datos: si no hay fotos reales suficientes, decirlo y pedir `.klbak` o fotos en `samples/puntos/`.
