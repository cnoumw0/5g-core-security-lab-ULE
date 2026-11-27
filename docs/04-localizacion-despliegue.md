# 04. Localización, despliegue y línea base de Open5GS con UERANSIM

**Fecha:** 27/11/2026
**Fase:** Despliegue y línea base
**Estado:** completado

## 1. Objetivo
Ejecutar en contenedores Docker una red 5G de laboratorio (el núcleo Open5GS y, con UERANSIM, una estación base y un teléfono simulados) y demostrar que funciona antes de analizar su seguridad. Esta situación inicial comprobada se llama **línea base** y servirá para comparar: después de cada prueba o mejora se verificará que la red sigue haciendo lo mismo.

## 2. Conceptos previos
| Término | Definición |
|---|---|
| Imagen | Paquete con programas y ficheros a partir del cual se crean contenedores (`docker_open5gs`) |
| Contenedor | Imagen en funcionamiento, aislada del resto del equipo, aunque comparte su kernel (`amf`) |
| Dockerfile | Instrucciones para construir una imagen (`base/Dockerfile`) |
| Fichero Compose | Fichero YAML que describe contenedores, redes, permisos y carpetas (`sa-deploy.yaml`) |
| Núcleo 5G | Conjunto de funciones que gestionan la red |
| gNB / UE | Estación base 5G / teléfono del usuario |
| Sesión PDU | Conexión de datos del teléfono |
| Abonado, IMSI | Usuario autorizado y número que lo identifica |
| K, OP | Claves secretas para autenticar al abonado |
| DNN o APN | Nombre de la red de datos (`internet`) |
| Porción de red (slice, SST) | Red lógica separada dentro de la red 5G |
| NGAP | Protocolo de señalización entre gNB y AMF (puerto SCTP 38412) |
| GTP-U | Protocolo que transporta los datos del usuario entre gNB y UPF (puerto UDP 2152) |
| PFCP | Protocolo con el que el SMF da instrucciones al UPF |
| Capability | Permiso concreto del kernel (`NET_ADMIN`: administrar la red) |
| Modo privilegiado | Concede al contenedor todas las capabilities y acceso a los dispositivos |
| pcap | Fichero con paquetes de red grabados |

### Contenedores y funciones
| Contenedor | Función |
|---|---|
| nrf | Directorio donde las funciones se registran y se encuentran |
| scp | Intermediario de las comunicaciones entre funciones |
| amf | Registro y movilidad del teléfono |
| smf | Gestión de las sesiones de datos |
| upf | Transporte de los datos del usuario |
| ausf | Autenticación del abonado |
| udm | Gestión de la información del abonado |
| udr | Acceso a los datos de la base de datos |
| pcf | Políticas de la conexión |
| bsf | Relaciona cada sesión con su PCF |
| nssf | Selección de la porción de red |
| mongo | Base de datos MongoDB de abonados |
| webui | Página web de administración de abonados |
| metrics | Recogida de métricas (datos numéricos de funcionamiento) |
| grafana | Paneles con gráficas |
| nr_gnb / nr_ue | Estación base y teléfono simulados |

## 3. Estado de partida
- Fedora 44, kernel 7.3.5, Docker 29.10.1, Compose v5.8.0, 16 CPUs, 11 GiB de RAM, SELinux Enforcing, cgroups v2, `ip_forward = 1`.
- Docker sin contenedores, imágenes, volúmenes ni redes propias.
- Red del equipo: `10.130.32.0/21`, dirección `10.130.34.108` (asignada automáticamente; puede cambiar).

## 4. Procedimiento
Las órdenes se ejecutan en `~/Documents/practica-Docker/docker_open5gs`. En ellas se usa esta variable, que hay que definir en cada terminal nueva:

```bash
R=~/Documents/practica-Docker/5g-core-security-lab-ULE/results
```

Símbolos habituales: `>` guarda la salida en un fichero; `2>&1` añade los mensajes de error; `| tee fichero` muestra la salida y la guarda; `clear` limpia la pantalla.

