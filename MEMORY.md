# MEMORY.md — El barco atascado

Memoria del proyecto entre sesiones. Máximo ~50 líneas: resume o elimina lo que ya no aporte.

## La idea

"Hay un barco enterrado bajo mil millones de kilos de arena. Tienes una pala. En cada palada caben 4 kilos."
Se desentierra el carguero y se abre el camino hasta el mar. Al final se rompe la última pared, entra el agua y flota.

| Etapa | Arena | Media por acción | Herramientas |
|---|---|---|---|
| 1. El mástil | 2 t | 10 kg | Pala y carretilla |
| 2. La cubierta | 498 t | 2.500 kg | Excavadora pequeña |
| 3. El casco | 49.500 t | 320.000 kg | Bombas de arena, bombas del barco, compuertas y dron |
| 4. El camino al mar | 950.000 t | 5.000.000 kg | Cargas explosivas, cañón de agua, draga y tubería al mar |

## Estado actual

- Etapa 1 jugable: cavar en cualquier sitio, túneles que se derrumban y puntales que los sostienen, huellas, llenar la carretilla, vender, 5 contenedores enterrados, 3 palas y una carretilla, paneles solares, molinos, pala a motor, lámpara, vibrador, detector, aspiradora, kiosko con tienda por categorías, inventario con silueta, saltar y agacharse, día y noche, nubes, lluvia y tormentas de arena.
- Simulación: 300 a 345 paladas, 33 a 36 viajes, 12 o 13 minutos, y una compra cada 1 a 3 viajes; a mano es mucho más.
- Etapa 2: se pasa desde el kiosko, el terreno crece y hay una excavadora y una cinta que vende sola. Simulación: 41 minutos con la cinta y las ayudas de la cubierta (53 sin cinta); lo que siga no debe acortarla más. El usuario ya la está jugando.
- Etapa 3 (sin probar por el usuario): casco hueco con bodegas, compuertas, motor, bombas de arena sobre pozos hechos con la barrena, un motor de bomba por bodega (la arena sale por la chimenea), dron y 3 herramientas de mano. Simulación: unos 75 minutos pagando toda la energía a la red, tras doblar la fuerza de las bombas (pedido del usuario, 30-12-2026); no subirlas más sin alargar la etapa.
- Etapa 4 (sin probar por el usuario): canal de la proa a la última pared con agua en el fondo, y el final entero: detonador, entra el mar, el barco flota y se navega hasta mar abierto. Simulación: 65 minutos; 55 % de la arena con cargas, 29 % bombas, 14 % draga.
- Pantalla principal, pausa con Esc y guardado automático.
- Pulido (31-12-2026): música que se compone sola, sonidos nuevos, gesto de la pala, estilo visual nuevo y carguero detallado. El usuario no lo ha visto ni oído aún; los sonidos solo se midieron, no se escucharon.
- Ajustes de pantalla completa, calidad gráfica (3 niveles) e idioma: español, inglés, portugués, francés, alemán e italiano (pedidos del usuario, 31-12-2026). Las traducciones las hizo Claude y no las ha revisado ningún nativo.
- Meta: venderlo en Steam (usuario, 31-12-2026). Requisitos en `PENDIENTES.md`.
- Git: rama `main`, repositorio privado `https://github.com/Jhoskx/Boat.git`. El juego anterior está en el commit `8083497`.

## Decisiones (y por qué)

