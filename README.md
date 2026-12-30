> [!NOTE]
> Rama de desarrollo 20. Esta copia contiene únicamente el código de integración de MyNotch. El control de Glance requiere un componente firmado que no se distribuye aquí. Las instrucciones y descargas siguientes corresponden a [main](https://github.com/wesolailabs/MyNotch/tree/main).

<p align="center">
  <img src="docs/cover.jpg" width="100%" alt="MyNotch con los controles de reproducción en la parte superior de la pantalla">
</p>

<p align="center">
  <a href="https://github.com/wesolailabs/MyNotch/releases/latest"><img alt="Versión pública" src="https://img.shields.io/github/v/release/wesolailabs/MyNotch?color=147bea&label=MyNotch"></a>
  <img alt="macOS 14 o posterior" src="https://img.shields.io/badge/macOS-14%2B-222222">
  <img alt="Apple Silicon" src="https://img.shields.io/badge/Apple-Silicon-222222">
  <a href="LICENSE"><img alt="Licencia MIT" src="https://img.shields.io/badge/licencia-MIT-15816b"></a>
</p>

<p align="center">
  <strong><a href="https://github.com/wesolailabs/MyNotch/releases/download/v0.1.6-19/MyNotch-0.1.6-build19.dmg">Descargar para Mac · 3,6 MB</a></strong> ·
  <a href="https://mynotch.wesolai.com/">Web</a> ·
  <a href="https://github.com/wesolailabs/MyNotch/releases">Versiones</a> ·
  <a href="docs/English.md">English</a>
</p>

# MyNotch

Acerca el cursor al borde superior de la pantalla para controlar la música, consultar tu próxima reunión o recuperar una nota sin cambiar de ventana. En los Mac sin notch puedes usar una isla virtual.

| En la isla | Qué puedes hacer |
| --- | --- |
| Sonando | Cambia de canción, ajusta el volumen y elige la salida de audio. |
| Hoy | Consulta el calendario, abre enlaces de reuniones y configura alarmas. |
| Bandeja y envíos | Deja archivos a mano y compártelos con dispositivos cercanos. |
| Notas y portapapeles | Apunta una idea y recupera texto o imágenes que hayas copiado. |
| Dispositivos | Consulta el estado de la batería y los accesorios conectados. |

## Instalación

La descarga **0.1.6 (19)** requiere Apple Silicon y macOS Sonoma 14 o posterior. No necesitas una cuenta de MyNotch.

> [!IMPORTANT]
> La aplicación tiene firma de desarrollo y Apple no la ha notarizado. macOS puede impedir su apertura. Consulta la [guía de seguridad de Apple](https://support.apple.com/es-es/102445).

1. Descarga el [instalador DMG](https://github.com/wesolailabs/MyNotch/releases/download/v0.1.6-19/MyNotch-0.1.6-build19.dmg). Si vas a actualizar, cierra MyNotch y conserva tu copia anterior.
2. Abre el DMG y arrastra **MyNotch** a **Aplicaciones**.
3. Abre MyNotch y despliega la isla. El engranaje permite elegir el idioma y activar las funciones que quieras.

<details>
<summary>Comprobar el archivo descargado</summary>

Descarga también la [suma SHA-256](https://github.com/wesolailabs/MyNotch/releases/download/v0.1.6-19/MyNotch-0.1.6-build19.dmg.sha256) en la misma carpeta. En Terminal, ejecuta

```sh
cd ~/Downloads
shasum -a 256 -c MyNotch-0.1.6-build19.dmg.sha256
```

El resultado esperado es `MyNotch-0.1.6-build19.dmg: OK`.

</details>

## Privacidad y permisos

MyNotch puede solicitar permisos para Calendario, Bluetooth, red local o automatización según las funciones que uses. El historial del portapapeles puede contener información sensible. Revisa los ajustes antes de activarlo. [Política de privacidad](https://mynotch.wesolai.com/privacidad.html).

### Face Unlock, powered by Glance

La descarga pública permite abrir y cerrar [Glance](https://github.com/jonnyoo/glance) como aplicación independiente. Glance es opcional, requiere macOS 15 o posterior y gestiona el reconocimiento y el desbloqueo. Ni Glance ni sus modelos se distribuyen en este DMG. Los perfiles antiguos de MyNotch Face no se transfieren. Si quieres eliminarlos, hazlo en la versión anterior antes de actualizar.

> Esta función utiliza Glance y la cámara de tu Mac. No es Face ID de Apple ni ofrece el mismo nivel de seguridad. No recomendamos utilizarla en ordenadores compartidos ni en entornos donde otras personas puedan acceder al dispositivo.

## Compilar desde el código fuente

Usa un Mac con Apple Silicon, Xcode con las herramientas de línea de comandos y CMake. El adaptador multimedia se obtiene como submódulo. Para incluirlo, clona el repositorio de esta forma

```sh
git clone --recurse-submodules https://github.com/wesolailabs/MyNotch.git
cd MyNotch
zsh scripts/build.sh
zsh scripts/test.sh IslandTests
```

La compilación local genera `build/MyNotch.app` y `MyNotch.dmg` con firma ad hoc por defecto. El instalador publicado tiene una firma de desarrollo distinta.

## Comunidad y licencias

Consulta la [guía de contribución](CONTRIBUTING.md) para proponer cambios o informar de errores. Si has encontrado una vulnerabilidad, sigue la [política de seguridad](SECURITY.md).

MyNotch deriva de [Veylit](https://github.com/code-savan/veylit) y conserva su [licencia MIT](LICENSE). Incluye [MediaRemote Adapter](https://github.com/ungive/mediaremote-adapter) bajo BSD-3-Clause y utiliza código de referencia de [SkyLightWindow](third_party/skylight-reference/LICENSE). El código de Glance es de Jonathan Zhou y tiene [licencia MIT](https://github.com/jonnyoo/glance/blob/v1.3.0/LICENSE). Los [modelos de InsightFace](https://www.insightface.ai/solutions/face-recognition-licensing) tienen condiciones independientes.

## Desarrollo

La rama [development/20](https://github.com/wesolailabs/MyNotch/tree/development/20) contiene el código de la integración local de Glance. No incluye el componente de terceros ni sus pesos. Para descargar la aplicación lista para instalar usa la [versión pública](https://github.com/wesolailabs/MyNotch/releases/latest).
