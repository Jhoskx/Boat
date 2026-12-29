# Pendientes

Regla que no cambia: **nada avanza solo**. Cada paso se prueba jugando antes de empezar el siguiente.

## 0. Preparar el código (el juego debe quedar igual)

- [x] Iniciar git y guardar la versión actual
- [x] Prueba de humo que abra `main.tscn` y complete un ciclo: cavar, enganchar, tirar, abrir y vender
- [x] Separar `main.gd` en `build.gd`, `hud.gd`, `player.gd`, `ship.gd`, `camp.gd`, `loot.gd` y `effects.gd`
- [x] Que cada objeto usable tenga su propio texto y acción, en lugar de los `match` por `kind`
- [x] Pasar a `game_state.gd` los contenedores caídos, los objetos sueltos y el de la mano
- [x] Dar un `id` de texto a objetos y mejoras, para que reordenarlos no estropee las partidas guardadas
- [x] Actualizar `CLAUDE.md` con la nueva estructura

## 1. Base sólida

- [x] Guardar y cargar la partida, con número de versión y prueba de ida y vuelta
- [x] Menú de pausa: continuar, sensibilidad del ratón, volumen y salir
- [x] Pantalla principal: continuar, partida nueva, ajustes y salir
- [x] Comienzo más rápido: los 5 primeros tirones pasan de unos 24 a 84 cm

## 2. Que se sienta bien

- [ ] Preguntar al jugador qué se hace pesado: cavar, llevar los cables o esperar la marea
- [ ] Arena que se desmorona
- [ ] Cables que vibran al tensarse
- [ ] Barco que cruje y se inclina
- [ ] Mejores sonidos

## 3. Contenedores con sorpresa

- [ ] Más objetos, algunos útiles y otros raros
- [ ] El contenedor sin número que golpea desde dentro

## 4. Excavadora (10–60 m)

- [ ] Que el campamento avance con el barco: ahora está fijo a 20 m, y la zona jugable termina a 32 m
- [ ] Etapas con su propia meta, en lugar de un único `GOAL_CM`
- [ ] Excavadora que se conduce, llena la tolva y se detiene hasta vaciarla

## 5. Remolcadores (60–180 m)

- [ ] Colocarlos y evitar que el barco gire

## 6. Cohetes y final (180–400 m)

- [ ] Montarlos y encenderlos a tiempo
- [ ] Resolver el misterio

## 7. Demo

- [ ] Arte propio
- [ ] Página de Steam
- [ ] Prueba con jugadores
