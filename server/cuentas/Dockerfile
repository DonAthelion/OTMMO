FROM python:3.12.12-slim
RUN pip install --no-cache-dir PyMySQL==1.2.3 argon2-cffi==23.1.0
COPY cuentas.py /app/cuentas.py
USER nobody
CMD ["python", "-u", "/app/cuentas.py"]
