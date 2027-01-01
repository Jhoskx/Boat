# CLAUDE.md

Este archivo orienta a Claude Code (claude.ai/code) cuando trabaja con el código de este repositorio.

"El barco atascado": juego incremental en primera persona (Godot 4.8, GDScript, renderizador GL Compatibility). El jugador desentierra un carguero cubierto por mil millones de kilos de arena y le abre camino hasta el mar. Es un prototipo: las 4 etapas se juegan enteras, hasta el final; la idea completa está en `MEMORY.md`. Los textos del juego y los comentarios van en español; los identificadores, en inglés.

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
godot --headless --path . -s tests/test.gd -- 3 # solo la simulación número 3
godot --headless --path . -s tests/test.gd -- reglas # solo una parte: reglas, casco (reglas de la etapa 3), canal (reglas de la 4), etapa2, etapa3 o etapa4 (simulaciones)
godot --headless --path . -s tests/test_hull.gd # juega lo propio de la etapa 3 (unos 30 s)
godot --headless --path . -s tests/test_canal.gd # juega la etapa 4 y el final; con -- herramientas o -- final, solo una mitad (25 s cada una)
godot --headless --path . -s tests/test_main.gd # juega la etapa 1 y pasa a la 2 con entradas simuladas (unos 65 s)
godot --path . -s /ruta/a/script.gd           # ejecutar un script SceneTree contra el proyecto
```

Las pruebas son scripts sin framework: no se puede lanzar una suelta. Pasa las cuatro después de cualquier cambio; sus partes y las simulaciones 0 a 5 se pueden lanzar a la vez. `test_main.gd` encuentra los objetos por el tamaño de su colisión, así que si cambias un tamaño, actualiza sus constantes. Para revisar el aspecto, usa un script `extends SceneTree` temporal, fuera del repositorio, que cambie las rutas de guardado, instancie `main.tscn` y guarde capturas (necesita pantalla, sin `--headless`).

## Regla de diseño: la automatización se gana

Al principio nada avanza solo; la automatización se gana y gasta energía (decisión del usuario, 29-12-2026). Descartó un prototipo anterior porque el número subía sin parar desde el principio, con solo 3 mejoras, pero quiere que el final sea automático, como en casi todos los incrementales.

- **Etapa 1:** con el juego quieto, la arena quitada, el dinero, las piezas y la batería no cambian, y no empieza ningún evento del clima, ni con todo mejorado. La primera prueba de `test.gd` lo protege.
- **Después:** una máquina puede trabajar sola si el jugador la compró, tiene energía y se detiene cuando le falta algo (carga, sitio o reparación).
- `GameState.tick()` no debe dar ingresos ni avance que no vengan de una máquina así.

## Arquitectura: modelo y vista, por componentes

Decisión del usuario (29-12-2026). Se eligió para poder probar las reglas sin gráficos, guardar la partida desde un solo sitio y añadir máquinas sin tocar lo demás. Se descartaron MVC estricto, ECS y los eventos o singletons globales por ser demasiado para este tamaño. No los introduzcas sin consultarlo.

- **Modelo, `model/game_state.gd`**: todas las reglas y todo lo que habrá que guardar, incluidos los contenedores y objetos (`loose`), el de la mano (`held_item`) y la carretilla. No conoce nodos ni vistas.
- **Arena, `model/sand_field.gd`**: la arena en bloques 3D: cavar, avalanchas, derrumbes y pisadas.
- **Guardado, `model/save_file.gd`**: escribe y lee la partida (`user://partida.save`). `model/settings.gd` guarda aparte idioma, teclas, ratón, guía, volumen, música, pantalla completa y calidad gráfica.
- **Vistas, `view/`**: muestran el modelo y le piden cambios con sus funciones; no contienen reglas ni economía.
  - `ship.gd`: mástil, puente, cubierta, casco y proa, con sus adornos.
  - `sand.gd`: malla y colisión de la arena y del suelo, y cavar.
  - `barrow.gd`: carretilla.
  - `excavator.gd`: la excavadora: su modelo, el brazo y el motor.
  - `camp.gd`: el kiosko, donde se vende la arena y se abre la tienda, y el contenedor de reciclaje.
  - `shop.gd`: la tienda, con lo que se compra por categorías. El juego está en pausa mientras está abierta. Todo lo que se venda va aquí, en `CATEGORIES` y `ABOUT`: el usuario no quiere puestos físicos para comprar. Con `open(true)` es la ventana del contenedor de reciclaje, donde se vende.
  - `placed.gd`: lo que coloca el jugador: puntales, paneles, molinos, lámparas, vibradores y bombas de arena, y la silueta de dónde quedarán.
  - `conveyor.gd`: la cinta y su tolva.
  - `deck.gd`: escotillas y grúa de la cubierta.
  - `hull.gd`: compuertas, escaleras de las bodegas, motor del barco, tomas de las bombas y la chimenea por donde sale la arena.
  - `pumps.gd`: los pozos, los tubos de las bombas de arena y el dron.
  - `canal.gd`: el mar y el agua del canal, el chorro, las explosiones, la draga, el detonador y el final.
  - `inventory.gd`: la barra de inventario.
  - `pictures.gd`: imágenes de la tienda y del inventario: fotos de los propios modelos, encuadradas solas.
  - `grains.gd`: arena en el aire: granos finos si está seca, un pedazo compacto si está mojada.
  - `scenery.gd`: el paisaje de alrededor: dunas, montañas, palmeras, matas y rocas.
  - `music.gd`: la música, que se compone sola según la hora, el clima y el final.
  - `weather.gd`: día y noche, nubes, lluvia y tormentas, con su luz y su sonido.
  - `loot.gd`: contenedores y objetos, enterrados y en la mano, y el pitido del detector.
  - `stowaway.gd`: el contenedor que golpea desde dentro y el cangrejo que sale de él.
  - `player.gd`: movimiento, salto, agacharse, huellas, quedar sepultado, cámara, pala y si empuja la carretilla.
  - `hud.gd`: interfaz, mensajes y formato de números.
  - `effects.gd`: sonidos y polvo.
  - `title_screen.gd`: pantalla principal, con continuar, partida nueva, ajustes y salir. El juego está en pausa detrás.
  - `pause_menu.gd`: pausa con Esc, ajustes, volver a la pantalla principal y salir.
  - `settings_panel.gd`: idioma, sensibilidad, volumen, música, pantalla completa, calidad gráfica (`QUALITY`) y guía, compartido por las dos anteriores.
  - `controls_panel.gd`: cambiar las teclas e invertir el ratón; se abre desde los ajustes.
