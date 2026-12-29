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

- Etapa 1 jugable: cavar, llenar la carretilla, vender, 5 contenedores enterrados, 4 mejoras, saltar y agacharse, día y noche, nubes, lluvia y tormentas de arena.
- Simulación: 240 a 275 paladas, 25 viajes, 9 minutos y 1 o 2 eventos de clima; a mano será algo más.
- Pantalla principal, pausa con Esc y guardado automático.
- Git: rama `main`, repositorio privado `https://github.com/Jhoskx/Boat.git`. El juego anterior está en el commit `8083497`.

## Decisiones (y por qué)

- El usuario cambió la idea (29-12-2026): el juego de tirones, cables y marea no le convencía; quiere el barco enterrado y cantidades obscenas.
- Nada avanza solo: descartó "Ciudad a oscuras" porque el número subía sin parar con 3 mejoras. Cada máquina la maneja el jugador y se detiene al llenarse.
- Clima al azar de verdad (decisión del usuario): sin patrón ni conteo de paladas, con descanso de 2 a 4 minutos, y nublarse no anuncia lluvia (llueve 1 de cada 4 veces).
- Física de la arena lo más realista posible (decisión del usuario). El sol y las nubes están en el modelo porque las herramientas futuras necesitarán energía.
- La tormenta dura de 30 a 70 s y devuelve del 5 al 12 % de lo quitado, sin tope (el usuario la quiso más fuerte). No toca el dinero, y la lona salva una zona: difícil, pero justo.
- Unas 200 acciones por etapa: crece lo que mueve cada acción, no el número de clics.
- Modelo y vista, por componentes (decisión del usuario): reglas comprobables sin gráficos y guardado en un solo sitio.
- La duna pesa 2.200 kg y la meta es 2.000: así no hay que buscar los últimos granos.
- La arena se dibuja mucho más voluminosa que su peso real, para que cada palada se note.
- Mantener el clic cava sin parar: son muchas paladas y así no cansa la mano.
- La primera palada es de 4 kg y vale 25 centavos (decisiones del usuario): $ 0,0625 por kg.
- Solo la rueda pide piezas, y hay un contenedor por objeto: nadie se queda atascado por mala suerte.

## Aprendizajes y errores a evitar

- En la pantalla principal el juego está en pausa: lo que se dibuja en `_process()` no aparece. Dibujar también en `_ready()`.
- La arena no cae en bolas (lo corrigió el usuario): seca, granos finos; mojada, un pedazo compacto que no rueda.
- La arena que se desmorona puede tapar al jugador: `player.gd` lo sube a la superficie.
- La carretilla alcanzaba 6 m y la pala se movía sin recoger nada: ahora 12 m, y si no puede cavar, no se mueve y avisa en naranja.
- Las pruebas usan sus propios archivos de guardado, distintos en cada ejecución, para no pisar la partida real.
- Una prueba de Godot que falla a medias se queda colgada: ponerle siempre un límite de tiempo.

## Migración de datos

- Formato 4 (nubes, humedad y arena con el doble de detalle). Las del 2 y el 3 se convierten solas; las del 1 (los tirones) se apartan como `partida.save.anterior`.

## Próximos pasos

- Arena 3D para túneles y derrumbes (pedido por el usuario). Medido: unos 8,6 ms por trozo de 16³ en GDScript, viable en segundo plano.
- Que el usuario juegue la etapa 1 y diga si cavar divierte y si el clima es difícil o molesto. Después, `PENDIENTES.md`.
