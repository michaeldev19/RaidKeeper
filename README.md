# RaidRules (inicial)

Addon mínimo para WoW 3.3.5a (Interface 30300).

Qué hace:
- Aparece en Interface → AddOns como "RaidRules".
- Dentro de esa pantalla hay un botón "Abrir RaidRules" que abre la ventana principal del addon.
- También puedes abrir/ocultar la ventana con el comando: `/rules`.

Requisitos:
- Ace3 r969 (necesario para usar AceAddon-3.0 y AceConsole-3.0). Debes tener Ace3 r969 instalado en la carpeta `AddOns` o incrustarlo dentro de `RaidRules/Libs/` si prefieres distribuirlo junto al addon.

Instalación:
1. Crea la carpeta `AddOns/RaidRules/`.
2. Copia `RaidRules.toc`, `RaidRules.lua` (y si lo prefieres, incrusta Ace3 r969).
3. Inicia el juego y en la pantalla de personajes activa el addon.

Notas:
- Este es un esqueleto inicial. La ventana principal está lista para que la amplíes con controles, listas, o integración con AceGUI si lo deseas.
- Si no detecta Ace3 el addon caerá en un modo básico con slash command nativo como fallback, pero es recomendable instalar la versión requerida.

Autor: michaeldev19