- **Coordinador, `main.gd`** (en la raíz, con `main.tscn`): crea el modelo, las vistas y el escenario; lleva la pantalla principal, la pausa, el guardado y el final de la etapa.
- **Apoyo, `support/`**: `build.gd` (piezas y colisiones), `rounded_box.gd` (la caja redondeada), `merged.gd` (muchos adornos en una malla), `textures.gd` (ruido para arena, olas y óxido), `interactable.gd` y `ui.gd` (textos y botones de los menús).

Cada vista recibe en `_init()` lo que necesita. Los scripts se cargan con `preload`, sin `class_name`; evita que dos se carguen mutuamente. `main.tscn` es un nodo vacío y todo se genera por código, sin recursos importados. Cuando haya arte propio, cada vista puede pasar a ser una escena sin tocar el modelo.

Las dependencias van en un solo sentido: `main.gd` → `view/` → `model/` y `support/`. Nada de `model/` ni de `support/` carga archivos de `view/`.

### Dónde va cada archivo nuevo

Cada carpeta es una capa. Antes de crear un archivo, elige su carpeta con esta tabla:

| Si el archivo… | Va en |
|---|---|
| Decide qué pasa: reglas, precios, cantidades, física de la arena o datos que se guardan | `model/` |
| Muestra algo, suena o recibe lo que hace el jugador | `view/` |
| Es una función o clase base que comparten varias vistas | `support/` |
| Comprueba que algo funciona | `tests/` |
| Traduce los textos a un idioma (`.po`) | `translations/` |
| Es un modelo 3D, imagen, sonido o fuente | `assets/` (créala con el primer recurso) |

