# Firma de la aplicación y actualizaciones sin perder datos

## Cómo funciona

Android conserva los datos de una app (base de datos y fotografías del
armario) al instalar una actualización **solo si**:

1. El APK nuevo tiene el **mismo nombre de paquete** (`es.tevisto.tevisto`), y
2. Está firmado con la **misma clave** que la versión instalada.

Por eso el proyecto usa una **keystore propia** para firmar las versiones de
publicación. Todos los APK que compiles (desde este u otro ordenador) se
firmarán con la misma clave y se instalarán encima conservando todo.

## Archivos de la clave (CONFIDENCIALES — no están en Git)

| Archivo | Contenido |
|---|---|
| `android/key/tevisto-release.jks` | La keystore (la clave de firma en sí) |
| `android/key.properties` | Alias y contraseñas que usa Gradle |

Estos dos archivos están excluidos del repositorio por seguridad.

**Haz una copia de seguridad de la carpeta `android\key\` completa**
(USB, disco externo o nube privada). Si la pierdes, no podrás publicar
actualizaciones de la app ya instalada: Android rechazaría cualquier APK
firmado con otra clave.

## Compilar una actualización desde otro ordenador

1. Instala Flutter y el SDK de Android en ese ordenador (`flutter doctor`).
2. Clona el repositorio: `git clone https://github.com/RAMIROMATET/armario-inteligente.git`
3. `flutter pub get`
4. Copia la carpeta `android/key/` (la keystore y `key.properties`) desde tu
   copia de seguridad a la carpeta `android/` del proyecto clonado.
5. `flutter build apk --release`
6. Copia el APK al teléfono y ábrelo: se instala **encima** de la app actual
   conservando todos los datos.

> Nota: `key.properties` usa la ruta `../key/tevisto-release.jks`, así que la
> carpeta `key` debe quedar dentro de `android/`, junto a `app`.

## Importante (una sola vez)

Los primeros APK que instalaste se firmaron con la clave *debug* de este
ordenador, que es distinta en cada equipo. El **primer** APK firmado con la
keystore nueva **no puede instalarse encima** de ese (Android lo rechaza por
firma distinta): desinstala la app una vez e instala el nuevo. A partir de
ese momento, **todas** las actualizaciones futuras se instalan encima sin
perder nada.

Si ya tienes datos en el móvil que quieras conservar en ese cambio: dentro de
la app, **Ajustes → Copia de seguridad → Exportar copia**, guarda el ZIP
fuera del teléfono (o en Descargas), desinstala, instala el APK nuevo y
**Restaurar copia**.

## Parámetros técnicos

- Keystore: `android/key/tevisto-release.jks` (PKCS12, RSA 2048 bits)
- Alias: `tevisto`
- Validez: 10.950 días (30 años)
- Contraseñas: en `android/key.properties` (guárdalas también fuera del
  ordenador junto a la keystore)
