# CLAUDE.md

Este archivo orienta a Claude Code (claude.ai/code) cuando trabaja con el código de este repositorio.

"El barco atascado": juego incremental en primera persona (Godot 4.8, GDScript, renderizador GL Compatibility). El jugador desencalla un carguero a base de tirones. Es un prototipo del tramo 0–10 m. Los textos del juego y los comentarios van en español; los identificadores, en inglés.

## Memoria
- Al empezar, lee `MEMORY.md` para conocer el estado del proyecto y las decisiones
tomadas.
- Al terminar una tarea, actualízalo: estado actual, decisiones importantes (con su
porqué) y errores a evitar.
- Mantenlo breve (máximo ~50 líneas): resume o elimina lo que ya no aporte.
- Si algo se convierte en una regla permanente, propón moverlo a `CLAUDE.md` en lugar de
dejarlo en la memoria./
- No guardes nunca datos sensibles (claves, tokens, datos personales).

## Comandos

```bash
godot --path .                                # jugar
godot --headless --path . -s tests/test.gd      # pruebas de las reglas (sale con 1 si algo falla)
godot --headless --path . -s tests/test_main.gd # juega un ciclo completo con entradas simuladas (unos 20 s)
godot --path . -s /ruta/a/script.gd           # ejecutar un script SceneTree contra el proyecto
```

Las pruebas son scripts sin framework: no se puede lanzar una suelta. Pasa las dos después de cualquier cambio. `test_main.gd` encuentra los objetos por el tamaño de su colisión, así que si cambias un tamaño, actualiza sus constantes. Para revisar el aspecto, usa un script `extends SceneTree` temporal, fuera del repositorio, que cambie las rutas de guardado, instancie `main.tscn` y guarde capturas (necesita pantalla, sin `--headless`).

## Regla de diseño: nada avanza solo

Con el juego quieto, la distancia, el dinero y las piezas no cambian, ni con todo mejorado. El usuario descartó un prototipo anterior porque el número subía sin parar. `GameState.tick()` solo mueve la marea; no añadas ahí ingresos ni avance. Las máquinas futuras deben detenerse y pedir trabajo al jugador. La primera prueba de `test.gd` protege esta regla.

## Arquitectura: modelo y vista, por componentes

Decisión del usuario (29-12-2026). Se eligió para poder probar las reglas sin gráficos, guardar la partida desde un solo sitio y añadir máquinas sin tocar lo demás. Se descartaron MVC estricto, ECS y los eventos o singletons globales por ser demasiado para este tamaño. No los introduzcas sin consultarlo.

- **Modelo, `model/game_state.gd`**: todas las reglas y todo lo que habrá que guardar, incluidos los contenedores y objetos del suelo (`loose`) y el de la mano (`held_item`). No conoce nodos ni vistas.
- **Guardado, `model/save_file.gd`**: escribe y lee la partida (`user://partida.save`). `model/settings.gd` guarda aparte sensibilidad y volumen.
- **Vistas, `view/`**: muestran el modelo y le piden cambios con sus funciones; no contienen reglas ni economía.
  - `ship.gd`: casco, arena y argollas.
  - `camp.gd`: postes, cables, palanca y puestos.
  - `loot.gd`: contenedores y objetos, en el suelo y en la mano.
  - `player.gd`: movimiento, cámara, pala, cable en la mano y tensión de la palanca.
  - `hud.gd`: interfaz, mensajes y formato de números.
  - `effects.gd`: sonidos y polvo.
  - `title_screen.gd`: pantalla principal, con continuar, partida nueva, ajustes y salir. El juego está en pausa detrás.
  - `pause_menu.gd`: pausa con Esc, ajustes, volver a la pantalla principal y salir.
  - `settings_panel.gd`: sensibilidad y volumen, compartido por las dos anteriores.