### 4.1. Descargar el proyecto
```bash
cd ~/Documents/practica-Docker
git clone https://github.com/herlesupreeth/docker_open5gs.git
cd docker_open5gs
git log -1 --format='commit %H%nfecha %cs%nasunto %s'
ls
```
`git clone` descarga el proyecto; `git log -1` muestra el último commit (identificador exacto de la versión); `ls` lista los ficheros.

![Descarga](img/04-clonado.png)

### 4.2. Revisar antes de ejecutar
```bash
cat nr-ue.yaml
cat .env
cat base/Dockerfile
cat ueransim/Dockerfile
grep -nE -A2 'privileged|cap_add|devices|sysctls|network_mode|pid:|security_opt|ports:' sa-deploy.yaml nr-gnb.yaml nr-ue.yaml
grep -nE '/etc/|docker\.sock' sa-deploy.yaml nr-gnb.yaml nr-ue.yaml
```
`cat` muestra ficheros; `grep` busca texto (`-n` número de línea, `-E` varias palabras, `-A2` dos líneas más).

![Permisos y puertos originales](img/04-revision-permisos.png)

### 4.3. Ajustar la dirección del equipo
```bash
hostname -I
ip route
cp .env .env.original
nano .env
git diff .env
```
Se comprobó que las redes del laboratorio no coinciden con la del equipo, se copió `.env` y se cambió `DOCKER_HOST_IP=192.168.1.223` por `DOCKER_HOST_IP=10.130.34.108`.

### 4.4. Construir y descargar las imágenes
Se decidió construir las imágenes principales en el equipo para saber con qué instrucciones se crean.
```bash
docker build -t docker_open5gs ./base 2>&1 | tee $R/04-build-base.log
docker run --rm docker_open5gs /open5gs/install/bin/open5gs-amfd -v
docker build -t docker_ueransim ./ueransim 2>&1 | tee $R/04-build-ueransim.log
docker compose -f sa-deploy.yaml build 2>&1 | tee $R/04-build-compose.log
docker compose -f sa-deploy.yaml pull mongo grafana
docker image ls --digests > $R/04-imagenes.txt
docker run --rm docker_open5gs /open5gs/install/bin/open5gs-amfd -v > $R/04-version-open5gs.txt
cat $R/04-imagenes.txt $R/04-version-open5gs.txt
```
`-t` da nombre a la imagen; `--rm` borra el contenedor temporal al terminar; `build` construye; `pull` descarga; `--digests` muestra el identificador del contenido.

![Imagen Open5GS](img/04-imagen-open5gs.png)
![Versión](img/04-version-open5gs.png)
![Inventario de imágenes](img/04-imagenes-completas.png)

### 4.5. Limitar los puertos publicados
Antes de arrancar se restringieron los puertos al propio equipo (`127.0.0.1`).
```bash
cp sa-deploy.yaml sa-deploy.yaml.original
sed -i 's|"9999:9999/tcp"|"127.0.0.1:9999:9999/tcp"|' sa-deploy.yaml
sed -i 's|"${METRICS_BIND_PORT}:${METRICS_BIND_PORT}/tcp"|"127.0.0.1:${METRICS_BIND_PORT}:${METRICS_BIND_PORT}/tcp"|' sa-deploy.yaml
sed -i 's|"3000:3000/tcp"|"127.0.0.1:3000:3000/tcp"|' sa-deploy.yaml
git diff sa-deploy.yaml | cat
git diff sa-deploy.yaml > $R/04-cambios-sa-deploy.diff
docker compose -f sa-deploy.yaml config | grep -n -B3 -A1 'published'
```
`sed -i 's|antiguo|nuevo|'` sustituye texto en el fichero; `git diff` muestra los cambios; `config` muestra la configuración interpretada sin arrancar nada.

![Puertos limitados](img/04-puertos-limitados.png)

### 4.6. Arrancar el núcleo
```bash
docker compose -f sa-deploy.yaml up -d
docker compose -f sa-deploy.yaml ps -a --format 'table {{.Name}}\t{{.State}}\t{{.Status}}'
docker compose -f sa-deploy.yaml logs --no-color > $R/04-logs-nucleo.log
grep -E 'ERROR|FATAL' $R/04-logs-nucleo.log
docker logs amf 2>&1 | grep -i ngap
docker logs --tail 20 upf
```
`-f` indica el fichero; `up -d` crea y arranca en segundo plano; `ps -a` lista contenedores; `logs` muestra sus mensajes.

