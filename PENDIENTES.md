# Pendientes

Regla: **al principio nada avanza solo; la automatización se gana y gasta energía**. Cada etapa se prueba jugando antes de empezar la siguiente.

## Hecho

- [x] Arquitectura de modelo y vista, git y pruebas automáticas
- [x] Guardado, menú de pausa y pantalla principal

## Etapa 1: el mástil (2 toneladas)

- [x] Arena que se hunde al cavar y se desmorona
- [x] Pala, carretilla y venta de arena
- [x] Cinco contenedores enterrados
- [x] Cuatro mejoras: pala, carretilla, rueda y lona (la lona se quitó después)
- [x] Clima al azar: lluvia y tormentas de arena, con descanso entre eventos
- [x] Día y noche, y nubes que van por su cuenta
- [x] Avalanchas con los ángulos de la arena real, humedad y granos que caen por su peso
- [x] Saltar y agacharse
- [x] Cavar en cualquier lugar y hacer túneles: arena 3D por bloques
- [x] Derrumbes que pueden sepultar al jugador, y pagar el 20 % por reaparecer
- [x] Huellas, y techos finos que se rompen al pisarlos
- [x] Puntales de madera para sostener túneles
- [x] Herramientas con 3 mejoras cada una: 2 palas y una carretilla; en la etapa 2, una excavadora con 5
- [x] Contenedor de reciclaje: vender lo comprado al 30 % y los objetos por su valor, y comprar cualquier herramienta sin tener las anteriores
- [x] Aspiradora con bolsa incluida, para cavar y vender sin la carretilla: llega a 9 m y se atasca con la arena mojada
- [x] Las piezas sirven para reparar la grúa de la cubierta
- [x] Lo que se genera y se gasta de energía, en pantalla y en la tienda
- [x] Avisar cuando se cava arena que no cuenta para la etapa
- [x] Hallazgos del barco a los 500, 1.000 y 1.500 kg, que dan ayudas y no dinero
- [ ] Más eventos, si estos funcionan: calor, niebla o derrumbes
- [ ] Que el usuario la juegue y diga qué divierte y qué cansa
- [x] Mejorar cómo se siente cavar: la pala sale cargada y lanza la arena, kilos junto a la mira, mejores sonidos

## Energía para las herramientas

- [x] Paneles solares y molinos de viento que se colocan donde se quiera, y pala a motor
- [x] Tienda con categorías en el kiosko, en lugar de los puestos
- [ ] Más herramientas con energía, y quizá combustible

## Etapa 2: la cubierta (498 toneladas, de 40 a 60 minutos)

Cada herramienta debe resolver un problema distinto: una que solo sea «la pala, pero más rápida» acorta el juego.

- [x] Lámpara, vibrador y detector de metales
- [x] Inventario para elegir y colocar lo comprado
- [x] Pasar de etapa sin perder nada: el terreno crece a 64 × 56 m, con la cubierta enterrada 5 m
- [x] Reflector LED para trabajar de noche, con una flecha que muestra hacia dónde alumbra, y R para girar lo que se coloca
- [x] Imagen de cada cosa en la tienda
- [x] Excavadora que se conduce en primera persona; se detiene al llenarse y puede quedar enterrada
- [x] Cinta con tolva que lleva la arena al kiosko, por tramos
- [x] Lo que se encuentra en la cubierta: 4 escotillas con ayudas, una grúa que se repara y 4 contenedores

## Etapa 3: el casco (49.500 toneladas)

- [x] El terreno crece a 128 × 112 m y 18 m de hondo, con el casco hueco
- [x] 4 bodegas llenas de arena, con escalera, y una compuerta en cada una que las vacía sola
- [x] Bombas de arena normal y turbo, sobre pozos hechos con la barrena, y un motor de bomba por bodega que echa la arena por la chimenea
- [x] Motor del barco: se repara con piezas y da energía siempre
- [x] Dron reparador: desatasca las bombas y despeja la cinta
- [x] Aspiradora industrial, cañón de aire y martillo sísmico
- [ ] Jugarla a mano: ¿dura demasiado?, ¿se atascan mucho las bombas?
- [ ] Más ideas, si hace falta: tornillo elevador, sala de control, separador de metales, globo de carga

## Etapa 4: el camino al mar (950.000 toneladas)

- [x] El terreno crece a 256 × 224 m, con un canal de 48 m de ancho y 24 de hondo hasta la última pared, y agua en el fondo
- [x] Cargas explosivas sobre un hoyo de la barrena, cañón de agua, draga y tubería al mar
- [x] Romper la última pared, que entre el mar, que el barco flote y navegar hasta mar abierto
- [ ] Jugarla a mano: ¿cansa poner tantas cargas?, ¿se oye y se ve bien el final?

## Demo

- [x] El contenedor sin número que golpea desde dentro: se abre al acabar la etapa 1
- [x] Guía de los primeros pasos, teclas que se pueden cambiar, ratón invertido y rescate de la carretilla y la excavadora
- [ ] Cortar la demo al abrir el contenedor y hacer el ejecutable
- [x] Música, sonidos y estilo visual propios, hechos por código
- [ ] Prueba con jugadores

## Ideas tras mirar a la competencia (propuestas, sin decidir)

- [ ] Un barco que revive: cada reparación enciende algo (luces, radio, bocina)
- [ ] El diario del capitán, en páginas enterradas
- [ ] Una colección en el puente con lo encontrado
- [ ] Un vídeo de la excavación al terminar

## Vender en Steam

Según la documentación de Steamworks (31-12-2026).

Lo que hace el usuario:

- [ ] Alta en Steamworks con su nombre legal: banco a ese mismo nombre, datos fiscales e identidad. La verificación fiscal puede tardar hasta 30 días
- [ ] Pagar 100 USD por el juego. Se recuperan al llegar a 1.000 USD de ingresos. Desde el pago hay que esperar para publicar: una página de Valve dice 21 días y otra, 30
- [ ] Precio, y nombre definitivo del juego y del barco
- [ ] Encuesta de contenido. Pregunta por el arte, sonido o textos hechos con ayuda de IA que lleva el juego: hay que declararlo, y sale en la página de la tienda

Lo que se hace en el proyecto:

- [ ] Ejecutable para Windows, y mejor también para Linux y Steam Deck
- [x] Ajustes de pantalla completa y calidad
- [ ] Subtítulos o avisos para lo que solo se oye
- [x] Idiomas: español, inglés, portugués, francés, alemán e italiano
- [ ] Que un nativo revise cada traducción. Chino, japonés, coreano y ruso, más adelante: los tres primeros necesitan otra letra
- [ ] Al hacer el ejecutable, comprobar que incluye `translations/*.po`
- [ ] Mando, para Steam Deck
- [ ] Logros y guardado en la nube (opcional)
- [ ] Imágenes: 920 × 430, 462 × 174, 1232 × 706 y 748 × 896 para la tienda; 600 × 900, 920 × 430, 3840 × 1240 y logo transparente de 1280 de ancho para la biblioteca
- [ ] Al menos 5 capturas del juego y un tráiler

Orden y plazos: revisión de la página, de 3 a 5 días hábiles (enviarla con 7 de margen); página «Próximamente» visible al menos 2 semanas; revisión del ejecutable; publicar.
