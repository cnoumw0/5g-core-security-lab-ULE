#!/usr/bin/env bash
# Arranca el laboratorio 5G en orden (núcleo, gNB y UE) y comprueba cada fase.
# Si el proyecto está en otra carpeta: LAB_DIR=/ruta ./iniciar-laboratorio.sh
set -euo pipefail

LAB_DIR="${LAB_DIR:-$HOME/Documents/practica-Docker/docker_open5gs}"
export COMPOSE_IGNORE_ORPHANS=True   # oculta el aviso esperado de contenedores huérfanos

# Espera hasta 60 segundos a que un contenedor escriba un texto en sus registros
esperar() {
  local contenedor="$1" texto="$2"
  for _ in $(seq 1 60); do
    if docker logs "$contenedor" 2>&1 | grep -F "$texto" >/dev/null; then
      echo "  Correcto: $contenedor -> $texto"
      return 0
    fi
    sleep 1
  done
  echo "  ERROR: $contenedor no ha mostrado '$texto'. Revisa: docker logs $contenedor" >&2
  return 1
}

cd "$LAB_DIR"

echo "1/4 Arrancando el núcleo 5G..."
docker compose -f sa-deploy.yaml up -d
esperar amf "ngap_server()"
sleep 15   # margen para que las demás funciones se registren

echo "2/4 Arrancando el gNB..."
docker compose -f nr-gnb.yaml up -d
esperar nr_gnb "NG Setup procedure is successful"

echo "3/4 Arrancando el UE..."
docker compose -f nr-ue.yaml up -d
esperar nr_ue "TUN interface"

echo "4/4 Probando el tráfico de datos..."
docker exec nr_ue ping -I uesimtun0 -c 4 8.8.8.8

echo "Laboratorio en marcha. WebUI: http://localhost:9999"