![Núcleo en marcha](img/04-nucleo-en-marcha.png)

### 4.7. Registrar el abonado
```bash
grep -rn -iE -A3 'opType|apn|nssai' ueransim/
```
En `http://localhost:9999` (usuario `admin`, contraseña `1423`), apartado *Subscriber*, botón `+`:

| Campo | Valor de ejemplo del proyecto |
|---|---|
| IMSI | 001011234567895 |
| K | 8baf473f2f8fd09487cccbd7097c6862 |
| Tipo de clave | OP |
| OP | 11111111111111111111111111111111 |
| AMF (campo de autenticación) | 8000 |
| SST / SD | 1 / vacío |
| DNN/APN | internet |

Comprobación en la base de datos:
```bash
docker exec mongo mongosh open5gs --quiet --eval 'db.subscribers.find({}, {_id:0, imsi:1, security:1, slice:1}).toArray()'
```
`docker exec` ejecuta una orden dentro de un contenedor; `mongosh` es la terminal de MongoDB. La consulta solo lee.

![Abonado 0](img/04-webui-abonado-0.png)
![Abonado 1](img/04-webui-abonado-1.png)
![Abonado 2](img/04-webui-abonado-2.png)
![Abonado 3](img/04-webui-abonado-3.png)
![Consulta a MongoDB](img/04-mongo-abonado.png)

### 4.8. Arrancar el gNB y el UE
```bash
docker compose -f nr-gnb.yaml up -d
docker logs nr_gnb
docker logs --tail 10 amf
docker compose -f nr-ue.yaml up -d
docker logs nr_ue
docker logs --tail 25 amf
docker logs --tail 15 smf
```
`--tail N` muestra las últimas N líneas. No se debe usar `--remove-orphans`: eliminaría los contenedores del núcleo.

![gNB conectado](img/04-gnb-conectado.png)
![UE registrado](img/04-ue-registrado.png)
![Sesión en el núcleo](img/04-nucleo-sesion.png)

### 4.9. Probar el tráfico (línea base)
```bash
docker exec nr_ue ip addr show uesimtun0 | tee $R/04-ue-interfaz.txt
docker exec upf ifconfig ogstun | tee $R/04-upf-antes.txt
docker exec nr_ue ping -I uesimtun0 -c 4 192.168.100.1 | tee $R/04-ping-upf.txt
docker exec nr_ue ping -I uesimtun0 -c 4 8.8.8.8 | tee $R/04-ping-internet.txt
docker exec upf ifconfig ogstun | tee $R/04-upf-despues.txt
```
`uesimtun0` es la interfaz de datos del teléfono y `ogstun` la del UPF; `ping -I` elige la interfaz de salida y `-c 4` envía cuatro mensajes.

![Tráfico](img/04-linea-base-trafico.png)

### 4.10. Capturar tráfico 5G
Terminal 1:
```bash
R=~/Documents/practica-Docker/5g-core-security-lab-ULE/results
BR=br-$(docker network inspect docker_open5gs_default -f '{{.Id}}' | cut -c1-12)
echo $BR
sudo tcpdump -i $BR -U -w - > $R/04-linea-base.pcap
```
Terminal 2:
```bash
docker compose -f nr-ue.yaml restart
sleep 15
docker exec nr_ue ping -I uesimtun0 -c 4 8.8.8.8
```
Después se detiene la terminal 1 con `Ctrl+C`. `BR` es la interfaz puente de la red de contenedores; `sudo` ejecuta como administrador; `-i` elige interfaz; `-U -w -` escribe los paquetes a medida que llegan.

![Captura, terminal 1](img/04-captura-pcap-1.png)
![Captura, terminal 2](img/04-captura-pcap-2.png)

