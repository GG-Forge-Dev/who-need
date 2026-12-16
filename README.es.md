# WhoNeed

[English](README.md)

Addon para WoW Forever (cliente 1.60, Interface 16001), hecho por [GG Forge](https://gg-forge.com/?ref=whoneed). En inglés, español y portugués.

Una barra fina bajo cada ventana de tirada del juego dice quién gana o quién ganó y con qué número; con un clic se abre la lista de todos los jugadores con su elección (Principal, Secundaria, Transfiguración, Codicia o Pasar), su número y su clase. Lee el historial de botín del propio juego y nunca toca sus ventanas de botín: no choca con addons de interfaz y nunca deja una zona donde no se pueda hacer clic ni girar la cámara.

## Uso
- `/whoneed` o el icono del minimapa: ajustes.
- `/whoneed move`: arrastrar el panel; otra vez para fijarlo (fijado, ignora el ratón).
- `/whoneed test`: una tirada de ejemplo, para ver y colocar el panel.
- `/whoneed reset`: el panel vuelve a su sitio.
- `/whoneed minimap`: muestra u oculta el icono del minimapa.
- `/whoneed debug`: escribe lo que dice el juego de cada tirada (para pruebas).

## Ligero
Unos 30 KB comprimido. Solo trabaja cuando el juego avisa de un cambio en una tirada: sin temporizadores en segundo plano, y el panel se crea con la primera tirada.

## Desarrollo
```
cd tools && npm ci && cd ..
node tools/check.js
node tools/test.js
```
Se publica subiendo un tag `vX.Y.Z` (ver `docs/publicar.md`).
