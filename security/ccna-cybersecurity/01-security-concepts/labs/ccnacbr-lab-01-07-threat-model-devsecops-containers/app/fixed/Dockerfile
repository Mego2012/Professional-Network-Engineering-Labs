# Lab 01-07: hardened image definition. Build from the app directory:
#   docker build -f fixed/Dockerfile -t lab/invoice-api:fixed .
FROM python:3.12-slim
ENV PYTHONDONTWRITEBYTECODE=1 PYTHONUNBUFFERED=1
RUN useradd --system --uid 10001 --no-create-home app && mkdir -p /data && chown app /data
WORKDIR /app
COPY fixed/requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt
COPY fixed/app.py .
COPY --chown=app seed_db.py .
USER 10001
RUN python seed_db.py
EXPOSE 8080
HEALTHCHECK --interval=30s --timeout=3s CMD python -c "import socket; socket.create_connection(('127.0.0.1', 8080), 2)" || exit 1
# Inside the container the app must listen on all container interfaces; compose publishes it on 127.0.0.1 only.
ENV BIND=0.0.0.0
CMD ["python", "app.py"]
