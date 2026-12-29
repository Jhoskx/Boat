# CLAUDE.md

Este archivo orienta a Claude Code (claude.ai/code) cuando trabaja con el código de este repositorio.

"El barco atascado": juego incremental en primera persona (Godot 4.8, GDScript, renderizador GL Compatibility). El jugador desencalla un carguero a base de tirones. Es un prototipo del tramo 0–10 m. Los textos del juego y los comentarios van en español; los identificadores, en inglés.

## Comandos

```bash
godot --path .                                # jugar
godot --headless --path . -s test.gd          # pruebas (sale con 1 si algo falla)
godot --path . -s /ruta/a/script.gd           # ejecutar un script SceneTree contra el proyecto
```

`test.gd` es un único script sin framework: no se puede lanzar una prueba suelta. Solo cubre `game_state.gd`. Para comprobar `main.gd`, usa un script `extends SceneTree` temporal, fuera del repositorio, que instancie `main.tscn`, simule entradas con `Input.parse_input_event` y guarde capturas (necesita pantalla, sin `--headless`).

## Regla de diseño: nada avanza solo

Con el juego quieto, la distancia, el dinero y las piezas no cambian, ni con todo mejorado. El usuario descartó un prototipo anterior porque el número subía sin parar. `GameState.tick()` solo mueve la marea; no añadas ahí ingresos ni avance. Las máquinas futuras deben detenerse y pedir trabajo al jugador. La primera prueba de `test.gd` protege esta regla.

## Arquitectura

- **`game_state.gd`**: todas las reglas y la economía, sin nodos ni nada visual, para poder simular partidas. `main.gd` y `test.gd` lo cargan con `preload`.
- **`main.gd`**: todo lo demás. `main.tscn` es un nodo vacío con este script: el mundo, el barco, los puestos, la interfaz y los sonidos se generan por código en `_ready()`. No hay recursos importados.

### Ciclo de un tirón

`avance en cm = fuerza × tensión × arena quitada × marea × equilibrio` (`expected_cm`). Al ser un producto, mejorar un solo factor sirve de poco.

`tug()` resuelve el tirón y reinicia la preparación: vuelve toda la arena y se sueltan los cables. Si la tensión supera lo que aguanta un cable, este se suelta y no hay avance ni se pierde la arena cavada. Los contenedores dependen de la calidad de la preparación, no de la fuerza, para que no compense dar tirones flojos seguidos.

Las simulaciones de `test.gd` exigen que llegar a 10 m cueste entre 15 y 35 tirones. Si cambias costes, valores o crecimiento, mira las cifras que imprimen.

### Interacción

Cada objeto usable es un `StaticBody3D` creado con `_body()`, con metadatos `kind` e `i`. `_target()` lee lo que apunta el `RayCast3D` de la cámara. Un tipo nuevo de objeto se añade en `_interact()` (tecla E) o `_use_tool()` (clic), y en `_prompt_text()`.

### Coordenadas

El barco avanza hacia +Z. La punta de la proa está en `z = distance / 100` (1 unidad = 1 m). Los montones de arena y las argollas son hijos de `ship` y se mueven con él; los postes, la palanca y los puestos son fijos. Lado 0 = izquierdo = −X, mirando al barco. Los puestos miran al revés, así que su orden en X está invertido.
