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

- Las 4 etapas se juegan enteras, hasta el final. El usuario ha jugado la 1 y la 2; la 3 y la 4, solo las simulaciones. Duración simulada: 12, 40, 77 y 65 minutos; a mano es más. Lo que se añada no debe acortarlas.
- Hay pantalla principal, pausa, guardado, pantalla completa, 3 calidades, 6 idiomas (traducidos por Claude, sin revisar por nativos), música y sonidos por código (medidos, no escuchados).
- Preparación de la demo (31-12-2026, plan aprobado por el usuario): contenedor que golpea con un cangrejo dentro, guía de primeros pasos, teclas que se cambian y rescate de la carretilla y la excavadora. El usuario no lo ha probado aún.
- Meta: venderlo en Steam (usuario, 31-12-2026). Requisitos en `PENDIENTES.md`. Sin decidir: nombre del juego y del barco, y precio (Claude propuso 4,99 USD).
- Competencia mirada (31-12-2026): One Last Grain, Desert Sweepers, Desert Diggers, Every Last Grain y Digging For Worms. Ninguno libera un barco: es lo que nos distingue. Piden tutorial, teclas, mando y no quedarse atascado.
- Git: rama `main`, repositorio privado `https://github.com/Jhoskx/Boat.git`. El juego anterior está en el commit `8083497`.

## Decisiones (y por qué)

Las que ya son reglas están en `CLAUDE.md`.

- La automatización se gana y gasta energía (decisión del usuario): descartó "Ciudad a oscuras" porque el número subía solo desde el principio con 3 mejoras, pero quiere un final automático. En la etapa 1 nada avanza solo.
- Física de la arena lo más realista posible (decisión del usuario): arena 3D, y la seca solo aguanta túneles estrechos o hondos. Si sepulta al jugador, reaparece pagando el 20 % de su dinero: duele siempre y nunca deja sin poder seguir.
- Cada herramienta tiene 3 mejoras y luego hace falta otra (decisión del usuario): el avance se nota poco a poco. Sin bloqueos: se compra la que se quiera, y lo comprado se vende al 30 % en un contenedor de reciclaje junto al kiosko (los objetos encontrados, a su valor entero). La pala a motor ayuda poco a propósito: muy rápida acababa el juego.
- Aspiradora en la etapa 1, con bolsa incluida que empieza como la carretilla al máximo y crece con cada mejora, y la cinta en la 2 (decisión del usuario): le cansaba arrastrar la carretilla y no quería comprar la bolsa aparte.
- Cangrejo, y no pulpo, en el contenedor (el usuario dudaba y lo dejó a Claude): vive en la arena y puede andar por el campamento.
- Descartados por el usuario: volquete, muro de contención, batería grande, criba, doble carretilla y carro.
- Sin robot excavador (decisión del usuario, 29-12-2026): repite lo que hace la excavadora. No volver a proponerlo. Lo automático va en la etapa 3 y hace cosas distintas: las bombas chupan, las compuertas vacían, el dron repara.
- La batería guarda 200 s de la potencia máxima y el reflector gasta 15 W: con 40 s y 60 W, las luces la vaciaban y de noche se apagaba todo (queja del usuario, 29-12-2026). Las simulaciones no cuentan las luces.
- Red eléctrica en la etapa 3, con factura diaria (idea del usuario): quería energía constante antes del motor del barco. Descartó un generador fijo porque dejaba inservibles los paneles y molinos.
- Fuera el tren (decisión del usuario, 29-12-2026): cargaba solo el 90 % de la arena. Lo sustituyen las bombas, normal y turbo, y la meta de 50.000 t no se baja. Orden de la economía: manual, maquinaria, bombas.
- Etapa 4 activa a propósito: el usuario no quería solo esperar a las bombas. Las cargas y el agua no se venden, y la draga solo saca lo que el jugador haya bajado hasta el agua. La economía de las etapas 1 a 3 se queda como está (decisión del usuario).
- La luz de noche se compra (decisión del usuario): lámpara y reflector LED. Descartó la linterna, los faros y cualquier luz gratis.

- Estilo visual como el de *Too Many Lemons* (pedido del usuario, 31-12-2026): colores vivos, piezas redondeadas y con brillo, sin contorno negro, nubes de base plana, paisaje al fondo y datos en placas oscuras. Es una referencia de estilo: no se copian sus modelos ni su cartel con el contador.
- El carguero dejó de ser un bloque marrón (pedido del usuario): casco azul y rojo, cubierta verde, puente blanco. El nombre ESPERANZA es provisional: falta que el usuario lo elija (`Ship.NAME`).

## Aprendizajes y errores a evitar

- Quitar las sombras del sol apaga los colores de toda la escena: la calidad baja las simplifica, no las quita.
- A pantalla completa, en la etapa 3 con muchas bombas, lo que más frena son las avalanchas (`_settle_tops`, unos 5 ms por paso), no el dibujo.
- Con `depth_prepass` salían rayas negras en la arena y la cubierta, porque el sol se suma en otra pasada: está apagado en `project.godot`. No volver a encenderlo.
- La arena no cae en bolas (lo corrigió el usuario): seca, granos finos; mojada, un pedazo compacto que no rueda.
- El ruido sin filtrar suena a lata: los sonidos de arena pasan por `_rough()` en `effects.gd`. Al cavar siempre caen bloques sueltos: solo tiembla y retumba si caen muchos (`BIG_FALL`).
- Quitar cientos de toneladas de golpe deja paredes verticales un rato: la arena se asienta por partes (2 t, 1,7 s; 60 t, 19 s). Tenerlo en cuenta con explosivos.
- Con bloques de 2 m (etapa 4) la arena no llega al casco: lo tapan los refuerzos de `ship.gd`, y `field.base` guarda la altura exacta de lo macizo.
- Las pruebas usan sus propios archivos de guardado, distintos en cada ejecución, para no pisar la partida real, y siempre con límite de tiempo: si fallan a medias, se cuelgan.

## Migración de datos

- Formato 25 (contenedor que golpea; el 24, etapa 4; el 23, red eléctrica y sin lona; el 22, bombas y pozos). Las del 2 al 24 se convierten solas; las del 1 (los tirones) se apartan como `partida.save.anterior`.

## Próximos pasos

- Al usuario le gusta la etapa 1 como está (29-12-2026). Falta saber si los túneles se caen demasiado y si el clima molesta. Lo siguiente, en `PENDIENTES.md`.
