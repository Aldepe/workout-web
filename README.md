# workout-web

Cliente web en Flutter de [workout-api](https://github.com/Aldepe/workout-api). Permite registrar entrenos, ver el historial y consultar estadísticas semanales, récords y progreso por ejercicio.

Forma parte de un ecosistema de tres repositorios:

| Repo | Qué es |
|---|---|
| [workout-api](https://github.com/Aldepe/workout-api) | API en Django/DRF. Las decisiones de diseño de los tres repos están ahí, en `docs/decisions/` |
| **workout-web** | Este cliente |
| [workout-lab](https://github.com/Aldepe/workout-lab) | Laboratorio visual de pruebas de carga contra la API |

## Arranque

La API crea la red Docker compartida `workout-net`, así que va primero ([ADR-0019](https://github.com/Aldepe/workout-api/blob/main/docs/decisions/0019-topologia-local-red-compartida-y-modo-lab.md)).

```powershell
cd ..\workout-api; docker compose up -d --build
```

```powershell
cd ..\workout-web; docker compose up -d --build
```

Abre http://localhost:8080 y crea una cuenta.

No hace falta tener Flutter instalado: la imagen se compila con una versión fija de Flutter y se sirve con nginx ([ADR-0015](https://github.com/Aldepe/workout-api/blob/main/docs/decisions/0015-flutter-build-en-docker.md)).

## Cómo encaja con la API

- **Mismo origen.** nginx sirve la app y hace de proxy de `/api/` hacia `workout-api`. El navegador no hace CORS ni preflight ([ADR-0017](https://github.com/Aldepe/workout-api/blob/main/docs/decisions/0017-nginx-proxy-mismo-origen.md)). Con `API_UPSTREAM` se apunta a otra API sin recompilar.
- **Sesión.** Access token de 15 minutos con renovación transparente. Un interceptor encola las peticiones que reciben un `401`, renueva el token una sola vez y las reintenta. Si la renovación falla, vuelve al login.
- **Sin duplicados.** El formulario genera su `Idempotency-Key` al abrirse y la reutiliza en cada reintento, aunque se pulse dos veces o se pierda la respuesta. Un `409` (el envío anterior aún se procesa) se muestra como «guardando», no como error ([ADR-0012](https://github.com/Aldepe/workout-api/blob/main/docs/decisions/0012-idempotency-key-obligatoria.md)).
- **Paginación por cursor.** El historial guarda solo el cursor opaco de `next` y no la URL absoluta, que depende del host que vio la API ([ADR-0008](https://github.com/Aldepe/workout-api/blob/main/docs/decisions/0008-paginacion-por-cursor.md)).
- **Decimales como texto.** Los pesos se muestran tal cual llegan, como strings. Solo se convierten a número para dibujar gráficas ([ADR-0011](https://github.com/Aldepe/workout-api/blob/main/docs/decisions/0011-decimales-como-texto.md)).
- **Caché visible.** Las pantallas de estadísticas muestran si la respuesta vino de Redis (`X-Cache: HIT`) o de PostgreSQL (`MISS`).

## Estructura

Riverpod con estructura por funcionalidad ([ADR-0016](https://github.com/Aldepe/workout-api/blob/main/docs/decisions/0016-riverpod-y-estructura-por-funcionalidad.md)):

```
lib/
  core/            cliente HTTP, interceptor JWT, almacenamiento
  features/
    auth/          login, registro, estado de sesión
    workouts/      modelos, historial con scroll infinito, formulario
    stats/         semanas (barras), récords y progreso (líneas)
  ui/              tema, movimiento y navegación adaptativa, compartidos con workout-lab
assets/fonts/      DM Sans y Albert Sans empaquetadas (licencia OFL)
nginx/             plantilla de configuración del proxy
```

## Diseño

Oscuro, con un único acento azul, titulares en DM Sans y texto en Albert Sans, y botones en píldora. La navegación es un rail lateral en pantallas anchas y una barra inferior en móvil. Los ejercicios se registran en una tabla de celdas (`SERIES / REPES / KG`). Las fuentes van empaquetadas: la app no hace peticiones a terceros ([ADR-0023](https://github.com/Aldepe/workout-api/blob/main/docs/decisions/0023-sistema-visual-de-los-clientes.md)).

El movimiento sigue una sola curva (la `headline-rise` de la referencia): las pestañas cambian con una subida y un fundido, el contenido entra en cascada con contadores, los esqueletos sustituyen a los spinners y la píldora «Nuevo entreno» se transforma en el formulario. Los iconos son Lucide, y todo respeta la opción del sistema de reducir movimiento ([ADR-0024](https://github.com/Aldepe/workout-api/blob/main/docs/decisions/0024-movimiento-e-iconografia.md)).

## Tests

```powershell
docker run --rm -v "${PWD}:/app" -w /app ghcr.io/cirruslabs/flutter:3.44.0 sh -c "flutter pub get && flutter analyze && flutter test"
```