- En la raíz solo van `project.godot`, `main.tscn`, `main.gd`, la documentación y la configuración. No dejes ahí otros scripts.
- Si un archivo mezcla reglas y aspecto, divídelo. Por ejemplo, la excavadora: cuánto cava y cuándo se llena la tolva, en `model/`; su aspecto y manejo, en `view/excavator.gd`.
- No crees otras carpetas ni carpetas vacías sin necesidad. Si añades una, inclúyela en esta tabla.

### Arena y ciclo de juego

`SandField` es una rejilla 3D de 128 × 112 × 32 bloques (`fill`, de 0 a 1). `GRIDS` da su tamaño en cada etapa: en la 1, bloques de 0,25 m sobre 32 × 28 m y hasta 4,5 m bajo el suelo; en la 2, de 0,5 m sobre 64 × 56 m y hasta 9 m; en la 3, de 1 m sobre 128 × 112 m y hasta 18 m; en la 4, de 2 m sobre 256 × 224 m y hasta 36 m. Usa `field.cell` y `field.origin`, nunca medidas fijas. `solid` marca el barco. Se puede cavar en cualquier sitio y hacer túneles. Cavar es lo único que quita arena: todo lo demás la cambia de sitio sin perder kilos, y las pruebas lo comprueban.

- **Avalanchas (`_settle_tops`)**: una cuesta aguanta hasta `DRY_HOLD` (38°) y, si empieza a caer, no para hasta `DRY_REST` (34°); mojada aguanta mucho más. Solo recorre los bloques de `awake`.
- **Derrumbes (`_settle_roofs`)**: `roofs` guarda los bloques con hueco debajo. Un techo necesita apoyo en dos lados opuestos, como un arco, a una distancia que crece con su grosor y con la humedad (`_roof_reach`). Si no lo tiene, cruje unos segundos y cae.
- **Puntales (`posts`)**: cada uno sostiene el techo hasta `POST_REACH` bloques a su alrededor, también si ya crujía. `GameState.placed` los guarda y `_set_posts()` los pasa a la arena: llámala tras cualquier cambio. Si se cava debajo, bajan y dejan de sostener.
- **Vibrador (`shake`)**: las columnas de `shaken` aguantan solo `SHAKEN` de lo normal, en cuestas y en techos.
- **Pisadas (`press`)**: hunden y apartan la arena, sueltan cuestas empinadas y rompen techos finos.
- `surface()` da lo más alto de la columna; dentro de un túnel usa `ground_at()`.
- `slides`, `falls` y `creaks` son novedades para que las vistas suelten granos y suenen.

`view/sand.gd` dibuja por trozos de 16 bloques, en hilos aparte: `_mesh()` trabaja con una copia y no puede tocar el modelo. Solo rehace los trozos de `dirty`, así que un cambio en la arena debe pasar por `_touch()` o `replace()`.

Solo cuenta para la etapa lo que se saca de `in_zone()`: la duna en la 1, la cubierta con sus cuestas en la 2 el casco con las suyas en la 3 y el canal (`CANAL`) en la 4; el resto se vende igual. Si la arena tapa la cabeza del jugador, `player.gd` emite `buried` y `GameState.rescue()` cobra el 20 % de su dinero y trae también la carretilla y la excavadora con su carga (decisión del usuario): enterradas o en un hoyo, podrían no tener salida. La pausa ofrece el mismo rescate por si algo queda atrapado.

Ciclo: `GameState.dig()` echa la palada a la carretilla si está cerca y le cabe, y si no, a la bolsa de la aspiradora (`store_for()`); se empuja hasta el kiosko (`sell_sand()`); se compran mejoras. El efecto de cada nivel es `base × factor^nivel`.

