#!/usr/bin/env bash
# Detiene el laboratorio 5G en orden inverso (UE, gNB y núcleo).
# Elimina contenedores y red, pero CONSERVA los volúmenes (abonados incluidos).
set -euo pipefail

LAB_DIR="${LAB_DIR:-$HOME/Documents/practica-Docker/docker_open5gs}"
export COMPOSE_IGNORE_ORPHANS=True

cd "$LAB_DIR"

echo "1/3 Deteniendo el UE..."
docker compose -f nr-ue.yaml down
echo "2/3 Deteniendo el gNB..."
docker compose -f nr-gnb.yaml down
echo "3/3 Deteniendo el núcleo 5G..."
docker compose -f sa-deploy.yaml down

echo "Contenedores que siguen en marcha:"
docker ps --format 'table {{.Names}}\t{{.Status}}'
