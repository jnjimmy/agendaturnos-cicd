# AgendaTurnos · Pipeline CI/CD con GitHub Actions, Docker y Nginx

Portal web estático de información y solicitud de horas médicas para una red de centros de atención ambulatoria. Muestra especialidades, horarios simulados, un formulario de solicitud **no funcional** y el estado general del servicio. Se sirve con **Nginx** dentro de un contenedor **Docker**, se ejecuta en local en el puerto **8080** y tiene un pipeline **CI/CD** en **GitHub Actions** con los jobs `build`, `test` y `deploy` (este último es un despliegue simulado).

> Proyecto académico (IACC · DevOps · Unidad 3). No tiene API, base de datos ni publicación externa. No contiene credenciales ni datos personales.

## Estructura

```
agendaturnos/
├── src/
│   ├── index.html            # Portal: especialidades, horarios, formulario y estado
│   ├── styles.css            # Estilos
│   └── verificacion.html     # Ruta de verificación del servicio ("ESTADO: OK")
├── .github/workflows/
│   └── ci-cd.yml             # Pipeline build -> test -> deploy (comentado)
├── evidencias/
│   ├── pipeline/             # Capturas de GitHub Actions
│   ├── despliegue/           # compose up / ps, navegador, verificacion.html
│   ├── logs/                 # docker logs
│   └── metricas/             # docker stats --no-stream
├── scripts/
│   └── evidencias-local.ps1  # Ejecuta y guarda toda la evidencia local (Windows)
├── Dockerfile                # Imagen nginx:1.27-alpine + HEALTHCHECK
├── compose.yaml              # Servicio "agendaturnos" publicado en 8080
├── .dockerignore
├── .gitignore
└── README.md
```

## Requisitos

- Docker Desktop (con Docker Compose v2)
- Git
- Navegador web

## Ejecución local

```bash
git clone https://github.com/<usuario>/agendaturnos-cicd.git
cd agendaturnos-cicd

docker compose up -d --build     # construye la imagen y levanta el contenedor
docker compose ps                # STATUS debe pasar a "Up ... (healthy)" en ~30 s
```

- Portal: <http://localhost:8080>
- Verificación del servicio: <http://localhost:8080/verificacion.html> → debe mostrar `ESTADO: OK`

Para detener y eliminar el contenedor:

```bash
docker compose down
```

## Pipeline CI/CD (`.github/workflows/ci-cd.yml`)

| Job | Cuándo corre | Qué valida | Qué lo detiene |
|---|---|---|---|
| `build` | push a `main`, pull request a `main`, ejecución manual | Archivos obligatorios, sintaxis de `compose.yaml`, construcción de la imagen; exporta la imagen como artefacto | Falta un archivo, error en `compose.yaml` o en el `docker build` |
| `test` | Después de `build` (`needs: build`) | Página principal 200 con sus 4 secciones, `styles.css` 200, `verificacion.html` 200 con `ESTADO: OK`, ruta inexistente 404 | Cualquier código HTTP o contenido distinto al esperado |
| `deploy` | Después de `test` (`needs: test`) y **solo** en push a `main` | `docker compose up -d`, `docker compose ps`, estado `healthy`, consulta a `verificacion.html`, logs y métricas, `docker compose down` | Contenedor `unhealthy`, tiempo de espera agotado o verificación sin `ESTADO: OK` |

En un pull request, `deploy` aparece como **skipped**: la condición `if` solo lo permite en un push a `main`.

## Evidencia local automatizada (Windows / PowerShell)

Con Docker Desktop abierto, desde la raíz del proyecto:

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\evidencias-local.ps1
```

El script levanta el servicio, espera el estado `healthy`, toma tres mediciones de `docker stats --no-stream` (recién iniciado, tras 20 solicitudes y tras 120 s de reposo), hace los accesos controlados (`/`, `/verificacion.html` y una ruta inexistente), muestra `docker logs` y termina con `docker compose down`. Cada salida queda en `evidencias/` con su hora local.

## Comandos de monitoreo usados en el informe

El contenedor se llama `agendaturnos` (definido en `compose.yaml`).

```bash
docker logs agendaturnos
docker stats --no-stream
```

**20 solicitudes a la página principal**

PowerShell (Windows):
```powershell
1..20 | ForEach-Object { curl.exe -s -o NUL -w "%{http_code}`n" http://localhost:8080/ }
```
Bash (Linux/macOS/Git Bash):
```bash
for i in $(seq 1 20); do curl -s -o /dev/null -w "%{http_code}\n" http://localhost:8080/; done
```

**Accesos controlados (página principal, verificación y ruta inexistente)**

PowerShell:
```powershell
curl.exe -s -o NUL -w "/ -> %{http_code}`n" http://localhost:8080/
curl.exe -s -o NUL -w "/verificacion.html -> %{http_code}`n" http://localhost:8080/verificacion.html
curl.exe -s -o NUL -w "/ruta-inexistente -> %{http_code}`n" http://localhost:8080/ruta-inexistente
```
Bash:
```bash
curl -s -o /dev/null -w "/ -> %{http_code}\n" http://localhost:8080/
curl -s -o /dev/null -w "/verificacion.html -> %{http_code}\n" http://localhost:8080/verificacion.html
curl -s -o /dev/null -w "/ruta-inexistente -> %{http_code}\n" http://localhost:8080/ruta-inexistente
```

> Nota: el `HEALTHCHECK` del Dockerfile consulta `verificacion.html` cada 30 segundos desde dentro del contenedor (`127.0.0.1`, agente `Wget`). Esas líneas aparecen en `docker logs` y se distinguen de las solicitudes externas.

## Seguridad

- El repositorio no contiene tokens, claves ni archivos `.env` (excluidos en `.gitignore`).
- El formulario está deshabilitado y no envía ni almacena datos.
- El workflow usa permisos mínimos (`contents: read`).
