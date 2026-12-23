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
- Versión actual en `pubspec.yaml`: `0.30.0+38`.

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

Base de datos: SQLite schema v9 (`lib/data/sqlite/`), tablas `app_settings`, `key_profiles`, `key_reference_photos`, `key_reference_originals`, `key_reference_samples`, `profile_embeddings`, `keyrings`, `keyring_members`, `scan_history`. `keyrings.sort_order` persiste el orden de los llaveros (reordenables arrastrando). `key_reference_originals` guarda el JPEG original de referencia de alta calidad (lado máximo 1920, q88, 4:4:4, EXIF orientado/eliminado, región de captura y dimensiones) ligado a perfil + `sample_index` (no al pipeline) para re-escanear automáticamente al cambiar de versión del escáner. Si cambias tablas genera con `dart run build_runner build --delete-conflicting-outputs` y añade migración + sube `schemaVersion`.

## Pipelines de reconocimiento

Toda la configuración en `lib/services/ml/pipeline_config.dart` y el cableado en `lib/app/bootstrap.dart`.

### Dientes — `key-blade-geometry-v20.p1`

- Preprocesado: `quality-gated-contrast-grouped-v20`.
- **Fondos complejos y perfil v20 (22-dic-2026):** (1) la máscara de enfoque se activa también con fondos claros/planos si hay detalle nítido alrededor de la cruz (`centralFocusCoverage ≥ 0.10`), lo que recupera llave plateada sobre fondo blanco; (2) la selección ancla en el componente significativo más cercano a la cruz y se confía en él (evita elegir arcos/ventanas del fondo); (3) el relleno por cortes se hace en coordenadas giradas al eje local de la pala, dentro de un corredor alrededor de la cruz, con apertura pequeña (`2–4 px`) y se conserva solo el cuerpo conectado mayor, eliminando líneas de marcos, luces y motas del fondo; (4) el gráfico de dientes (solo visual; Fase A) dibuja el contorno completo sin suavizado y con uniones en inglete; detecta el borde liso (menor RMS respecto a una recta en el cuerpo) y aplana **solo ese lomo** con un polinomio cuadrático robusto (IRLS) desvanecido en ~14 % de cada extremo, dejando el borde dentado intacto para conservar escalones y ángulos de ~45° como en la detección; si ambos lados tienen dientes no aplana; `teethOverlayDepthUnit` usa solo la banda central 10–90 % (la punta/hombro no alteran la escala); tras barrer valores con perfiles v20 reales (renderizado con Canvas real) se fijó amplitud 0.095·alto (+12 % de definición sin exagerar: los ángulos de pared ya coincidían con la silueta ~77–85° y la proporción p95/grosor pasa de 0.193 a 0.216), trazo fino (1.8 px en perfil, 1.6 px en comparación) con `strokeMiterLimit=10` para no achaflanar vértices agudos y límite de profundidad `depthUnit × (bodyHalf/depthAmplitude)` para que la punta cierre en el eje; los gráficos son Stateful y cachean las curvas preparadas (`_PreparedOverlay`); el descriptor no cambia. Validado con los originales de fondos complejos (fondo blanco, salón con luces/ventana): 7/8 tomas válidas con siluetas limpias (solo falla un fondo de monitor con texto denso); sin regresiones en los conjuntos anteriores (llave 7 v16 0.976, llave 7 v17 0.926, llave 6 0.931, llave 6 v18 0.988 de similitud media alineada). `flutter analyze` limpio y pruebas en verde.
- **Eje estable v19 (22-dic-2026):** al re-inscribir sobre fondo gris oscuro (mano/muñeca nítida abajo a la izquierda), el PCA del contorno completo se inclinaba 15–25°, torciendo la línea amarilla del eje y el borde punteado cian en el overlay de detección. En máscaras de enfoque el eje se ajusta ahora con un PCA local sobre los píxeles de la máscara sólida dentro de un radio de `0.27 × ancho` alrededor de la cruz central (la pala cruza la cruz), sin reajustes posteriores por grosor que podían engancharse a un lóbulo de la cabeza. En las 5 tomas nuevas de la llave 6 el ángulo queda en −90° ± 2° (antes −63°/−66°), la línea del eje coincide con la pala y la similitud entre las 5 referencias sube a media 0.990 (mín. 0.975). Probado también con los originales anteriores: llave 7 0/28 pares <0.72 (media 0.892), llave 6 media 0.916. `flutter analyze` limpio y 228 pruebas en verde.
- **Silueta y geometría v18 (21-dic-2026):** en fondos desenfocados la máscara se construye con la respuesta de enfoque (`focusDetail`, detalle local nítido) en vez del color, que confundía metal oscuro con clústeres del fondo; se rellenan las bandas lisas por cortes perpendiculares limitados a anchura de pala y se agrupan los componentes de borde separados menos de media pala. Si el objeto es plano (poco detalle interno) se conserva la máscara de color. La pala se rectifica muestreando la cobertura de esa máscara (sin reevaluar color en el borde, que mordía trozos de pala). Geometría: eje PCA sobre la máscara sin rellenar; perfil de grosor por recorrido contiguo máximo; punta como referencia (extremo creíble), final de llave/pala por ensanchamiento sostenido (hombro) y grosor de pala robusto (cuartil del 40 % junto a la punta); ventana anclada en la punta con distancias mínima/máxima (`4.2 × grosor`, acotada por largo de pala y espacio dentro de guía); se rechazan fragmentos diminutos (`<1.5 %` de guía, grosor `<12 px`, ventana `<60 px` o pala `<2 × grosor`). El extractor de dientes elimina la pendiente lineal residual de cada borde antes de normalizar, de modo que pequeñas inclinaciones de cámara/perspectiva no dominan el descriptor. Validado con 40+ originales reales 1920×1080 y las guías de la app: 0 tomas diminutas, siluetas completas y similitud alineada media ≈0.87–0.98 entre tomas buenas (0 pares <0.72 en llave 7, 4/91 ≈0.68–0.70 en llave 6). `flutter analyze` limpio y suite en verde.
- **Línea media (v17)**: `_refineBladeMidline` en `key_image_preprocessor.dart` busca el surco/relieve longitudinal central de la pala (contraste del centro frente a dos flancos paralelos, ambos dentro de la máscara) y ajusta el marco de la pala con una rotación pequeña (`±10°`) y un desplazamiento perpendicular (`±0.24 × shaftExtent`), con búsqueda en rejilla gruesa + fina, regularización hacia el eje actual y umbral de relieve ≥10. Si no hay surco claro (llaves sintéticas planas, fondos borrosos), devuelve `null` y se conserva el eje de la silueta. Al quedar la pala rectificada centrada en la línea media, `TeethProfileExtractor` mide los dientes de ambos lados respecto a esa referencia. Log: `[KeyGeometry] midline deltaDeg=… offset=… ridge=…` o `midlineSkip …`.
- Separación de fondo adaptativa (`BackgroundSeparator`, `services/ml/background_separator.dart`): ajusta un plano de color local robusto (IRLS) al anillo exterior para degradados suaves y construye además una **paleta k-means determinista de hasta 8 familias de color** del borde (fondo complejo/desenfocado, mano que sostiene la llave). Un píxel es fondo solo si coinciden **luma y cromaticidad** con el plano o con algún clúster; tolerancias adaptativas contenidas (`lumaTol` 24–40, `chromaTol` 0.03–0.04 sobre cromaticidad normalizada) para que una llave plateada neutra no se confunda con fondos beige/cálidos. Las sombras fundidas con la misma cromaticidad siguen siendo fondo. No hay crecimiento de región: la clasificación es por píxel para no comerse bordes suaves. El log `[KeySeg]` incluye `clusters`, `bgRms`, `bgTexture`, `ringFit`, `ringBg`, `lumaTol`, `chromaTol` y `seed=center|auto`.
- **Cruz central** (`KeyGuidePainter`, parche 11×11 = semilla): si el color de la cruz no coincide con el plano de fondo y no es común en el anillo (<18 %), se protege del catálogo de clústeres, se recuperan píxeles de ese color y se elige el componente que contiene la cruz (ignorando objetos mayores y la comprobación de varias llaves). Si la cruz cae sobre fondo/mano/anilla, la semilla se descarta y se usa la selección automática por forma/centro.
- **Agrupación de fragmentos** (`_groupComponents`): fusiona mitades clara/oscura de la misma lámina si su cromaticidad es afín (`Δcromía ≤ 0.045`, `Δluma ≤ 55`) y están cerca; no pega fondos cálidos ni piel de otro tono. Con fondo desenfocado (`ringSharpness < 5`) ambos fragmentos deben estar enfocados (`focus ≥ max(2.2, ringSharpness·2)`) y con nitidez comparable. Los fragmentos minúsculos que tocan el borde de la región se descartan del grupo principal.
- **Nitidez/enfoque (`sharpness`)**: `BackgroundSeparator` calcula un mapa de nitidez (gradiente central de luma) y `ringSharpness` del fondo. Con fondo desenfocado (`0.25 < ringSharpness < 4.5`, puerta `focusGate = max(3.2, ringSharpness·3)`): (1) se recorta el primer plano a píxeles enfocados (o vecinos a 1 px de uno enfocado) para eliminar manchas desenfocadas del fondo; (2) la sobrescritura de semilla admite tolerancia ancha solo en píxeles enfocados (recupera el interior metálico cepillado); (3) si la máscara queda hueca se rellenan los huecos entre runs contiguos de cada corte transversal al eje de la llave (`_fillSpanwise`, hueco máximo 9 % del lado) y luego `_fillEnclosedHoles`; (4) la puntuación de selección premia componentes enfocados. El log añade `focus`, `bgFocus`. La visera de análisis pasó a `insetFraction 0.015`.
- **Geometría**: la dirección de la punta se decide por la zona más gruesa de la silueta (bins con grosor ≥94 % del máximo, la cabeza) y la punta es el extremo más alejado; evita que un borde/aro de cabeza ocluido por el pulgar marque `keyClipped` falso. El chequeo de `frame.clipped` va antes del rechazo por `ambiguousMask`.
- Con diagnóstico activo (`KEY_DIAGNOSTICS=true`): cada toma procesada (aceptada o rechazada) guarda el **JPEG original a resolución completa** en `tmp/key_library_debug/<ms>_orig_<ok|fail_motivo>_r<left>_t<top>_w<width>_h<height>.jpg` (máx. 20; incluye la región normalizada de la guía para reproducirla offline); las rechazadas guardan además `*_guide.jpg` y `*_mask.jpg` (máx. 40). El overlay de Detección tiñe el fondo separado y el log `[KeyGeometry] clippedCheck` detalla punta/ventana si se marca recorte.
- Hoja enderezada 384×384; comparación en banda central; alineación fraccional (traslación, escala, flip, reversed); 384 puntos por borde (768 valores).
- Similitud mostrada: `strictSimilarity` lineal `0.52 -> 0 %`, `0.98 -> 100 %`.
- Umbrales: `MatchThresholds.provisional` (`minTopScore 0.60`, `minTopTwoMargin 0.05`); inscripción con similitud mínima `0.72`.
- Reconoce llaves rotadas, invertidas, boca abajo y giradas de cara (flip). Usa dientes antes que cabeza/color/tamaño.

