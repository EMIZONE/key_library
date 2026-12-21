# Guía para una IA en Mac: compilar Key Library para iOS e instalarla en el iPhone 13 Pro

Este archivo está escrito para que otra IA (OpenCode o similar) lo lea al empezar a trabajar en una Mac. Léelo entero antes de tocar nada y sigue también las reglas de `AGENTS.md` en la raíz del repositorio.

## 1. Objetivo

Compilar la app Flutter **Key Library** para iOS y ejecutarla en el **iPhone 13 Pro** del usuario, conectado por cable USB. La app es 100 % offline; no hay backend ni red.

- Repositorio privado: `https://github.com/EMIZONE/key_library` (rama `main`).
- Bundle ID actual de iOS: `com.keylibrary.offlineKeyIdentifier`.
- Nombre visible: `Key Library`.
- Versión actual: mirar `pubspec.yaml` (en el momento de escribir esto, `0.30.0+38`; en Windows puede haber avanzado más).
- El proyecto iOS ya existe en `ios/` y usa **Swift Package Manager** (no hay Podfile que editar).
- `ios/Runner/Info.plist` ya tiene `NSCameraUsageDescription`, `NSFaceIDUsageDescription` y `CFBundleDisplayName = Key Library`.

## 2. Entorno necesario en la Mac

1. macOS actualizado y **Xcode** instalado desde la App Store. Ábrelo una vez, acepta la licencia y deja que termine de instalar la plataforma de iOS. Si hace falta:
   ```bash
   sudo xcodebuild -runFirstLaunch
   xcodebuild -version
   ```
2. **Flutter** (la app usa Flutter 3.50.3 / Dart 3.14.3; `pubspec.yaml` exige Flutter >= 3.47.0 y Dart >= 3.12.0):
   ```bash
   flutter --version
   flutter doctor -v
   ```
   Si falta Flutter, instálalo (por ejemplo con Homebrew o clonando el canal stable) y añade `flutter/bin` al PATH. Resuelve cualquier problema de Xcode o CocoaPods que indique `flutter doctor`.
3. **Git** y acceso al repo privado. El usuario debe iniciar sesión con `gh auth login` o configurar una clave SSH; pídele que lo haga él/ella en la terminal si no hay sesión. No pidas ni guardes tokens en archivos.
4. **iPhone 13 Pro** conectado por USB, desbloqueado y con el ordenador marcado como confiable. En el iPhone activa **Ajustes → Privacidad y seguridad → Modo desarrollador** y reinícialo si lo pide.
5. Una cuenta de **Apple ID** añadida en Xcode: **Xcode → Settings → Accounts → +**. Con cuenta gratuita la app se firma y funciona en el dispositivo, pero caduca a los 7 días y hay límite de 3 apps; no sirve para TestFlight/App Store. Para eso hace falta Apple Developer Program de pago.

## 3. Pasos

### 3.1 Clonar y preparar

```bash
git clone https://github.com/EMIZONE/key_library.git
cd key_library
git pull origin main
flutter pub get
```

Lee `AGENTS.md` y `docs/PUBLISHING.md` para contexto. No ejecutes `tool/release.ps1` en la Mac: es PowerShell para Windows.

### 3.2 Abrir y firmar con Xcode

```bash
open ios/Runner.xcworkspace
```

En Xcode:

1. Selecciona el proyecto **Runner** (arriba a la izquierda) y el target **Runner**.
2. Ve a **Signing & Capabilities**.
3. Marca **Automatically manage signing**.
4. En **Team**, elige el equipo personal del Apple ID del usuario (si no aparece, añade la cuenta en Settings → Accounts y vuelve a abrir).
5. Si Xcode muestra un error de que el bundle identifier no está disponible o no puede registrarse, cámbialo por uno único, por ejemplo `com.emizone.keylibrary`. Cámbialo solo en iOS; **no toques** el `applicationId` de Android. Mantén el mismo valor en Runner y en RunnerTests.
6. Comprueba que el destino de ejecución es el iPhone 13 Pro (o usa “Any iOS Device” solo para Archive).
7. Pulsa **Run** (botón ▶) la primera vez permite que Xcode cree el perfil de aprovisionamiento y firme. Si pide desbloquear el iPhone o confiar en el ordenador, pide al usuario que lo haga.

Alternativa por línea de comandos, después de que el usuario haya añadido su cuenta en Xcode y si la firma automática ya está configurada en el proyecto:

```bash
flutter devices
flutter run --release -d <ID_DEL_IPHONE>
```

Si `--release` falla por firma con cuenta gratuita, prueba `flutter run -d <ID_DEL_IPHONE>` o ejecuta desde Xcode y documenta lo que ocurrió. En iOS físico el modo debug necesita la sesión de Flutter/Xcode; para uso normal preferir Release o “Run” desde Xcode.