**Cada herramienta tiene 3 mejoras y después hace falta otra mejor** (decisión del usuario). La nueva dice a cuál sustituye con `replaces`; `stat("shovel")` da siempre la mejor de esa línea, así que añadir una no obliga a tocar lo demás. Se compra cualquiera sin tener las anteriores (decisión del usuario), salvo las de `FROM_STAGE`, que se ven siempre pero esperan a su etapa (`locked()`): para saber si hay una de una línea usa `has()`, no `levels`. Comprar una herramienta es su nivel 1 (`FROM_NOTHING`), por eso su `max` es 4 (6 en la excavadora). Lo comprado se vende al 30 % de lo pagado (`resale()`) en el contenedor de reciclaje junto al kiosko, y los objetos encontrados, por su valor entero. Solo hay una carretilla (decisión del usuario): lo siguiente para cargar más es la aspiradora, y después la excavadora.

 Los contenedores no tienen lógica para estar enterrados: el rayo de la cámara choca antes con la arena.

La simulación de `test.gd` exige que la etapa 1 cueste entre 150 y 400 paladas. Si cambias costes o cantidades, mira las cifras que imprime.

### Etapas

`STAGES` tiene el nombre y la meta de cada una, en kg quitados en toda la partida. Al acabar una, el kiosko ofrece la siguiente: `next_stage()` crea otro `SandField` y `grow()` le pasa el terreno viejo, y `main.gd` recarga la escena con esa partida (`next_game`), porque las vistas se crean según la etapa. Una vista que dependa de ella debe leerla en `_ready()`: en `_init()` la partida aún no está cargada.

El sitio es siempre el mismo y crece: el puente es la popa, y la cubierta sigue hacia el mar 5 m más abajo (`DECK`). El kiosko y el campamento no se mueven.

### Guía y contenedor que golpea

- `guide_step()` dice lo siguiente que aprender, y `hud.gd` lo escribe bajo la meta. Sale de la partida, sin guardar nada, y se retira con la primera mejora. Se quita en los ajustes.
- El contenedor (`box_pos`, `box_open`) no está en `loose`: no se puede abrir hasta acabar la etapa 1 (`box_free()`), y es el gancho del final de la demo. Dentro hay un cangrejo con la gorra del capitán, que no da dinero ni ayudas (decisión del usuario).

### Clima

El usuario pidió **azar de verdad, sin patrón que se pueda prevenir**, con descanso entre eventos y un cielo que cambie como el real. No lo cambies por intervalos fijos ni por conteo de paladas, ni hagas que nublarse anuncie lluvia.

- **Cielo:** la hora sale de `time` (`day_time()`); las nubes (`weather.clouds`) van y vienen por su cuenta. `sunlight()` da la luz real, de 0 a 1: carga la batería.
- **Eventos:** `weather.kind` pasa de `clear` a `rain`, o a `warning` y luego `storm`. Tras cada uno hay un descanso al azar (`COOLDOWN`); después, la misma probabilidad en cada instante. La lluvia exige cielo cubierto. Solo empiezan si el jugador ha hecho algo hace poco (`touch()`), tras las primeras `CALM_DIGS` paladas y antes de acabar la etapa.
- **Efectos:** la lluvia empapa la arena (`weather.wet`): la palada saca menos y las paredes aguantan; al secarse, se derrumban. La tormenta devuelve arena a lo cavado (baja `removed`, nunca el dinero). Hubo una lona para protegerse: el usuario la quitó.

`GameState.tick()` devuelve cada cambio de clima y `main.gd` lo anuncia.

### Energía y cosas que se colocan

`BUILDABLES` son las que se compran por unidades y se ponen donde se quiera (E las recoge): puntales bajo un techo de arena, paneles y molinos al aire libre, y lámparas y vibradores en los dos sitios. `stock` son las que lleva el jugador y `placed`, las puestas. `fit()` decide si caben. El jugador las elige en el inventario (`inventory.gd`, con números o la rueda) y las pone con clic; R gira 45° las que tienen un frente (`GameState.TURNS`), antes o después de ponerlas. La barra empieza vacía y solo muestra lo que lleva; sin nada elegido, usa la pala.

Para añadir una: `BUILDABLES`, `stock` (con su conversión de partidas), su modelo en `placed.gd`, y `CATEGORIES` y `ABOUT` en `shop.gd`.

`tick()` carga `battery` (en julios) con `power()`: paneles según `sunlight()` y molinos según `wind()`, menos los tapados por la arena. En la etapa 1, solo si el jugador ha hecho algo hace poco; después carga siempre, porque hay máquinas que gastan sin él.

