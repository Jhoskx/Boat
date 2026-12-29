# MEMORY.md — El barco atascado

Memoria del proyecto entre sesiones. Máximo ~50 líneas: resume o elimina lo que ya no aporte.

## Estado actual

- Prototipo jugable de 0 a 10 m: cavar, enganchar cables, esperar la marea, tirar, abrir contenedores, vender o desmontar, y mejorar.
- Duración simulada: 24 a 26 tirones, unos 40 minutos. Los 5 primeros tirones suman unos 84 cm.
- Pasos 0 y 1 de `PENDIENTES.md` terminados; falta que el usuario pruebe el paso 1.
- Pantalla principal (pedida por el usuario), pausa con Esc y guardado automático.
- Git: rama `main`, repositorio privado `https://github.com/Jhoskx/Boat.git`.

## Decisiones (y por qué)

- Nada avanza solo: el usuario descartó "Ciudad a oscuras" porque el número subía sin parar con 3 mejoras.
- El avance multiplica todos los factores: así comprar fuerza no sirve si no se prepara el resto.
- Modelo y vista, por componentes (decisión del usuario): permite probar las reglas sin gráficos y guardar desde un solo sitio.
- Contenedores y objetos viven en el modelo, no solo en la escena: si no, se perderían al guardar.
- Objetos y mejoras con identificador de texto: reordenarlos no estropeará las partidas guardadas.
- Comienzo más rápido con más fuerza base (4 cm por cable) y mejoras más suaves (+25 % por nivel), para no acortar mucho la partida.
- Partida nueva solo está en la pantalla principal, con confirmación; la pausa lleva hasta ella.
- Pausar mientras se tensa cancela el tirón: soltar E en pausa no debe darlo.
- Primero que cavar y tirar se sienta bien; después, máquinas nuevas.

## Aprendizajes y errores a evitar

- Una pared invisible impedía cavar los dos montones del fondo: al mover límites, comprobar que se llega a todo.
- Los contenedores caen al azar y uno puede tapar a otro: las pruebas no deben suponer cuál se abre.
- El orden de las vistas en `main.gd` importa: el campamento actualiza la tensión antes que el jugador y la interfaz.
- Una prueba de Godot que falla a medias se queda colgada: ponerle siempre un límite de tiempo.
- El campamento está fijo a 20 m y la zona jugable termina a 32 m: hay que hacerlo móvil antes de pasar de 10 m.
- Las pruebas usan sus propios archivos de guardado, distintos en cada ejecución, para no pisar la partida real ni estorbarse.
- Las pruebas no cubren desmontar objetos ni llegar a los 10 m dentro del juego.

## Migración de datos

- Formato actual: versión 1. Sin migraciones todavía.

## Próximos pasos

- Paso 2: que cavar y tirar se sienta bien.
- Preguntar al usuario qué se hace pesado: cavar, llevar los cables o esperar la marea.
- Lista completa en `PENDIENTES.md`.
