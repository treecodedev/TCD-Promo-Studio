# CLAUDE.md

Estudio de videos promocionales de las apps de TreeCode. Toda la interacción y la documentación en **español de México**.

- Cómo funciona, tipos de escena y cómo agregar una app o una referencia: `README.md`.
- Motor en `motor/promo/` (Swift Package, sin dependencias externas): `swift run -c release promo apps/<app>/guiones/<guion>.json [--formato vertical|horizontal|ambos]`.
- Revisar un render o una referencia: `swift herramientas/hoja.swift <video> <salida.jpg> [cuadros por segundo]` y mirar la hoja, no el video.
- Grabar tomas: solo en emulador (`ANDROID_SERIAL=emulator-*`), nunca en un teléfono conectado; solo datos ficticios (en Kensho, el build mock).
- Escena nueva: un `case` en `dibujar` (`Escenas.swift`), sus campos opcionales en `Escena` (`Modelo.swift`), sus sonidos en `efectos` (`Audio.swift`), la fila en la tabla de tipos del README y que funcione en vertical y horizontal.
- Fuera de Git: `apps/*/tomas/`, `apps/*/musica/`, `inspiracion/**/*.mp4`, `salidas/`.
- Commit solo cuando se pida; mensajes `<tipo>(<ámbito>): <descripción en imperativo>`.
