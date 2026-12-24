# Instalación

## Android (ARM64)
1. Copia `builds/MiBarrio.apk` al teléfono (cable, tarjeta o tu nube privada).
2. Ábrelo desde el gestor de archivos y permite «instalar aplicaciones desconocidas» para esa aplicación.
3. HyperOS puede analizarlo o avisar de que no viene de una tienda: es normal en un APK propio.
4. Para actualizar, instala el nuevo encima. No desinstales: perderías las partidas.

No necesita Internet, cuenta ni ADB.

## Windows
Ejecuta `builds/windows/MiBarrio.exe`.

## Clave de firma: haz una copia
`signing/mibarrio.keystore` y `signing/clave.properties` no están en Git. Sin ellos no se podrá actualizar la aplicación instalada. Guarda copia de ambos en un lugar privado.