### Puntos — `key-dimple-v6.p1` (Beta)

- Preprocesado: `dimple-channel-gradient-v6`. Cara enderezada 512×512.
- **No** depende de detectar círculos para comparar. `DimpleBandDetector` (`dimple_band.dart`) localiza el canal de puntos con un perfil lateral de relieve (media del gradiente horizontal de alta frecuencia por columna):
  1. si encuentra dos surcos guía persistentes cuya separación es 0.24–0.55 del ancho de la hoja y su interior concentra ≥60 % del mejor relieve, usa la banda entre ellos (`DimpleBandSource.lines`);
  2. si no, elige la ventana de ancho fijo `0.42 × ancho de hoja` con mayor relieve medio y la **recentra en el centro de masa del relieve** de las columnas cercanas (`DimpleBandSource.relief`): el argmax puro tiene meseta y saltaba ~8 px entre tomas de la misma llave. Sigue la columna de puntos esté donde esté (también si la cara quedó enderezada al revés);
  3. si el relieve no tiene estructura clara, banda centrada de respaldo `±0.20` del ancho (`DimpleBandSource.fallback`).
- La franja de la banda (inset 6 % por lado) se remuestrea a 96×256, se pasa a luma, se **resta la media ponderada de cada fila** (quita derivas de brillo a lo largo de la llave, recentrando en 128), CLAHE (4×16 tiles, 64 bins, clip 2.0), **normalización de contraste por fila** (cada fila de la tira a desviación estándar 1, recentrada en 128, para que una fila con brillo especular no domine), magnitud de gradiente, pooling 24×48 = **1152** valores, recorte de atípicos `media + 2.5·std`, centrado y normalizado L2. Las filas de los extremos (`verticalTrimFraction = 0.07`: 3 arriba y 3 abajo de 48) quedan en **cero** y no participan en media/desviación: hombro y punta son comunes entre llaves distintas. (La evaluación offline con tiras reales mostró que cambiar la rejilla a 16×72/12×96 o recortar brillos no mejora; la normalización por fila sí ayuda algo en tomas con brillo.)
- Inscripción de puntos: umbral `EnrollmentThresholds(minPairwiseSimilarity: 0.45)`. “Conservar toma” (forzar una toma rechazada) se bloquea si la similitud cruda al centroide es `< max(EnrollmentConfig.dimpleForceGuardSimilarity 0.30, umbral de inscripción)` = 0.45; el diálogo solo ofrece “Repetir”. Si la toma sí alcanza el umbral pero falla el acuerdo por referencia, aún se puede conservar. En dientes no cambia.
- `DimpleComparator`: `columns=24`, `rows=48`, desplazamientos `maxShiftX=1`, `maxShiftY=2`, rotación 180°, **nunca** espeja la cara (solo se reconoce la cara inscrita).
- `DimpleDetector` (círculos) se conserva para el overlay de “Detección” y el filtro de captura `noDimples`; los puntos detectados se restringen a la banda.
- Puntuación de referencias: `ReferenceMatcher(useInlierConsensus: true)` para puntos. Con ≥3 referencias, las que quedan fuera de `best - 0.15` no solo se excluyen del apoyo: si hay outliers, el término de centroide se sustituye por la media de las referencias que sí coinciden (si es mayor); si ninguna otra coincide, la puntuación queda en la mejor referencia. Así las tomas forzadas con “Keep shot” de baja similitud no hunden a la llave correcta.
- Calibración (20-dic-2026, llaves reales): `dimpleSimilarity` piso `0.10`, techo `0.80`; `MatchThresholds.dimple` `0.50 / 0.06`; inscripción dimple `0.45`. En sintético misma llave ~0.97 vs distinta ~0.36.
- Etiquetas UI: “Puntos · Beta” / “Dimples · Beta”.