### 4.11. Guardar y comprobar evidencias
```bash
docker compose -f sa-deploy.yaml logs --no-color >| $R/04-logs-nucleo.log
docker logs nr_gnb >| $R/04-logs-gnb.log 2>&1
docker logs nr_ue >| $R/04-logs-ue.log 2>&1
docker ps --format 'table {{.Names}}\t{{.Image}}\t{{.Status}}' >| $R/04-contenedores.txt
ls -lh $R
tcpdump -nn -r $R/04-linea-base.pcap 'sctp port 38412' 2>/dev/null | wc -l
tcpdump -nn -r $R/04-linea-base.pcap 'udp port 2152' 2>/dev/null | wc -l
```
`>|` permite sustituir un fichero existente; `-r` lee una captura; `-nn` muestra números en lugar de nombres; `2>/dev/null` oculta mensajes informativos; `wc -l` cuenta líneas.

![Evidencias](img/04-evidencias.png)

### 4.12. Arrancar y detener con scripts
Un **script** es un fichero con órdenes que se ejecutan una tras otra. En `scripts/` del repositorio hay dos:

```bash
cd ~/Documents/practica-Docker/5g-core-security-lab-ULE
chmod +x scripts/*.sh
./scripts/iniciar-laboratorio.sh
./scripts/detener-laboratorio.sh
```
`chmod +x` concede permiso de ejecución. El script de inicio arranca núcleo, gNB y UE, espera el mensaje de éxito de cada fase y termina con un `ping`. El de parada actúa en orden inverso y conserva los volúmenes. Ambos suponen que el proyecto está en `~/Documents/practica-Docker/docker_open5gs`; para otra ruta se define `LAB_DIR`.

![Script de parada](img/04-scripts-detener.png)
![Script de inicio](img/04-scripts-iniciar.png)

**Prueba de los scripts (27/11/2026, hacia las 18:00):** el de parada eliminó los 17 contenedores y la red, y la lista final quedó vacía. El de inicio mostró las tres líneas `Correcto`, el UE obtuvo la dirección 192.168.100.2 y el `ping` a 8.8.8.8 terminó con 4/4 respuestas (media 66,855 ms; entre 12,711 y 158,836 ms). El registro correcto tras recrear los contenedores indica que el abonado se conservó en el volumen. La parada de la mayoría de contenedores tardó unos 10 s, que es el plazo de espera predeterminado de Docker antes de forzar el cierre.

### 4.13. Cambio de red
La dirección del equipo cambia al conectarse a otra red. En el commit utilizado, la búsqueda `grep -rn 'DOCKER_HOST_IP' . --exclude-dir=.git --exclude='*.md'` solo encuentra la variable en ficheros `.env`, en el despliegue 4G VoWiFi y en la configuración DNS de IMS; no en `sa-deploy.yaml`, `nr-gnb.yaml` ni `nr-ue.yaml`. Por tanto, no es necesario actualizarla para este laboratorio. Conviene comprobar con `ip route` que la nueva red no use `172.22.0.0/24` ni `192.168.100.0/24`.

## 5. Resultado

### 5.1. Versiones
- Proyecto: herlesupreeth/docker_open5gs (licencia BSD de 2 cláusulas), commit `da68435950ae1a761e5d812aace5b6281b855da2` (14/11/2026)
- Open5GS `v2.8.0-48-gf87da61` (commit `f87da618b5896f57c3a2bacc7e011974403c4d28`)
- UERANSIM v3.2.6

| Imagen | Origen | ID | Tamaño |
|---|---|---|---|
| docker_open5gs:latest | construida | 080b6abe70df | 2,2 GB |
| docker_ueransim:latest | construida | ecae89d9b74a | 311 MB |
| docker_metrics:latest | construida | 1c00626d5f66 | 936 MB |
| mongo:6.0 | descargada | 8b6d8f5bbedb | 1,1 GB |
| grafana/grafana:11.3.0 | descargada | a0f881232a6f | 643 MB |

Los digests completos están en `results/04-imagenes.txt`.