**Red eléctrica** (idea del usuario): se contrata en la etapa 3 (`grid`). `_run_grid()` mantiene la batería en `GRID_RESERVE` y apunta lo que pone; al amanecer cobra un cargo fijo (`GRID_FEE`: la factura nunca sale en cero) y lo gastado, y si falta dinero corta hasta saldar la deuda. Primero se gasta lo propio, así que paneles y molinos abaratan la factura. No añadas otra fuente constante que los deje inservibles.

 Cada palada a motor gasta los julios de `energy` en `UPGRADES`; sin carga se cava a mano, nunca se bloquea. Las lámparas y los reflectores LED (`LIGHTS`) gastan solo donde está oscuro (`lit()`), y un vibrador trabaja `VIBRATOR_SECONDS` cada vez que se clava. Una herramienta nueva que use energía debe seguir ese modelo y sumar en `using()`: la pantalla muestra lo que se genera y se gasta, y la tienda, los vatios de cada cosa.

El detector (T) señala contenedores tapados con `metal_near()`; cada nivel entierra otros `CRATES_PER_DETECTOR`, porque los cinco de la duna se encuentran sin él.

### Hallazgos del barco

Al llegar a cada cantidad de `RELIC_KG`, `_reveal_relic()` hace asomar uno de `RELICS` donde se cava, al azar y de uno en uno. No dan dinero sino ayudas (decisión del usuario), que se guardan en `perks`: usa `resale_share()`, `tool_energy()` y `sand_value()`, nunca `RESALE`, `energy` ni `PRICE` directamente. Van en `loose` como los objetos, con `hits` en 0, pero no están en `ITEMS`: no se venden ni salen en los contenedores.

### Cubierta

`view/deck.gd` muestra lo que se usa en ella: 4 escotillas (`HATCHES`) que dan ayudas de `GIFTS` al azar, como los hallazgos, y la grúa, que se repara con piezas al desenterrar su base (`crane_free()`) y deja las tormentas en la mitad. Las piezas salen de desmontar objetos en el reciclaje. Consulta las ayudas con `has_gift()` y la velocidad de la excavadora con `drive_speed()`. Los contenedores de `DECK_CRATES` son `loose` normales, que se añaden al pasar a la etapa 2.

### Aspiradora y herramientas de mano

Las de `HAND_TOOLS` se eligen en el inventario, como lo que se coloca (`Player.placing()` distingue lo uno de lo otro). `suck()` se llama cada `SUCK_SECONDS` mientras se mantiene el clic: usa la carretilla o su bolsa (`pack_kg`), que viene incluida y empieza cargando lo mismo que la carretilla con sus 3 mejoras y crece con cada mejora de la aspiradora (`pack_size()`), y que también sirve para la pala. Gasta `watts` y no cuenta como palada. Llega más lejos que la pala y se atasca con la arena mojada (`CLOG_WET`). La industrial la sustituye en la etapa 3: usa `has("vacuum")` y `best("vacuum")`, nunca `levels.vacuum`. El cañón (`blast()`) quita arena que cuenta pero no se vende, y el martillo sísmico (`hammer()`) desmorona las cuestas; los dos necesitan batería.

### Excavadora

La excavadora es una sola, con 5 mejoras en vez de 3 (decisión del usuario): empieza cavando 150 kg y acaba en unos 2.200, y su gasto sube con `energy_growth`. Ella, la tolva y las orugas (`MACHINES`) se ven siempre en la tienda, pero solo se venden desde la etapa 2 (`locked()`), y el nivel 0 de `excavator` es no tenerla. Al subir (`Player.drive()`), el jugador se mueve con ella: cápsula ancha, cámara de la cabina y más alcance; `excavator.gd` solo la dibuja donde esté. `scoop()` llena su tolva sin necesitar la carretilla y gasta `scoop_energy()`; sin batería va más despacio, no se para. Aparcada, la arena puede enterrarla (`excavator_buried()`): hay que quitársela para subir.

`_simulate_deck()` exige que la etapa 2 dure entre 35 y 70 minutos.

