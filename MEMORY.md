# MEMORY.md — El barco atascado

Memoria del proyecto entre sesiones. Máximo ~50 líneas: resume o elimina lo que ya no aporte.

## La idea

"Hay un barco enterrado bajo mil millones de kilos de arena. Tienes una pala. En cada palada caben 4 kilos."
Se desentierra el carguero y se abre el camino hasta el mar. Al final se rompe la última pared, entra el agua y flota.

| Etapa | Arena | Media por acción | Herramientas |
|---|---|---|---|
| 1. El mástil | 2 t | 10 kg | Pala y carretilla |
| 2. La cubierta | 498 t | 2.500 kg | Excavadora pequeña |
| 3. El casco | 49.500 t | 250.000 kg | Excavadora gigante y explosivos |
| 4. El camino al mar | 950.000 t | 5.000.000 kg | Máquinas absurdas |

## Estado actual

- Etapa 1 jugable: cavar en cualquier sitio, túneles que se derrumban y puntales que los sostienen, huellas, llenar la carretilla, vender, 5 contenedores enterrados, 3 palas y 3 carretillas, paneles solares, molinos, pala a motor, lámpara, vibrador y detector, kiosko con tienda por categorías, inventario con silueta, saltar y agacharse, día y noche, nubes, lluvia y tormentas de arena.
- Simulación: 290 a 330 paladas, 32 a 34 viajes, 11 o 12 minutos, y una compra cada 1 a 3 viajes; a mano es mucho más.
- Etapa 2: se pasa desde el kiosko, el terreno crece y hay tres excavadoras. Simulación: unos 63 minutos, 560 paladas y 117 viajes. Falta que el usuario la juegue.
- Pantalla principal, pausa con Esc y guardado automático.
- Git: rama `main`, repositorio privado `https://github.com/Jhoskx/Boat.git`. El juego anterior está en el commit `8083497`.

## Decisiones (y por qué)

- El usuario cambió la idea (29-12-2026): el juego de tirones, cables y marea no le convencía; quiere el barco enterrado y cantidades obscenas.
- La automatización se gana y gasta energía (decisión del usuario): descartó "Ciudad a oscuras" porque el número subía solo desde el principio con 3 mejoras, pero quiere un final automático. En la etapa 1 nada avanza solo.
- Clima al azar de verdad (decisión del usuario): sin patrón ni conteo de paladas, con descanso de 2 a 4 minutos, y nublarse no anuncia lluvia (llueve 1 de cada 4 veces).
- Física de la arena lo más realista posible (decisión del usuario): arena 3D, y la seca solo aguanta túneles estrechos o hondos. Si sepulta al jugador, reaparece pagando el 20 % de su dinero: duele siempre y nunca deja sin poder seguir.
- La tormenta devuelve del 5 al 12 % de lo quitado, sin tope (el usuario la quiso más fuerte). No toca el dinero, y la lona salva una zona: difícil, pero justo.
- Modelo y vista, por componentes (decisión del usuario): reglas comprobables sin gráficos y guardado en un solo sitio.
- La primera palada es de 4 kg y vale 25 centavos (decisiones del usuario): $ 0,0625 por kg.
- La pala a motor ayuda poco (de 1,15 a 1,5 veces más rápida): con 2,6 veces, al usuario se le acababa el juego demasiado pronto.
- Cada herramienta tiene 3 mejoras y luego hace falta otra (decisión del usuario, 29-12-2026): el avance se nota poco a poco. En su partida llevaba 284 paladas con la pala sin mejorar porque la tienda no decía qué ganaba con cada compra; ahora muestra el porcentaje.
- Sin rueda en la tienda (decisión del usuario): la carga mejora cambiando de carretilla, y las piezas son para el carro.
- Paneles y molinos se colocan donde se quiera, sin límite, y el molino es más caro porque también sirve de noche (decisión del usuario). Cada uno encarece el siguiente.
- Herramientas de la fase 2 elegidas con el usuario (lista en `PENDIENTES.md`): cada una resuelve un problema distinto, no es otra pala más rápida. La cinta va en la fase 2 porque en la 1 quitaría los viajes, que son casi todo lo que dura.
- La etapa 2 amplía el mismo sitio en vez de llevar a otro: se conserva el hoyo y se entiende que el barco es enorme. Abajo la arena pesa más por m³ (116 kg, frente a unos 10), para que 498 t sean la cubierta y no un desierto.
- La excavadora lleva su propia tolva: el volquete, el muro de contención, la batería grande y la criba se propusieron, y el usuario prefirió seguir con el plan que había.
- Todo se compra en un menú con categorías: los puestos en forma de cubo le parecían feos.

## Aprendizajes y errores a evitar

- En la pantalla principal el juego está en pausa: lo que se dibuja en `_process()` no aparece. Dibujar también en `_ready()`.
- La arena no cae en bolas (lo corrigió el usuario): seca, granos finos; mojada, un pedazo compacto que no rueda.
- El ruido sin filtrar suena a lata: los sonidos de arena pasan por `_rough()` en `effects.gd`. Al cavar siempre caen bloques sueltos: solo tiembla y retumba si caen muchos (`BIG_FALL`).
- Quitar cientos de toneladas de golpe deja paredes verticales un rato: la arena se asienta por partes (2 t, 1,7 s; 60 t, 19 s). Tenerlo en cuenta con explosivos.
- El disco del sol de Godot sale negro con una luz suave: el sol y la luna son una malla propia en `weather.gd`.
- Las pruebas usan sus propios archivos de guardado, distintos en cada ejecución, para no pisar la partida real, y siempre con límite de tiempo: si fallan a medias, se cuelgan.

## Migración de datos

- Formato 12 (3 mejoras por herramienta). Las del 2 al 11 se convierten solas; las del 1 (los tirones) se apartan como `partida.save.anterior`.

## Próximos pasos

- Al usuario le gusta la etapa 1 como está (29-12-2026). Falta saber si los túneles se caen demasiado y si el clima molesta. Lo siguiente, en `PENDIENTES.md`.