### 5.2. Línea base
| Comprobación | Resultado |
|---|---|
| Núcleo | 15 contenedores en `running`; la búsqueda de `ERROR` y `FATAL` a las 17:02 no mostró líneas |
| Puertos | 3000, 9090 y 9999 en `127.0.0.1` según `config` |
| gNB | `NG Setup procedure is successful`; AMF: 1 gNB |
| Registro del UE | `Initial Registration is successful` |
| Sesión PDU | correcta, `uesimtun0` con 192.168.100.2 |
| Tiempo desde el primer mensaje del UE hasta la interfaz activa | unos 0,27 s (17:25:22.031 a 17:25:22.301) |
| Ping al UPF | 4/4, media 1,176 ms |
| Ping a 8.8.8.8 | 4/4, media 33,629 ms |
| ogstun RX | 0 a 8 paquetes (672 bytes) |
| ogstun TX | 10 a 18 paquetes (480 a 1152 bytes) |
| Tras reiniciar el UE | nueva dirección 192.168.100.3; ping 4/4, media 27,954 ms |
| Captura | 2804 paquetes, 0 descartados por el kernel; 46 NGAP y 8 GTP-U |

## 6. Interpretación

### 6.1. Funcionamiento
La red registra al teléfono, crea su sesión y transporta datos. El aumento de 8 paquetes y 672 bytes en cada sentido coincide con los dos `ping` (8 mensajes de 84 bytes), lo que indica que pasaron por el UPF. Los 8 paquetes GTP-U de la captura son coherentes con 4 peticiones y 4 respuestas.

En el primer registro apareció `Authentication Failure due to SQN out of range`. El SQN es un contador contra la repetición de peticiones; el abonado era nuevo, se resincronizó y el segundo intento tuvo éxito.

### 6.2. Observaciones preliminares de seguridad
Todavía no se ha evaluado su impacto.

| Observación | Cómo se obtuvo | Pendiente |
|---|---|---|
| upf, nr_gnb y nr_ue privilegiados y con `NET_ADMIN` | Lectura de los Compose | Comprobar en ejecución y probar con menos permisos |
| Puertos 9999, 9090 y 3000 publicados en todas las interfaces en la configuración original | Lectura del Compose | Corregido antes de arrancar |
| Contraseñas de ejemplo (WebUI y Grafana) | Documentación del proyecto y `.env`; acceso a WebUI comprobado | Comprobar Grafana |
| Claves del abonado en texto claro | `.env` y base de datos | Análisis con Trivy |
| MongoDB entrega las claves sin autenticación desde dentro de su contenedor | `docker exec` (requiere permiso para usar Docker) | Probar el acceso por red desde otro contenedor |
| Dockerfiles revisados sin instrucción `USER` | Lectura | Comprobar el usuario de los procesos |
| Imagen base, paquetes y `click` sin versión exacta | Lectura | Valorar la reproducibilidad |
| Cifrado nulo de la señalización NAS (`ciphering[0]`) | Registro del UE | Revisar configuración del AMF y la captura |
| SUCI con esquema nulo (IMSI no oculto) | Registro del AMF | Revisar la captura |

## 7. Restauración
```bash
cd ~/Documents/practica-Docker/docker_open5gs
docker compose -f nr-ue.yaml down
docker compose -f nr-gnb.yaml down
docker compose -f sa-deploy.yaml down
```
`down` elimina contenedores (y la red, al ejecutar el del núcleo), pero conserva los volúmenes, entre ellos el de abonados. Para borrar también los datos: `docker compose -f sa-deploy.yaml down -v`. Para recuperar los ficheros originales: `git checkout -- sa-deploy.yaml .env` (descarta los dos cambios).

Para volver a arrancar, en este orden: `sa-deploy.yaml`, `nr-gnb.yaml` y `nr-ue.yaml`, cada uno con `up -d`.

## 8. Problemas encontrados y solución
| Problema | Explicación y solución |
|---|---|
| `git diff` se quedó en `(END)` | Es un visor; se sale con `q` |
| Aviso de contenedores huérfanos | Los ficheros comparten proyecto Compose; es esperado |
| Fallo de autenticación por SQN | Resincronización automática |
| `cannot overwrite existing file` | La terminal impide que `>` sustituya ficheros (opción `noclobber`); se usa `>|` |

## 9. Siguiente paso
Analizar la línea base, sin actividad maliciosa, con Docker Bench for Security, Trivy (incluido el SBOM) y Falco.

**Para reproducir el trabajo** son necesarios el commit indicado y los dos cambios descritos en 4.3 y 4.5.