- El usuario cambió la idea (29-12-2026): el juego de tirones, cables y marea no le convencía; quiere el barco enterrado y cantidades obscenas.
- La automatización se gana y gasta energía (decisión del usuario): descartó "Ciudad a oscuras" porque el número subía solo desde el principio con 3 mejoras, pero quiere un final automático. En la etapa 1 nada avanza solo.
- Clima al azar de verdad (decisión del usuario): sin patrón ni conteo de paladas, con descanso de 2 a 4 minutos, y nublarse no anuncia lluvia (llueve 1 de cada 4 veces).
- Física de la arena lo más realista posible (decisión del usuario): arena 3D, y la seca solo aguanta túneles estrechos o hondos. Si sepulta al jugador, reaparece pagando el 20 % de su dinero: duele siempre y nunca deja sin poder seguir.
- La primera palada es de 4 kg y vale 25 centavos (decisiones del usuario): $ 0,0625 por kg.
- Cada herramienta tiene 3 mejoras y luego hace falta otra (decisión del usuario): el avance se nota poco a poco. Sin bloqueos: se compra la que se quiera, y lo comprado se vende al 30 % en un contenedor de reciclaje junto al kiosko (los objetos encontrados, a su valor entero). La pala a motor ayuda poco a propósito: muy rápida acababa el juego.
- Aspiradora en la etapa 1, con bolsa incluida que empieza como la carretilla al máximo y crece con cada mejora, y la cinta en la 2 (decisión del usuario): le cansaba arrastrar la carretilla y no quería comprar la bolsa aparte.
- Una sola carretilla (decisión del usuario): se quitaron la doble y el carro. Las piezas, que eran para el carro, ahora reparan la grúa de la cubierta.
- Una sola excavadora, la grande, con 5 mejoras (decisión del usuario, tras jugarla): empieza floja como la antigua pequeña y acaba como la grande. Es la excepción a las 3 mejoras.
- Sin robot excavador (decisión del usuario, 29-12-2026): repite lo que hace la excavadora. No volver a proponerlo. Lo automático va en la etapa 3 y hace cosas distintas: las bombas chupan, las compuertas vacían, el dron repara.
- Excavadora compacta (1,65 × 2,4 m) y detallada, y la arena se echa en cualquier punto de la cinta (pedidos del usuario, 29-12-2026).
- La batería guarda 200 s de la potencia máxima y el reflector gasta 15 W: con 40 s y 60 W, las luces la vaciaban y de noche se apagaba todo (queja del usuario, 29-12-2026). Las simulaciones no cuentan las luces.
- Red eléctrica en la etapa 3, con factura diaria (idea del usuario): quería energía constante antes del motor del barco. Descartó un generador fijo porque dejaba inservibles los paneles y molinos.
- Fuera el tren (decisión del usuario, 29-12-2026): cargaba solo el 90 % de la arena. Lo sustituyen las bombas, normal y turbo, y la meta de 50.000 t no se baja. Orden de la economía: manual, maquinaria, bombas.
- Etapa 4 activa a propósito: el usuario no quería solo esperar a las bombas. Las cargas y el agua no se venden, y la draga solo saca lo que el jugador haya bajado hasta el agua. La economía de las etapas 1 a 3 se queda como está (decisión del usuario).
- La luz de noche se compra (decisión del usuario): lámpara y reflector LED. Descartó la linterna, los faros y cualquier luz gratis.
- Los hallazgos del barco dan ayudas, no dinero (decisión del usuario): reciclaje al 50 %, 10 ventas al doble o mitad de gasto de energía. El doble no es para siempre porque acortaría demasiado el juego.
- Las herramientas de la etapa 3 esperan a su etapa, aunque se ven antes: en la 2 la acabarían en minutos.
- Paneles y molinos se colocan donde se quiera, sin límite, y el molino es más caro porque también sirve de noche (decisión del usuario). Cada uno encarece el siguiente.
- Herramientas de la fase 2 elegidas con el usuario (lista en `PENDIENTES.md`): cada una resuelve un problema distinto, no es otra pala más rápida. La cinta va en la fase 2 porque en la 1 quitaría los viajes, que son casi todo lo que dura.
- La etapa 2 amplía el mismo sitio en vez de llevar a otro: se conserva el hoyo y se entiende que el barco es enorme. Abajo la arena pesa más por m³ (116 kg, frente a unos 10), para que 498 t sean la cubierta y no un desierto.
- La excavadora lleva su propia tolva: el volquete, el muro de contención, la batería grande y la criba se propusieron, y el usuario prefirió seguir con el plan que había.

- Estilo visual como el de *Too Many Lemons* (pedido del usuario, 31-12-2026): colores vivos, piezas redondeadas y con brillo, sin contorno negro, nubes de base plana, paisaje al fondo y datos en placas oscuras. Es una referencia de estilo: no se copian sus modelos ni su cartel con el contador.
- El carguero dejó de ser un bloque marrón (pedido del usuario): casco azul y rojo, cubierta verde, puente blanco. El nombre ESPERANZA es provisional: falta que el usuario lo elija (`Ship.NAME`).

## Aprendizajes y errores a evitar

- Quitar las sombras del sol apaga los colores de toda la escena: la calidad baja las simplifica, no las quita.
- A pantalla completa, en la etapa 3 con muchas bombas, lo que más frena son las avalanchas (`_settle_tops`, unos 5 ms por paso), no el dibujo.
- Con `depth_prepass` salían rayas negras en la arena y la cubierta, porque el sol se suma en otra pasada: está apagado en `project.godot`. No volver a encenderlo.
- La arena no cae en bolas (lo corrigió el usuario): seca, granos finos; mojada, un pedazo compacto que no rueda.
- El ruido sin filtrar suena a lata: los sonidos de arena pasan por `_rough()` en `effects.gd`. Al cavar siempre caen bloques sueltos: solo tiembla y retumba si caen muchos (`BIG_FALL`).
- Quitar cientos de toneladas de golpe deja paredes verticales un rato: la arena se asienta por partes (2 t, 1,7 s; 60 t, 19 s). Tenerlo en cuenta con explosivos.
- El disco del sol de Godot sale negro con una luz suave: el sol y la luna son una malla propia en `weather.gd`.
- Con bloques de 2 m (etapa 4) la arena no llega al casco: lo tapan los refuerzos de `ship.gd`, y `field.base` guarda la altura exacta de lo macizo.
- Las pruebas usan sus propios archivos de guardado, distintos en cada ejecución, para no pisar la partida real, y siempre con límite de tiempo: si fallan a medias, se cuelgan.

## Migración de datos

- Formato 24 (etapa 4; el 23, red eléctrica y sin lona; el 22, bombas y pozos). Las del 2 al 23 se convierten solas; las del 1 (los tirones) se apartan como `partida.save.anterior`.

## Próximos pasos

- Al usuario le gusta la etapa 1 como está (29-12-2026). Falta saber si los túneles se caen demasiado y si el clima molesta. Lo siguiente, en `PENDIENTES.md`.