### Diagnóstico y evaluación

Todo el detalle de logs, base de datos, `.klbak` e imágenes de diagnóstico está en **“Debugging: cómo leer toda la información”** más abajo.

- `samples/puntos/<llave>/*.jpg` para `tool/dimple_eval.dart`. `samples/` está en `.gitignore`.

## Requisitos de producto (invariantes)

- **Offline total.** Sin red ni telemetría. Guardar solo descriptores y las fotos/diagnósticos de baja resolución guardados deliberadamente. El historial general (`scan_history`) caduca a los 7 días.
- **Fotografía guiada** a pantalla completa, poco texto, feedback compacto y persistente; etapa de metadatos separada. Sin tapetes impresos; tolerar llaves en mano/llavero. **Autofoco continuo:** al inicializar la cámara se fija `FocusMode.auto` (y exposición auto); el controlador re-arma el autofoco al centro cada 8 s mientras la vista previa está abierta, cuando el análisis marca desenfoque con contraste suficiente (cooldown 2,5 s, evita cazar en fondos planos/oscuros), al cambiar el zoom, al tocar para enfocar y tras cada captura (el adaptador reactiva `FocusMode.auto` antes de reanudar el stream). Log `[KeyCapture] autofocus requested (periodic|blurred)`.
- **Inscripción:** 2–5 referencias por llave (recomendado 3). Fotos muy similares se aceptan con aviso no bloqueante; existe `Keep shot` para forzar. Si una captura/guardado posterior falla, **conservar** las capturas ya aceptadas.
- **Resultados:** mostrar porcentajes como “Similitud” (no probabilidad) con etiquetas “Mejor coincidencia” / “Coincidencias posibles” / “Sugerencias ordenadas”. Si es “Mejor coincidencia” solo se muestra la mejor llave y las demás quedan plegadas tras **“Ver similares (N)”**; en candidatos ambiguos/dudosos se puede tocar **“Ver llave”** en cada tarjeta para abrir su perfil y revisar fotos/referencias antes de decidir. Cámara en pausa mientras se muestran resultados. **Auto-captura activada por defecto** (preferencia `auto_capture_enabled` persistida en `app_settings`, disponible al identificar y al inscribir; el usuario puede desactivarla con el botón Auto). **Zoom 2× por defecto** al iniciar la cámara (con clamp al rango del dispositivo y fallback a 1×). El botón «+» del catálogo mantiene siempre la forma «+». La gráfica de perfil dibuja el contorno completo sin suavizado ni aplanado polinómico y con proporciones coherentes; se puede guardar como PNG 2× (1600×600) y el backup incluye PNG de las gráficas. Reducción de calor: hoja 384×384, 384 puntos/borde.
- **Perfil de llave:** biblioteca de referencias y pestañas Foto / Perfil de dientes / Detección (y visor).
- **Catálogo:** llaveros muchos-a-muchos, **por defecto cerrados** y se abren/cierran tocando la barra del llavero (sin flechita a la derecha; «Sin llavero» empieza abierto), renombrar/color/eliminar, búsqueda (auto-expande secciones que coinciden), menú rápido, hoja “+” con Llave/Llavero, iconos con color. **Mantener pulsado y arrastrar:** una llave se arrastra a otro llavero o a «Sin llavero» (de un llavero a otro pregunta **Copiar** o **Mover**; copiar la deja en ambos, mover la quita del llavero de origen); un llavero se arrastra sobre otro llavero para reordenarlo (`sort_order` persistido) o sobre «Sin llavero» para mandarlo al final; auto-scroll cerca de los bordes. El catálogo entra deslizándose desde la derecha y sale por la derecha al salir de Identificar.
- **Ajustes:** PIN opcional de 6 dígitos + biometría solo al abrir la app; tema claro/oscuro/auto; idioma español/inglés/auto (por defecto español); exportar/importar `.klbak`; borrar todo el catálogo exige escribir `BORRAR`, conserva ajustes/PIN y permite deshacer; hápticos y accesibilidad.
- **Robustez:** los diagnósticos nunca deben bloquear el arranque, la captura ni el matching (todo va dentro de `try/catch` best-effort).