- **Coordinador, `main.gd`** (en la raíz, con `main.tscn`): crea el modelo, las vistas y el escenario, y responde a la señal `tugged` de `camp.gd`.
- **Apoyo, `support/`**: `build.gd` (mallas y colisiones), `interactable.gd` y `ui.gd` (textos y botones de los menús).

Cada vista recibe en `_init()` lo que necesita. Los scripts se cargan con `preload`, sin `class_name`; evita que dos se carguen mutuamente. `main.tscn` es un nodo vacío y todo se genera por código, sin recursos importados. Cuando haya arte propio, cada vista puede pasar a ser una escena sin tocar el modelo.

Las dependencias van en un solo sentido: `main.gd` → `view/` → `model/` y `support/`. Nada de `model/` ni de `support/` carga archivos de `view/`.

### Dónde va cada archivo nuevo

Cada carpeta es una capa. Antes de crear un archivo, elige su carpeta con esta tabla:

| Si el archivo… | Va en |
|---|---|
| Decide qué pasa: reglas, precios, fuerza, marea o datos que se guardan | `model/` |
| Muestra algo, suena o recibe lo que hace el jugador | `view/` |
| Es una función o clase base que comparten varias vistas | `support/` |
| Comprueba que algo funciona | `tests/` |
| Es un modelo 3D, imagen, sonido o fuente | `assets/` (créala con el primer recurso) |

- En la raíz solo van `project.godot`, `main.tscn`, `main.gd`, la documentación y la configuración. No dejes ahí otros scripts.
- Si un archivo mezcla reglas y aspecto, divídelo. Por ejemplo, la excavadora: cuánto cava y cuándo se llena la tolva, en `model/`; su aspecto y manejo, en `view/excavator.gd`.
- No crees otras carpetas ni carpetas vacías sin necesidad. Si añades una, inclúyela en esta tabla.

### Ciclo de un tirón

`avance en cm = fuerza × tensión × arena quitada × marea × equilibrio` (`expected_cm`). Al ser un producto, mejorar un solo factor sirve de poco.

`tug()` resuelve el tirón y reinicia la preparación: vuelve toda la arena y se sueltan los cables. Si la tensión supera lo que aguanta un cable, este se suelta y no hay avance ni se pierde la arena cavada. Los contenedores dependen de la calidad de la preparación, no de la fuerza, para que no compense dar tirones flojos seguidos.

Las simulaciones de `test.gd` exigen que llegar a 10 m cueste entre 15 y 35 tirones. Si cambias costes, valores o crecimiento, mira las cifras que imprimen.

### Guardado

Se guarda cada 10 s, al salir o volver a la pantalla principal desde la pausa y al cerrar la ventana. Un dato nuevo que deba conservarse se añade a `SAVED` en `game_state.gd`; si cambia el formato, sube `SAVE_VERSION` y convierte las partidas viejas en `from_dict()`, porque hoy rechaza cualquier otra versión. Una partida ilegible se aparta como `.danada`.

Todo script que abra `main.tscn` debe cambiar antes `SaveFile.path` y `Settings.path`, como hace `test_main.gd`: si no, sobrescribe la partida del jugador. El juego abre en la pantalla principal y en pausa: para jugar, llama a `_play()` o pulsa uno de sus botones.

### Interacción

Cada objeto usable es un `Interactable`. Quien lo crea le asigna `prompt` (texto de ayuda), `interact` (tecla E) y `use_tool` (clic con la pala). `player.gd` usa el que apunta el `RayCast3D` de la cámara, así que añadir un objeto no obliga a tocar al jugador ni la interfaz.

Las claves de `ITEMS` y `UPGRADES` (`"sofa"`, `"winch_l"`) son identificadores que van en la partida guardada: no las renombres.

### Coordenadas

El barco avanza hacia +Z. La punta de la proa está en `z = distance / 100` (1 unidad = 1 m). Los montones de arena y las argollas son hijos de `ship.gd` y se mueven con él; los postes, la palanca y los puestos son fijos. Lado 0 = izquierdo = −X, mirando al barco. Los puestos miran al revés, así que su orden en X está invertido.