La primera vez que se abre la app en el iPhone hay que confiar en el desarrollador: **Ajustes → General → VPN y Gestión de dispositivos → Apple Development: <tu Apple ID> → Confiar**.

### 3.3 (Opcional) Compilar un .ipa

Con cuenta de desarrollador de pago y perfil de distribución:

```bash
flutter build ipa --release
```

El resultado queda en `build/ios/ipa/` y se sube con Xcode Organizer o Transporter / TestFlight. Con cuenta gratuita no hay IPA de distribución: usa `flutter run` / Xcode directamente sobre el iPhone.

## 4. Verificación en el iPhone (importante)

Reporta al usuario qué funciona y qué no, con logs si algo falla. Comprueba al menos:

- Arranque de la app y textos en español.
- Permiso de cámara y vista previa en Identificar (llaves de dientes).
- Captura e identificación con una llave real; ventana de resultados y porcentajes.
- Inscripción (2–5 fotos, “Deshacer”, “Continuar”, guardar llave) y catálogo (secciones por llavero, búsqueda, renombrar, color, eliminar con Deshacer).
- Historial de escaneos recientes y detalle.
- Ajustes: tema, idioma, PIN de 6 dígitos, Face ID (necesita `NSFaceIDUsageDescription`, ya incluido), exportar/importar copia `.klbak`.
- Pestaña/ajuste oculto de puntos si está activado (es Beta; no es bloqueante para iOS).
- Animaciones y opción de Accesibilidad “Reducir movimiento” del iPhone.
- Rendimiento/temperatura en captura.

Áreas con más riesgo de fallo en iOS (revísalas primero si algo se rompe):

- `file_picker` para exportar/importar `.klbak` (botones de Ajustes → Copia de seguridad). Captura el error exacto si falla.
- `local_auth` / Face ID y `flutter_secure_storage` (Keychain) con el PIN.
- `camera` en dispositivo real (resolución y orientación de vista previa).
- `sqlite3`/`sqflite` y `path_provider` con native assets en iOS.

## 5. Si falla la compilación o la firma

Recopila y entrega al usuario: `flutter doctor -v`, `xcodebuild -version`, `flutter run -v` (o el error de Xcode), modelo de Mac (Intel/Apple Silicon) y versión de iOS del iPhone. Pide al usuario capturas de la pantalla de Xcode o del iPhone si hace falta.

Errores típicos:

- “Signing for Runner requires a development team”: falta elegir Team en Signing & Capabilities.
- “The bundle identifier cannot be registered”: cambia el bundle ID de iOS por uno único.
- “Unable to install … device is locked / untrusted”: desbloquea el iPhone, acepta el diálogo de confianza en el iPhone y en el Mac.
- La app se cierra a los 7 días con Apple ID gratuito: es lo esperado; hay que reinstalar desde Xcode/`flutter run`.
- No aparece la plataforma iOS en Xcode: ejecuta `xcodebuild -downloadPlatform iOS` o usa Xcode → Settings → Components.
- `flutter doctor` se queja de CocoaPods: instala CocoaPods (`brew install cocoapods`); aunque el proyecto usa Swift Package Manager, algunos plugins pueden pedirlo.

## 6. Reglas del repositorio (obligatorias)

- No cambies la lógica de reconocimiento (dientes/puntos) para “hacer que compile” sin permiso: la app Android está calibrada y los pipelines tienen versión.
- Mantén `flutter analyze` sin avisos y `flutter test` en verde antes de subir cambios.
- **Todo cambio se sube a GitHub al terminar**: commit en `main` con un mensaje que resuma el cambio y `git push origin main`. Antes de terminar comprueba `git status` limpio y que `main` coincide con `origin/main`. (Ver `AGENTS.md`, sección “Subir cambios a GitHub (obligatorio)”.)
- No subas `build/`, `DerivedData/`, `.dart_tool/`, fotos de `samples/`, certificados, perfiles de aprovisionamiento, `*.p12`, `*.mobileprovision` ni claves. No peques secretos en el repo.
- Si el usuario solo quiere probar en el iPhone, no hace falta subir versión ni tag; si el usuario pide un release, actualiza versión en `pubspec.yaml` y `lib/app/app_version.dart` de forma coherente y crea el tag `vX.Y.Z` como se describe en `docs/PUBLISHING.md` (pero sin ejecutar el script PowerShell).
- Si añades dependencias o plugins iOS, documenta el cambio y prueba de nuevo en el dispositivo.
- Comenta al usuario en español, de forma breve, qué archivos tocaste, qué funcionó en el iPhone y qué queda pendiente/falló.