## Convenciones

- UI y textos nuevos: añadir la cadena en `lib/l10n/app_strings.dart` (clave en español + traducción al inglés); nada de strings sueltos en widgets.
- Respetar la arquitectura por capas: `domain` sin dependencias de Flutter/plataforma; `data` implementa puertos; `services` lógica pura testeable; `features` UI/controladores.
- El procesamiento pesado vive en el isolate (`services/ml/ml_worker*.dart`, `worker_protocol.dart`); no bloquear el hilo de UI.
- Al cambiar un pipeline, subir su id de versión (`key-...-vN.p1`) y su preprocessing; los vectores de la versión anterior quedan obsoletos y la llave pide re-inscripción (comportamiento esperado).
- Añadir/actualizar pruebas en `test/` junto al área tocada; `flutter analyze` limpio y `flutter test` verde antes de publicar.
- No commitear `key.properties`, `*.jks`, `*.keystore`, `samples/`, `build/`, APK/AAB (ya en `.gitignore`).

## Subir cambios a GitHub (obligatorio)

- **Cada vez que se hagan cambios, hay que subirlos a GitHub al terminar**, sin esperar a que el usuario lo pida.
- Hacer commit en `main` con un mensaje que resuma brevemente los cambios realizados (qué se cambió y por qué) y ejecutar `git push origin main`.
- Para releases usar `.\tool\release.ps1 -Version X.Y.Z -Apk` (o sin `-Apk` para AAB): además del commit y el push, hace el bump de versión y crea el tag `vX.Y.Z`. No redirigir su salida con `2>&1` en PowerShell 5 (el aviso de CRLF de git se interpreta como error y corta el script).
- Antes de terminar, comprobar que el árbol queda limpio (`git status`) y que `main` local y `origin/main` coinciden.

## Estado y pendientes

