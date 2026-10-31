# Servicio de fotos del juego (server/fotos/fotos.py). Sin secretos en la imagen: la BD llega por variables de entorno.
FROM python:3.12.12-slim
RUN pip install --no-cache-dir PyMySQL==1.2.3 Pillow==12.2.0
COPY fotos.py /app/fotos.py
# uid fijo para el volumen /var/lib/otmmo-fotos (install -d -o 65534 -g 65534 en el host)
USER nobody
CMD ["python", "-u", "/app/fotos.py"]