Todo lo que se venda necesita su modelo en `Pictures.model()`.

### Cinta

La cinta es una cadena (`CHAINS`): cada tramo está en `placed`, y su orden en la lista es el de la cadena, desde el kiosko. Se pone y se recoge por la punta (`_fit_chain()`, `take_belt()`), donde tiene la tolva. La arena se echa en la tolva o en cualquier punto de la cinta (decisión del usuario); la capacidad es una sola, y con arena en marcha no se recogen tramos. `chain_block()` dice dónde la tapa la arena. `feed_belt()` descarga y fija el precio (`belt_value`); `_run_belt()` paga según llega. Es la primera máquina automática: sigue con el jugador quieto y se para sin carga, sin batería o si la arena la tapa (`belt_trouble()`). `belt_motor` sube los kg/s y, con ellos, la tolva.

### Casco, bombas y dron (etapa 3)

El orden de la economía es del usuario: primero lo manual (pala, aspiradora), después la maquinaria (`MACHINES`) y al final las bombas (`PUMP_GOODS`), que cuestan más que toda la maquinaria. `_test_economy()` lo protege.

- **Casco:** `SandField` lo cuenta con `HOLDS`, `GATES` y `HOLD_FLOOR`; `ship.gd` construye las paredes con esos mismos datos. Las bodegas son fosos abiertos por arriba, porque `solid` solo admite macizo desde el fondo. `open_gate()` baja el `solid` del costado y la arena sale por las avalanchas de siempre. `gates` se guarda y se carga antes que `sand`.
- **Motor:** se repara con piezas de los contenedores de las bodegas. Da `ENGINE_WATTS` fijos.
- **Bombas de fuera (`PUMPS`: normal y turbo, el triple):** solo se ponen sobre un pozo (`wells`), que se perfora con la barrena (`drill()`, `WELL_DEPTH`). `_run_pumps()` chupa lo más alto a `PUMP_ZONE` y lo vende. Se atascan al azar y se paran sin batería o sin arena (`pump_trouble()`); entonces hay que perforar en otro sitio.
- **Bombas del barco (`SHIP_MOTORS`: normal y turbo):** un motor por bodega, comprado e instalado en su toma (`install_motor()`), y una palanca (`pull_lever()`). La arena sale por la chimenea. Vacía la bodega, la palanca salta sola.
- **Dron (`_run_drone()`):** desatasca las bombas y despeja la cinta. No cava por su cuenta.
- Hubo un tren que cargaba solo y sacaba el 90 % de la arena: el usuario lo rechazó, como el robot excavador. No los propongas.

`_simulate_hull()` exige que la etapa 3 dure entre 60 y 150 minutos.

### Canal y final (etapa 4)

El jugador no debe limitarse a esperar: más de la mitad de la arena sale de lo que hace él.

- **Agua:** `water_at()` da su altura: `WATER` en el fondo del canal y `SEA` cuando entra el mar. No se simulan corrientes. El jugador flota.
- **Cargas (`charge`):** van sobre un pozo (`ON_WELL`); se encienden (`light_fuse()`) y `_run_charges()` las explota, sacude la arena y enciende las de al lado. Si alcanzan al jugador, cuesta un rescate.
- **Cañón de agua (`hose`, `spray()`):** quita arena de lejos. Ni él ni las cargas venden lo que quitan.
- **Draga (`_run_dredge()`):** es automática, pero solo saca lo que esté a menos de `DREDGE_TALL` sobre el agua: el resto lo tiene que bajar el jugador.
- **Tubería (`pipeline`):** multiplica las bombas; lo de más va al mar y no se vende (`pipe_share()`).
- **Final:** con la meta cumplida, el detonador del campamento llama a `sail()`: `wash()` vacía el canal y lo que quedaba en él vuelve al jugador. `canal.gd` sube el agua y mueve a la vez `ship`, `deck` y `hull`; por eso lo del barco debe colgar de esas tres vistas. `sailed` se guarda; el viaje, no: al cargar, el barco vuelve a flotar en su sitio.

`_simulate_canal()` exige que la etapa 4 dure entre 60 y 150 minutos.