- Publicado hasta **v0.28.2+34** (el tag `v0.28.2` apunta al commit de release; después solo hay commits de documentación, guía y mejoras de puntos en `main`). `flutter analyze` limpio; 196 pruebas en verde.
- **Línea media de la pala v17 (21-dic-2026):** tras probar la v16 con originales reales a 1920×1080 (guardados por el diagnóstico), se observó que el eje de la silueta (PCA) se desviaba unos grados respecto al surco central de la pala (p. ej. −95°/−103° frente a −90° reales). Se añadió `_refineBladeMidline` para anclar el marco a la línea media (ver arriba); en los originales reales de la llave 7 el ángulo queda en ~−88.6° a −90.3°, las similitudes entre tomas buenas suben a 0.88–0.99 (antes 0.88–0.96) y el perfil de dientes se extrae centrado en la línea media. Pruebas: `flutter analyze` limpio y suite en verde (incluye la prueba sintética con línea de relieve central). **Pendiente:** re-inscribir llaves en el iPhone con pipeline `v17` y evitar “Conservar toma” cuando la similitud sea muy baja (en la v16 se forzó una toma de 0.005 que contaminó las referencias). El pipeline de puntos no cambió.
- **Reconocimiento de puntos (datos reales del 20-dic, 4 llaves v4: puntos 13, 11, 15, 25):** top-1 correcto en 4/4 escaneos, pero 2 con puntaje bajo: “puntos 11” 0.967 (Mejor coincidencia), “puntos 25” 0.696 (Mejor coincidencia, segunda “puntos 11” a 0.581), “puntos 13” 0.517 (Sugerencias ordenadas, bajo el umbral 0.55), “puntos 15” 0.491 (Coincidencias posibles, ambiguo). Causas principales: (1) la banda de `[KeyDimple]` casi siempre cae al respaldo central `bandFromLines=false` (0.43–0.75) o salta a un extremo (0.64–1.00, 0.73–1.00) -> franja inestable entre tomas; (2) referencias forzadas con “Keep shot” de similitud ~0.16–0.20 en puntos 15 y 25 (health `lowPairs` 6/10 y 4/10) que hunden el promedio; (3) solapamiento entre llaves: pares de referencias de llaves distintas llegan a coseno crudo 0.606 (puntos 11 vs 25, ~72 % mostrado) frente a misma llave 0.675–0.906 (p13), 0.528–0.870 (p11), 0.08–0.79 (p15), 0.12–0.74 (p25). **v5 implementado (20-dic, `key-dimple-v5.p1`):** banda por relieve del canal (`lines`/`relief`/`fallback`, colores cian/lima/magenta en Detección, `bandSource` y `bandPx` en `[KeyDimple]`), rejilla 24×48 = 1152, franja 96×256, puntuación robusta de referencias (`useInlierConsensus`) y umbral dimple `0.50 / 0.06`. Las llaves inscritas con v4 piden re-inscripción. **Pendiente:** re-inscribir las 4 llaves en el S24 con v5, repetir los escaneos, jalar BD/log y confirmar separación y umbrales reales; si hace falta, afinar `reliefBandWidthFraction` o `dimpleSimilarity`. Además (20-dic): descriptor v5 con poda de extremos (7 % arriba/abajo) y resta de media por fila; guarda de “Conservar toma” en puntos (`< 0.30`); instrumentación `[KeyPerf] dimple ...` e `identifyMs`; optimizaciones de crop/miniatura/decode/worker (ver sección de debugging). **Pruebas reales v5 (15:24–15:32, 4 llaves re-inscritas: 13, 11, 15, 23):** la banda quedó estable (39/40 `relief`, px ~250–308) y la separación entre llaves distintas mejoró (máx crudo 0.360 ≈37 % vs 0.606 en v4), pero los escaneos siguen inestables: 4/9 “Mejor coincidencia” y 5/9 débiles; la misma llave 13 dio 0.688, 0.361 y 0.930 con la misma banda. Causa principal: el descriptor depende demasiado de la luz/brillos especulares (la toma de 0.361 tiene los puntos como brillos blancos frente a referencias oscuras). Además la banda oscilaba ~8 px por meseta del argmax y “puntos 11” se guardó forzada con referencias inconsistentes (pares 0.22–0.59, `minPair 0.225`). **v6 (20-dic):** banda recentrada en centro de masa del relieve, normalización de contraste por fila tras CLAHE, inscripción dimple a 0.45 y guarda de “Conservar toma” contra el umbral de inscripción. Evaluación offline con las tiras reales (20 refs + 9 escaneos): la rejilla 16×72/12×96/18×64, el recorte de brillos y ampliar desplazamientos no mejoraron; la normalización por fila subió tomas débiles (p. ej. 0.36→0.43) sin subir la similitud cruzada. **Pendiente:** re-inscribir las llaves con v6 incluyendo al menos una toma con luz/ángulo distinto (para cubrir brillos), escanear 2–3 veces cada una, jalar BD/log y recalibrar umbrales/`dimpleSimilarity`. Si la luz sigue dominando, siguiente línea: combinar con la constelación de puntos detectados (`positions` en `[KeyDimple]`, su secuencia `v` es estable entre tomas).
- **Firma release / beta APK:** configurada con keystore propio en `android/key.properties` (ignorado por git; keystore en `C:\Users\Emili\Documents\key_library_keystore\`). El APK release firmado no actualiza encima del build debug antiguo (firma distinta): exportar `.klbak`, desinstalar debug e instalar release. Detalles en `docs/PUBLISHING.md`.
- **Play Store:** pendiente de cuenta de desarrollador. Faltan icono adaptativo/splash, política de privacidad pública, formulario Data Safety, capturas/feature graphic/textos, AAB subido y prueba cerrada (12 testers/14 días si la cuenta es nueva). La función de puntos v6 sigue en Beta oculta por defecto con el toggle de Configuración.
- Opcional: crear GitHub Releases por tag con `gh` adjuntando APK/AAB.
- No hay README ni CHANGELOG en la raíz; `docs/PUBLISHING.md` documenta publicación.

## Debugging: cómo leer toda la información

Objetivo: pasar de “la app falló” a la causa concreta en pocos minutos. Casi todo lo necesario ya queda guardado; solo hay que saber dónde.

### 1. Fuentes de información

| Fuente | Dónde vive | Para qué sirve |
| --- | --- | --- |
| Log de texto `[Key...]` | `key_library_debug.log` (+ `.1` rotado) en el directorio de bases de datos de la app | Traza paso a paso de captura, segmentación, geometría, matching e inscripción (solo build **debug**; ver aviso abajo) |
| Imágenes de diagnóstico | Columnas `diagnostic_jpeg` y `thumbnail_jpeg` de `key_reference_photos` y `scan_history`; en la app, pestaña **Detección** | Ver qué recortó, enderezó y detectó la app en cada toma |
| Base SQLite | `databases/key_library.sqlite` (schema v7) | Perfiles, vectores, referencias, fotos e historial de escaneos |
| Copia `.klbak` | **Ajustes -> Copia de seguridad -> Exportar** | Única vía para sacar datos reales de un build **release** |
| Overlays en vivo | Pantalla de cámara y hoja de resultados | Confirmar en el momento qué está viendo la app |

**Aviso importante sobre los logs:** `DebugLog` (`lib/services/debug_log.dart`) intercepta `debugPrint` y guarda en archivo las líneas que empiezan por `[Key`, con sello UTC ISO-8601. Los logs y overlays de detección se controlan con la constante de compilación `kKeyDiagnostics` (`lib/services/diagnostics.dart`): activa en builds debug y, en builds release, solo si se compila con `--dart-define=KEY_DIAGNOSTICS=true`. Sin ese define, el release normal no emite logs ni overlays. **El antiguo interruptor oculto de Ajustes (7 toques) y su marcador persistente fueron eliminados**; el único modo de diagnóstico es la constante de compilación. Al arrancar con diagnóstico activo se limpia `tmp/key_library_debug` y se instala `DebugLog` en el directorio de bases de datos.

**Build release con diagnóstico (AOT, misma firma y datos que el release normal; sigue sin ser debuggable):**

```powershell
flutter build apk --release --split-per-abi --dart-define=KEY_DIAGNOSTICS=true
```

Con él los `[Key...]` salen por `adb logcat -s flutter` y se guardan las imágenes de Detección en la BD, pero `run-as` sigue fallando: los datos se sacan con `.klbak`.

**Build debuggable (JIT, para `run-as` y logs en archivo; es el que está instalado ahora en el S24):**

```powershell
flutter build apk --debug --split-per-abi --target-platform android-arm64
& "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe" -s RFCY204GERB install -r build\app\outputs\flutter-apk\app-arm64-v8a-debug.apk
```

No marcar `isDebuggable = true` en el build type `release`: Flutter lo trata como build debug (JIT, ignorando AOT) y el APK “release” generado no sirve. El APK debug arm64 pesa ~109 MB, usa la misma firma debug y su `versionCode` (2034 para `+34`, prefijo 2000) coincide con el split arm64, así que actualiza sin desinstalar ni perder datos. Es más lento (JIT), solo para depurar. Para extraer archivos por USB, redirigir con `cmd /c` (el `>` de PowerShell 5 corrompe binarios):

```powershell
cmd /c "`"$adb`" -s RFCY204GERB exec-out run-as com.keylibrary.offline_key_identifier cat databases/key_library.sqlite > key_library.sqlite"
```

### 2. Obtener los datos del teléfono

**Release (el S24 ahora mismo):** `run-as` falla (`package not debuggable`) y logcat no muestra prints de Flutter. Hay que exportar desde la app:

1. En la app: **Ajustes -> Copia de seguridad -> Exportar**, elegir carpeta (p. ej. Descargas).
2. En la PC: `adb -s RFCY204GERB pull /sdcard/Download/<archivo>.klbak`. También sirve pasar el archivo por USB o nube.

**Build debug** (misma firma debug que el release actual, pero lento y ~200 MB; el build release de diagnóstico de arriba es preferible para pruebas reales):

```powershell
flutter run -d RFCY204GERB                         # logs [Key...] en consola
adb -s RFCY204GERB logcat -v time -s flutter       # o por logcat
$adb = "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe"
& $adb -s RFCY204GERB shell am force-stop com.keylibrary.offline_key_identifier
& $adb -s RFCY204GERB shell "run-as com.keylibrary.offline_key_identifier ls -la databases"
cmd /c "`"$adb`" -s RFCY204GERB exec-out run-as com.keylibrary.offline_key_identifier cat databases/key_library_debug.log > key_library_debug.log"
cmd /c "`"$adb`" -s RFCY204GERB exec-out run-as com.keylibrary.offline_key_identifier cat databases/key_library.sqlite > key_library.sqlite"
```

Si faltan escrituras recientes, copiar también `key_library.sqlite-wal` y `key_library.sqlite-shm` (mismo comando con `cat`).

### 3. Formato del `.klbak`

Gzip de un JSON con `format: "key-library-backup"`, `version: 2` (la importación acepta también `version: 1`), `exportedAtMs` y estas claves (excluye ajustes, PIN, tema e idioma):

- `originals`: por `profileId` + `sampleIndex`: `jpeg` (base64 del original de hasta 1920 px, q88, 4:4:4, orientación aplicada), `width`, `height`, `captureRegion` (JSON de la región usada), `createdAtMs`. Se usan para re-escanear automáticamente al cambiar de pipeline; no se recomprimen ni se sustituyen por miniaturas.
- `charts`: `profileId`, `pipelineId`, `sampleIndex`, `png` (base64 PNG 1600×600 de la gráfica de perfil del descriptor, sin pérdida) para revisión y diagnóstico de la distorsión visual.

- `profiles`: `id`, `keywayCode`, `manufacturer`, `notes`, `colorValue`, `keyType` (`teeth` | `dimple`), `createdAtMs`, `updatedAtMs`.
- `keyrings` y `memberships`: `{ "<keyringId>": [profileIds...] }`.
- `embeddings`: por `profileId` + `pipelineId`: `dimensions`, `sampleCount`, `vector` (base64 de float32 little-endian).
- `samples`: por `profileId` + `pipelineId` + `sampleIndex`: `dimensions`, `vector` (base64 float32 LE), `createdAtMs`.
- `photos`: por `profileId` + `pipelineId` + `sampleIndex`: `thumbnailJpeg` (base64 JPEG), `diagnosticJpeg` (base64 JPEG o `null`), `createdAtMs`.
- `history`: `createdAtMs`, `kind`, `profileId`, `keywayCode`, `resultLabel`, `similarity`, `pipelineId`, `thumbnailJpeg`, `diagnosticJpeg`.

Para inspeccionarlo: descomprimir gzip + `ConvertFrom-Json` en PowerShell, o un script Dart con `dart:io` (`gzip.decode`) y `dart:convert`; para volcar las imágenes, `[Convert]::FromBase64String(...)` y escribirlas a disco. En PowerShell, `System.IO.Compression.GZipStream` sirve para leer el `.klbak` sin herramientas extra.

### 4. Base SQLite y helper para consultarla

Tablas relevantes (schema v9; los vectores son float32 little-endian, no asumir que estén normalizados):

- `keyrings`: `sort_order` define el orden en el catálogo; `reorderKeyrings` lo actualiza en transacción.

- `key_reference_originals`: originales de alta calidad ligados a perfil + `sample_index` (no al pipeline), con `capture_region` JSON.
- `key_reference_photos`: miniaturas y diagnósticos del pipeline activo.
- Al guardar una llave se purgan las filas de pipelines obsoletos del mismo perfil; la migración v8 hace lo mismo para perfiles que ya tienen un pipeline activo (conservando perfiles antiguos solo con pipeline viejo para su re-inscripción).

- `key_profiles`: catálogo (`key_type` = `teeth` | `dimple`).
- `profile_embeddings`: centroide por `profile_id` + `pipeline_id`; solo puntúa el pipeline activo del tipo de llave.
- `key_reference_samples`: vector de cada referencia (`sample_index` 0..N-1).
- `key_reference_photos`: `thumbnail_jpeg` / `diagnostic_jpeg` de cada referencia.
- `scan_history`: escaneos de los últimos 7 días: `result_label`, `similarity`, `pipeline_id`, `thumbnail_jpeg`, `diagnostic_jpeg`. El `result_label` puede estar en inglés o español según la versión/idioma con que se guardó; la UI lo localiza al mostrar.
- `keyrings`, `keyring_members`, `app_settings` (`theme_mode`, `lock_enabled`, `biometric_enabled`, etc.).

No hay Python en la PC. Para consultar SQLite desde PowerShell, en `%LOCALAPPDATA%\Temp\opencode\keylib_diag\sqlite_lite.cs` hay un helper C# (`SqliteLite`) que usa `build\native_assets\windows\sqlite3.dll` (regenerar ese DLL con un build de Windows si no existe). Esa carpeta es temporal: si el helper ya no está, se puede volcar primero el `.klbak` a JSON, que es más simple y no necesita SQLite. Uso típico (trabajar siempre sobre una **copia** de la BD, nunca sobre la original):

```powershell
Add-Type -TypeDefinition (Get-Content "$env:LOCALAPPDATA\Temp\opencode\keylib_diag\sqlite_lite.cs" -Raw) -Language CSharp
[SqliteLite]::Open("$PWD\key_library.sqlite")
[SqliteLite]::Query("select id, datetime(created_at_ms/1000,'unixepoch','localtime'), result_label, round(similarity,3), pipeline_id, profile_id from scan_history order by id", 0) | ForEach-Object { $_ -join ' | ' }
# Extraer diagnósticos: Blob(sql, fila, columna) devuelve los bytes. Query muestra los BLOB como "<BLOB n>".
$rows = [SqliteLite]::Query("select id from scan_history order by id", 0)
for ($i = 0; $i -lt $rows.Count; $i++) {
  $b = [SqliteLite]::Blob("select diagnostic_jpeg from scan_history order by id", $i, 0)
  if ($b) { [System.IO.File]::WriteAllBytes("$PWD\diag\scan$($rows[$i][0]).jpg", $b) }
}
```

Notas del helper: `Query(sql, maxRows)` (0 = todas las filas), `Cols(sql)`, `Blob(sql, fila, columna)` (fila 0-based); no llamar a `Close()` (el DLL exporta `sqlite3_close_v2`, no `sqlite3_close`).

### 5. Catálogo de logs `[Key...]`

Formato: `<timestamp UTC> [KeyXxx] campo=valor ...`. Valores como `null` en Dart aparecen literalmente.

- `[KeyCapture]` — ciclo de cámara y captura: `autofocus requested (periodic|blurred)`, `camera initialized: permission=...`, `shot N (trigger) start`, `shot N preprocess accepted image=384x384 foreground=... preprocessMs=...`, `shot N descriptor extracted dimensions=768 embedMs=...`, descartes por `stale request`, `onCaptured callback failed: <error>`, `setActive false`, `suspend pausing camera`. Si una toma no llega a `preprocess accepted`, el problema es de encuadre/calidad/segmentación; si llega a `descriptor extracted` pero no se guarda, mirar `[KeyEnroll] save rejected`.
- `[KeyPerf]` — tiempos en ms de dientes (`decode`, `crop`, `seg`, `geometry`, `rectify`, `thumb`, `overlay`, `total`) y tamaños (`thumbnailBytes`, `diagnosticBytes`); `failed=<issue>` cuando el preprocesado se rechaza (`decodeFailed`, `blurred`, etc.). Para puntos: `[KeyPerf] dimple decode= crop= seg= rectify= circles= channel= thumb= diag= total=` (bytes `thumbnailBytes`/`diagnosticBytes`). `[KeyMatch]` empieza con `identifyMs=` (identificación completa: recuperación + verificación de referencias). `total` de varios cientos de ms es normal; cifras de >1 s o `overlay`/`diag` altos explican calor/lentitud.
- Optimizaciones de velocidad ya aplicadas: muestreo directo sobre bytes RGB empaquetados (sin `RgbSample` por píxel), `_cropGuide` de puntos por área en una pasada (sin `copyCrop` a resolución completa), miniatura de dientes desde la guía de 768, `decodeJpg` directo y `bakeOrientation` solo con rotación EXIF, buffers grandes al/del worker con `TransferableTypedData`, y caché en el worker por `cacheToken` (`ProcessedKeyImage.cacheToken`) para que `embed`/`embedDimple` reutilicen rgb+mask sin reenviarlos ni recalcular la banda. La cámara sigue en `ResolutionPreset.veryHigh`.
- `[KeyReprocess]` — re-escaneo automático de originales al cambiar de pipeline: `profile=… keyway=… result=migrated|failed|error`, `sample=… rejected issue=…`. Se ejecuta al abrir el catálogo/arrancar la app si faltan vectores del pipeline activo y hay originales; los fallos se marcan en `app_settings` (`reprocess_attempted_<profileId>_<pipelineId>`) para no reintentar en cada arranque y no borran datos previos.
- `[KeySeg]` — segmentación de dientes: incluye `mode=solid|defocused`, `valueContrast=0..1`, `reason=…` y `mask=focus|colour`; `focusSegmented` usa la máscara de enfoque solo cuando hay evidencia de fondo desenfocado y detalle en la cruz, y `valueContrast` mide el contraste de luma entre la semilla central y el plano de fondo. `clusters`, `toneGain`, `shadowRatio`, `components`, `selectedArea`, `areaFraction`, `elongation`, `touchesBoundary`, `bounds=(x,y)-(x,y)`. `rejected mask quality` si `areaFraction > 0.22` o `elongation < 1.75`: la máscara incluyó fondo o el objeto no parece llave.
- `[KeyGeometry]` — `roughFrame window center angleDeg clipped=false` (postura inicial); `clipped=true tipNearBoundaryOrWindowOutsideGuide frameWindow=...` -> la llave toca el borde del encuadre (`keyClipped`); `diagnosticOnly=true spine=... fallback=... score=... inlier=... rms=... applied=false` es solo informativo (no cambia el descriptor); `shoulder=.../... spine=... tip=...` (anclas del perfil de dientes).
- `[KeyProfile]` — descriptor de dientes: `columns=384 len=768 smoothing=0 topMax=... topRms=... bottomMax=... bottomRms=...`. Un `topRms`/`bottomRms` muy bajo sugiere hoja sin dientes visibles o desenfocada.
- `[KeyMatch]` — resultado de una identificación en dientes (en la app es la línea más importante):
  - `status=matched|noConfidentMatch|emptyCatalog|reEnrollmentRequired`; `matched` exige `top >= threshold` y (`margin >= minMargin` o un solo candidato). `emptyCatalog`: catálogo vacío; `reEnrollmentRequired`: no hay vectores del pipeline activo (p. ej. tras subir de versión el pipeline).
  - `candidates`, `top`, `second`, `margin` (`top - second`), `threshold`, `minMargin`, `ambiguous` (`true` si `top >= threshold` pero el margen no alcanza).
  - `ranked=[profileId:score,...]` (top 5), `topProfileId`, `secondProfileId`.
  - `topRefScores=[...]` similitud de cada referencia de la mejor llave; `topRefIndex` (0-based), `topRefScore`, `centroidScore`.
  - `teethRaw` (similitud cruda de banda central, antes de `strictSimilarity`), `globalRaw` (coseno del perfil completo en la alineación elegida).
  - `alignShift`, `alignScale`, `flip`, `reversed`, `alignAtLimit`. `alignAtLimit=true`: la mejor alineación cae en el borde de la rejilla de búsqueda y podría haber una mejor fuera; `flip=true`: cara girada; `reversed=true`: punta invertida.
  - Equivalencia con la UI: `matched` -> “Mejor coincidencia”; `noConfidentMatch` con `ambiguous=true` -> “Coincidencias posibles”; resto -> “Sugerencias ordenadas”.
- `[KeyOverlay]` — overlay de dientes al mostrar resultados: `ref=1..N` (1-based), `similarity`, `shift`, `scale`, `flipped`, `reversed`, `alignScanToReference`, `displaySmoothed=true`. Solo visual, no decide el resultado.
- `[KeyEnroll]` — inscripción:
  - `candidate accepted: centroidSimilarity=... best=... agreeing=N/M threshold=... duplicate=... samples=... forced=false align...` (la toma se aceptó).
  - `candidate rejected: issue=... agreeing=N/M threshold=... samplesKept=...` (no coincidió con las anteriores; se conservan las aceptadas).
  - `candidate force-accepted by user ...` (override “Keep shot”).
  - `reference health: samples=... minPair=... meanPair=... worstPair=i-j lowPairs=k/N` (calidad interna de las referencias).
  - `candidate accepted: first reference` (primera toma).
  - `save rejected: forceSave=...` / `save accepted: forceSave=...` al persistir. Un `save rejected` tras capturas aceptadas no debe borrarlas.
- `[KeyDimple]` — pipeline de puntos:
  - Éxito: `points=N faceAspect=... widthPx=... band=<izq>-<der> bandFromLines=<bool> bandSource=<lines|relief|fallback> bandPx=<izq>-<der> edge=... positions=u,v:radio|...`. `band` son fracciones 0–1 del ancho de la cara; `bandSource` dice cómo se eligió la banda: `lines` = par de surcos guía, `relief` = ventana de mayor relieve (canal de puntos), `fallback` = banda centrada sin evidencia; `bandPx` son los píxeles en la cara de 512; `edge` es la energía media de gradiente (si es muy baja el canal no tiene relieve); `positions` son los círculos detectados en coordenadas normalizadas `u` (a lo ancho), `v` (a lo largo) y radio fraccional, solo diagnóstico.
  - Fallos: `segmentation failed: no blade` (`keyNotFound`), `rectification failed`, `rectify: shaft widths empty`, `rectify: invalid shaftWidth=...`, `rectify: low mask coverage X/Y`, `channel analysis failed`. Sin círculos -> issue `noDimples` (no llega a log).

### 6. Guía rápida: síntoma -> qué mirar

| Síntoma | Primer sitio a mirar | Causa probable |
| --- | --- | --- |
| “Sugerencias ordenadas” con `top` muy bajo en dientes | `[KeyMatch]` `top`, `alignAtLimit`, `[KeySeg]`/`[KeyGeometry]` y la imagen de Detección | Recorte/encuadre malo, llave cortada (`clipped`), máscara rechazada, alineación en el límite o foto ambigua; revisar la referencia del perfil |
| “Coincidencias posibles” (`ambiguous=true`, `top >= threshold`, `margin` bajo) | `ranked`, `topProfileId`, `secondProfileId` | Dos llaves del catálogo se parecen en los dientes; distinguirlas con mejores referencias (más ángulos) o revisar si son la misma llave duplicada |
| La llave correcta queda 2.ª con diferencia pequeña | `topRefScores` de ambas y sus imágenes de Detección | Una referencia mala de la llave correcta o una referencia muy parecida de otra llave |
| Toma rechazada al inscribir | `[KeyEnroll] candidate rejected: issue=... agreeing=...` | La nueva toma no coincide con las ya aceptadas; repetir con ángulo/pose similar o usar “Keep shot” si es deliberado |
| Se pierden capturas ya aceptadas al fallar el guardado | `[KeyEnroll] save rejected` y la lista de referencias | Bug: debe conservarse lo aceptado; revisar `enroll_controller.dart` |
| Puntos: reconocimiento inestable o banda dudosa | `[KeyDimple] band=... bandSource=... bandPx=... edge=...` + panel central del diagnóstico | `bandSource=fallback` (sin evidencia de canal), banda que no cubre la columna de puntos o energía `edge` muy baja |
| Puntos: “no se detectaron puntos” | Imagen de Detección y círculos | `DimpleDetector` no encontró círculos (filtro `noDimples`); no afecta al descriptor si se relaja/omite el filtro, pero hoy bloquea la captura |
| Lentitud o calor | `[KeyPerf] total=...`, `overlay=...` | Resolución de hoja/overlay; recortar trabajo en el isolate, no en la UI |
| “Pide re-inscripción” tras actualizar | `pipeline_id` en `profile_embeddings` vs `PipelineContract` | Cambió la versión del pipeline; es esperado: re-inscribir la llave |

### 7. Imágenes de diagnóstico: cómo leerlas

- **Dientes:** overlay con la máscara, la ventana de hoja y los puntos de borde; sirve para ver si la hoja está completa, centrada y con dientes nítidos.
- **Puntos (832×512 en v5/v6):** panel izquierdo = recorte guiado; centro = cara enderezada 512×512 con la banda del canal y círculos verdes (puntos); derecho = tira CLAHE 96×256 ampliada ×2 a gris (la “foto larga en blanco y negro” del canal, que es lo que compara el descriptor). Color de la banda: **cian** = surcos guía emparejados, **lima** = ventana de mayor relieve, **magenta** = respaldo centrado. Si la tira se ve plana/ruidosa o la banda no cubre la columna de puntos, el descriptor no puede distinguir bien.
- Se pueden ver sin PC en el perfil de la llave (referencia -> “Detección”) y en el historial de escaneos (“Detección”), o extraer de la BD/`.klbak` como se explicó arriba.

### 8. Evaluación offline y reglas de análisis

- `tool/dimple_eval.dart`: colocar fotos originales en `samples/puntos/<llave>/*.jpg` y ejecutar `flutter test tool/dimple_eval.dart --reporter expanded`; imprime similitudes por pares, separación misma-llave vs distinta-llave y una calibración sugerida. Los thumbnails de 384 px de la app no sirven para calibrar; hacen falta fotos originales.
- Para recalcular similitudes entre referencias: leer `vector` de `key_reference_samples`/`profile_embeddings` como float32 LE y aplicar el comparador correspondiente (`ProfileComparator` de dientes o `DimpleComparator`), no un coseno plano para dientes.
- No inventar calibraciones sin datos: si no hay fotos reales suficientes, decirlo y pedir `.klbak` o fotos en `samples/puntos/`.
- Al informar de un problema, citar la línea `[Key...]` concreta o la métrica (p. ej. `top=0.531`, `bandFromLines=false`) y la toma (perfil/scan id) para que sea reproducible.
