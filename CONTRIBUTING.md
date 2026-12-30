# Contribuir a MyNotch

Para reproducir el entorno local, sigue los [pasos de compilación](README.md#compilar-desde-el-código-fuente). Para obtener ayuda puedes escribir en español o en inglés.

## Informar de un problema

Busca primero en [Issues](https://github.com/wesolailabs/MyNotch/issues). Incluye la compilación, la versión de macOS, el chip y los pasos mínimos para reproducirlo. Oculta nombres, notas, reuniones, rutas personales y contenido del portapapeles. Para un problema de seguridad utiliza el [canal privado](SECURITY.md).

## Proponer un cambio

1. Crea una rama desde `main` y mantén el cambio centrado en un problema.
2. Actualiza las traducciones en `assets/es.lproj` y `assets/en.lproj` si cambia la interfaz.
3. Ejecuta `zsh scripts/build.sh` y las pruebas relacionadas, por ejemplo `zsh scripts/test.sh IslandTests NotesTests`.
4. Explica el comportamiento anterior y el nuevo. Indica qué has probado y adjunta capturas con datos de ejemplo si hay cambios visuales.

No incluyas certificados, credenciales, perfiles, archivos compilados ni modelos de terceros sin derechos de distribución.