### Guardado

Se guarda cada 10 s, al salir o volver a la pantalla principal desde la pausa y al cerrar la ventana. Un dato nuevo que deba conservarse se añade a `SAVED` en `game_state.gd`; si cambia el formato, sube `SAVE_VERSION` y convierte las partidas viejas en `_upgraded()`, porque hoy rechaza cualquier otra versión. Una partida ilegible se aparta como `.danada`, y una de un formato viejo, como `.anterior`.

Todo script que abra `main.tscn` debe cambiar antes `SaveFile.path` y `Settings.path`, como hace `test_main.gd`: si no, sobrescribe la partida del jugador. El juego abre en la pantalla principal y en pausa: para jugar, llama a `_play()` o pulsa uno de sus botones.

### Aspecto

El estilo lo eligió el usuario (como *Too Many Lemons*): colores vivos, piezas redondeadas con algo de brillo, sin contorno, y sombras azuladas.

- `Build.box()` da cajas redondeadas; `Build.slab()`, de bordes vivos, para lo que va pegado a otra pieza (terreno y paredes del casco).
- Un modelo con muchos adornos fijos va en un `Merged`: se dibuja de una vez. Los adornos del barco no chocan con nada: lo macizo lo decide `SandField`.
- Lo que forma parte del barco debe colgar de `ship`, `deck` o `hull`, que son los que navegan.
- La interfaz usa las placas de `hud.gd` (`_look()`), con el dinero grande y amarillo.

### Idiomas

El texto en español del código es la clave; `translations/` tiene un `.po` por idioma y `Settings.LANGUAGES`, la lista. La primera vez se usa el idioma del sistema, o inglés si no está.

- Un texto que se monta con `%` o con `+` va en `tr("…")`; uno fijo que se pone tal cual en un `Label` o un botón lo traduce Godot solo, también al cambiar de idioma.
- En una `const` no cabe `tr()`: se traduce donde se usa (`tr(data.name)`).
- No partas frases en trozos ni montes plurales con una «s»: en otros idiomas no encajan. Escribe cada variante entera.
- Una tecla se escribe `[E]`, `[R]` o `[T]`, nunca suelta: `settings.with_keys()` traduce el texto y pone la que eligió el jugador. Ya lo hacen la ayuda, los avisos, la guía y la tienda. Para leer una tecla, usa `settings.keys`, no `KEY_E`.
- Los números, siempre con `Hud.money()`, `Hud.weight()` o `Hud.decimal()`: los signos cambian con el idioma.
- Al añadir o cambiar un texto, ponlo en todos los `.po`, con los mismos `%s` y saltos de línea: `_test_languages()` lo comprueba para lo que va en `tr()` y en las tablas, pero no para los textos fijos de los menús.
- Las pruebas que abren el juego fijan `Settings.system_language = "es"`.

### Interacción

Cada objeto usable es un `Interactable`. Quien lo crea le asigna `prompt` (texto de ayuda), `interact` (tecla de usar, la E) y `use_tool` (clic con la pala, repetido al mantenerlo). Con la carretilla en las manos solo responden los que tienen `works_pushing`. `player.gd` usa el que apunta el `RayCast3D` de la cámara, así que añadir un objeto no obliga a tocar al jugador ni la interfaz.

Las claves de `ITEMS` y `UPGRADES` (`"sofa"`, `"shovel"`) son identificadores que van en la partida guardada: no las renombres.

### Coordenadas

1 unidad = 1 m. El mástil está en el origen y la duna lo rodea, con un radio de 8 m. El jugador empieza en +Z mirando hacia −Z; el mar empieza en `z = −230` (`SHORE`), y el kiosko detrás, en `z = 20`. La arena que se puede cavar ocupa x de −16 a 16 y z de −14 a 14 (en la etapa 2, x de −32 a 32 y z de −42 a 14; en la 3, x de −64 a 64 y z de −98 a 14; en la 4, x de −128 a 128 y z de −210 a 14); fuera, el suelo es fijo. Está en la capa de colisión 2, para que la carretilla no la tome por una pared. Los puntales están en la 3: se pueden apuntar, pero no cierran el paso.
