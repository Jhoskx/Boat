# MEMORY.md — El barco atascado

Memoria del proyecto entre sesiones. Máximo ~50 líneas: resume o elimina lo que ya no aporte.

## Estado actual

- Prototipo jugable de 0 a 10 m: cavar, enganchar cables, esperar la marea, tirar, abrir contenedores, vender o desmontar, y mejorar.
- Duración simulada: 27 a 31 tirones, unos 45 a 50 minutos. Los 5 primeros tirones suman solo unos 24 cm.
- Paso 0 de `PENDIENTES.md` terminado: código separado en `model/`, `view/`, `support/` y `tests/`.
- La partida no se guarda: al cerrar se empieza de cero.
- Git: rama `main`, origen `https://github.com/Jhoskx/Boat.git`.

## Decisiones (y por qué)

- Nada avanza solo: el usuario descartó "Ciudad a oscuras" porque el número subía sin parar con 3 mejoras.
- El avance multiplica todos los factores: así comprar fuerza no sirve si no se prepara el resto.
- Modelo y vista, por componentes (decisión del usuario): permite probar las reglas sin gráficos y guardar desde un solo sitio.
- Contenedores y objetos viven en el modelo, no solo en la escena: si no, se perderían al guardar.
- Objetos y mejoras con identificador de texto: reordenarlos no estropeará las partidas guardadas.
- Primero que cavar y tirar se sienta bien; después, máquinas nuevas.

## Aprendizajes y errores a evitar

- Una pared invisible impedía cavar los dos montones del fondo: al mover límites, comprobar que se llega a todo.
- Los contenedores caen al azar y uno puede tapar a otro: las pruebas no deben suponer cuál se abre.
- El orden de las vistas en `main.gd` importa: el campamento actualiza la tensión antes que el jugador y la interfaz.
- Una prueba de Godot que falla a medias se queda colgada: ponerle siempre un límite de tiempo.
- El campamento está fijo a 20 m y la zona jugable termina a 32 m: hay que hacerlo móvil antes de pasar de 10 m.
- Las pruebas no cubren desmontar objetos ni llegar a los 10 m dentro del juego.

## Migración de datos

- (vacío por ahora: todavía no hay partidas guardadas)

## Próximos pasos

- Paso 1: guardar la partida, menú de pausa y comienzo más rápido.
- Preguntar al usuario qué se hace pesado: cavar, llevar los cables o esperar la marea.
- Lista completa en `PENDIENTES.md`.
