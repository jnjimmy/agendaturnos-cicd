# Imagen del servicio AgendaTurnos
# Sitio estático servido por Nginx sobre Alpine Linux (imagen liviana).
# Se fija la versión de Nginx para que todas las construcciones sean reproducibles.
FROM nginx:1.27-alpine

LABEL org.opencontainers.image.title="agendaturnos-web" \
      org.opencontainers.image.description="Portal de información y solicitud de horas médicas (proyecto académico DevOps)" \
      org.opencontainers.image.version="1.0.0"

# Copia del contenido del sitio a la carpeta pública de Nginx
COPY src/ /usr/share/nginx/html/

# Nginx escucha en el puerto 80 dentro del contenedor (se publica como 8080 en el host)
EXPOSE 80

# Chequeo de salud: pide la ruta de verificación y confirma que responde con "ESTADO: OK".
# Si falla 3 veces seguidas, Docker marca el contenedor como "unhealthy".
HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
  CMD wget -qO- http://127.0.0.1/verificacion.html | grep -q "ESTADO: OK" || exit 1
