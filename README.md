# TCD Promo Studio

Videos promocionales de las apps y juegos de TreeCode: referencias de inspiración, tomas grabadas de cada app y un motor que las une en un video vertical (TikTok, Reels, Shorts) u horizontal (YouTube, ficha de Play Store) a partir de un guion JSON.

Requisitos: macOS con Xcode o las Command Line Tools (Swift 5.9+). Para grabar tomas de Android: Android SDK y un emulador.

## Inicio rápido

```bash
# 1. Grabar las tomas de la app en el emulador (una vez, o cuando cambie la app)
apps/kensho/grabar.sh

# 2. Armar el video
swift run -c release promo apps/kensho/guiones/promo-29s.json                     # formato del guion
swift run -c release promo apps/kensho/guiones/promo-29s.json --formato ambos     # vertical y horizontal

# 3. Revisarlo sin abrirlo entero: una hoja con 2 cuadros por segundo
swift herramientas/hoja.swift salidas/kensho/promo-29s-vertical.mp4 /tmp/hoja.jpg 2
```

El video queda en `salidas/<app>/<guion>-<formato>.mp4`: 1080 × 1920 o 1920 × 1080, 30 fps, H.264, **sin audio** (la música se agrega al publicar en TikTok o en CapCut).

## Estructura

```
motor/promo/          el renderizador (Swift): guion + marca + tomas → video
herramientas/
  android.sh          funciones para grabar tomas en el emulador (modo demo, toques, uiautomator, screenrecord)
  hoja.swift          hoja de contactos de un video
inspiracion/
  catalogo.md         análisis de cada referencia y patrones que se repiten
  apps/ juegos/       videos de referencia (fuera de Git)
  hojas/              hojas de contactos de las referencias (en Git)
apps/<app>/
  marca.json          nombre, eslogan, colores, fuente, ícono y texto de la tienda
  marca/              ícono y fuente
  grabar.sh           cómo instalar la app y grabar sus tomas
  guiones/*.json      un archivo por video
  tomas/              grabaciones (fuera de Git; se regeneran con grabar.sh)
salidas/              videos terminados (fuera de Git)
```

## Guion

```json
{ "formato": "vertical", "escenas": [
  { "tipo": "cifra", "dura": 2, "valor": 420, "prefijo": "$", "texto": "sin cobrar." },
  { "tipo": "telefono", "dura": 4, "toma": "02-pase-de-lista.mp4", "desde": 1.0, "velocidad": 1.4,
    "zoom": [1, 1.06], "titulo": ["Pasa lista", "*en segundos.*"] },
  { "tipo": "cierre", "dura": 4 } ] }
```

En cualquier texto, lo que va entre asteriscos (`*en segundos.*`) sale en el color primario de la marca.

### Tipos de escena

| Tipo | Qué hace | Campos |
|---|---|---|
| `cifra` | Una cifra grande que cuenta desde 0 y un texto debajo | `valor`, `prefijo`, `sufijo`, `texto` |
| `texto` | Texto grande al centro; una línea toda entre asteriscos entra con rebote | `lineas` |
| `telefono` | Una toma dentro de un teléfono con su titular | `toma` (.mp4/.png), `desde` (segundo de la toma), `velocidad`, `movimiento` (`fijo`, `subir`, `deslizar`), `angulo`, `zoom` ([inicio, fin]), `pivote` (0–1: altura de la pantalla que queda fija al hacer zoom), `titulo` |
| `tarjetas` | Tarjetas a pantalla completa, una tras otra, con su cifra contando | `items`: `valor`, `prefijo`, `sufijo`, `etiqueta`, `estilo` (`primario`, `oscuro`, `claro`) |
| `dosTelefonos` | Dos teléfonos que entran desde los lados | `izquierda`, `derecha`, `titulo` |
| `cierre` | Ícono, nombre, eslogan y botón de la tienda, todo desde `marca.json` | — |

Todas llevan `tipo` y `dura` (segundos). En vertical el texto queda fuera del 15 % de arriba y del 20 % de abajo, donde TikTok pone sus botones; en horizontal el titular va a la izquierda y el teléfono a la derecha.

## Agregar una app

1. Crea `apps/<app>/` con `marca.json` (copia el de Kensho) y su carpeta `marca/` con el ícono (PNG cuadrado) y, si quieres, la fuente (`.ttf`; sin ella se usa la del sistema).
2. Escribe `apps/<app>/grabar.sh` con `source ../../herramientas/android.sh`: instala la app con datos de demostración, inicia sesión y graba cada toma con `grabar_inicio` / `grabar_fin <nombre>` y `captura <nombre>`. Calcula las coordenadas con `ui_centro` **antes** de `grabar_inicio` para que no haya pausas en la toma. Usa datos ficticios: nunca datos reales de usuarios.
3. Escribe un guion en `apps/<app>/guiones/` y ajusta los `desde` mirando la hoja de contactos de cada toma.

Las tomas se graban solo en emulador: `android.sh` se niega si `ANDROID_SERIAL` no es `emulator-*`.

## Agregar una referencia

1. Guarda el video en `inspiracion/apps/` o `inspiracion/juegos/` con un nombre descriptivo.
2. `swift herramientas/hoja.swift inspiracion/apps/<video>.mp4 inspiracion/hojas/<video>.jpg`
3. Agrega su fila en `inspiracion/catalogo.md`.

## Qué va en Git

En Git: motor, herramientas, marcas, guiones, scripts de grabación, catálogo y hojas de contactos. Fuera de Git (`.gitignore`): tomas, videos de referencia y videos terminados, porque pesan mucho y se regeneran o se guardan en una carpeta sincronizada (Drive o iCloud). Si algún día conviene versionarlos, usar Git LFS.
