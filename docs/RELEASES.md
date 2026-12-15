# Cómo publicar una versión

Bakuto se distribuye **solo por GitHub Releases** como un APK firmado.
Cada vez que se sube una etiqueta `vX.Y.Z`, GitHub Actions compila el APK y crea la release.

## Paso único: crear la clave de firma

Todas las versiones deben ir firmadas con **la misma clave**. Si cambia, Android
no deja instalar la actualización encima y el jugador pierde su partida guardada.
**Guarda el archivo `.jks` y sus contraseñas en un lugar seguro y nunca los subas al repo.**

1. Crea la clave (necesitas Java; viene con Android Studio):

   ```bash
   keytool -genkey -v -keystore bakuto-release.jks \
     -keyalg RSA -keysize 2048 -validity 10000 -alias bakuto
   ```

2. Conviértela a base64:

   ```bash
   base64 -w 0 bakuto-release.jks > keystore.txt   # Linux
   base64 -i bakuto-release.jks -o keystore.txt    # macOS
   ```

   En Windows (PowerShell):

   ```powershell
   [Convert]::ToBase64String([IO.File]::ReadAllBytes("bakuto-release.jks")) > keystore.txt
   ```

3. En GitHub: **Settings → Secrets and variables → Actions → New repository secret**, y crea:

   | Secret | Valor |
   |---|---|
   | `ANDROID_KEYSTORE_BASE64` | El contenido de `keystore.txt` |
   | `ANDROID_KEYSTORE_PASSWORD` | La contraseña del almacén |
   | `ANDROID_KEY_ALIAS` | `bakuto` |
   | `ANDROID_KEY_PASSWORD` | La misma contraseña (con Java moderno la clave y el almacén comparten contraseña) |

4. Borra `keystore.txt`.

## Publicar una versión

**Desde la web (lo más fácil):** pestaña **Actions** → **Release** → **Run workflow** →
escribe la versión (por ejemplo `0.2.0`) → **Run workflow**.

**Desde la terminal:** crea y sube la etiqueta:

   ```bash
   git tag v0.2.0
   git push origin v0.2.0
   ```

En unos minutos aparece la release en la pestaña **Releases**, con `bakuto-v0.2.0.apk`.

## Instalar en el móvil

1. Desde el móvil, abre la release en GitHub y descarga el `.apk`.
2. Ábrelo. Android pedirá permitir **instalar apps de origen desconocido** para el navegador o el gestor de archivos: acéptalo solo para esa app.
3. Para actualizar, instala el APK nuevo encima: el saldo y los ajustes se conservan.
