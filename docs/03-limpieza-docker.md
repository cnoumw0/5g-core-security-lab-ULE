# 03. Limpieza del estado inicial de Docker

**Proyecto:** Seguridad de núcleos 5G desplegados con Docker (Open5GS + UERANSIM)   
**Fase:** Preparación (Día 1)  
**Estado:** Completado  

---

## 1. Objetivo

Partir de un entorno Docker limpio antes de desplegar el núcleo 5G. El equipo contenía contenedores, imágenes, volúmenes y una red de pruebas anteriores, ajenos a esta práctica. Si se mantuvieran, podrían mezclarse con los resultados de las herramientas de seguridad (por ejemplo, Trivy analizando imágenes que no pertenecen al estudio, o Docker Bench revisando contenedores ajenos) y dificultarían que otra persona pudiera reproducir el experimento. Antes de borrar se guardó una copia del estado inicial para dejar constancia de lo que había.

## 2. Conceptos previos

- **Contenedor detenido:** un contenedor que ya terminó su ejecución pero sigue registrado en Docker, ocupando algo de espacio. Se puede eliminar sin afectar a la imagen de la que procede.
- **Imagen:** el paquete de solo lectura con el que se crean los contenedores. Una imagen "sin contenedor asociado" no está siendo usada por ningún contenedor, ni siquiera detenido.
- **Volumen:** zona de almacenamiento gestionada por Docker, independiente del contenedor, que sirve para conservar datos aunque el contenedor se elimine. Por eso Docker no los borra al eliminar contenedores.
- **Red de Docker:** red virtual que conecta contenedores entre sí. Docker crea siempre tres por defecto: `bridge`, `host` y `none`. Cualquier otra la ha creado un usuario o un programa.
- **Caché de construcción (*build cache*):** capas intermedias que Docker guarda al construir imágenes para reutilizarlas.
- **`prune` (podar):** subcomando que elimina en bloque los elementos que no se están usando. Pide confirmación antes de ejecutar y la eliminación es irreversible.
- **`docker system df`:** muestra el espacio que ocupa Docker. La columna `ACTIVE` cuenta los elementos asociados a algún contenedor (aunque esté detenido) y `RECLAIMABLE` el espacio que se podría recuperar borrando lo que no se usa.

## 3. Estado de partida

Salida de `docker system df` antes de limpiar:

| Tipo | Total | Activos | Tamaño | Recuperable |
|---|---|---|---|---|
| Imágenes | 8 | 7 | 3,898 GB | 24,33 MB (0 %) |
| Contenedores | 10 | 0 | 51,96 MB | 51,96 MB (100 %) |
| Volúmenes locales | 6 | 5 | 72,62 kB | 0 B (0 %) |
| Caché de construcción | 0 | 0 | 0 B | 0 B |

Los 10 contenedores estaban detenidos. Las imágenes eran `hello-world`, `ubuntu`, `mikesir87/docker-socket-proxy` y cinco de `dockersamples/labspace-*`, restos de laboratorios anteriores.

> **Captura recomendada:** salida de `docker system df` antes de limpiar.
> 
>
> ![Estado de Docker antes de la limpieza](img/03-docker-antes.png)

## 4. Copia del estado inicial

Antes de borrar se guardó el listado de contenedores e imágenes en dos ficheros de texto, que forman parte de las evidencias:

```bash
docker ps -a > docker-estado-inicial-contenedores.txt
docker images > docker-estado-inicial-imagenes.txt
```

Ambos ficheros deben conservarse en la carpeta `results/` del repositorio.

## 5. Procedimiento

```bash
docker system df
docker container prune
docker image prune -a
docker builder prune
docker volume ls
docker network ls
docker ps -a
docker images
docker system df
```

| Comando | Qué hace |
|---|---|
| `docker container prune` | Elimina todos los contenedores detenidos |
| `docker image prune -a` | Elimina todas las imágenes que no tengan ningún contenedor asociado (la opción `-a` incluye las que tienen nombre, no solo las "sueltas") |
| `docker builder prune` | Elimina la caché de construcción |
| `docker volume ls` | Lista los volúmenes (solo consulta) |
| `docker network ls` | Lista las redes (solo consulta) |
| `docker ps -a` y `docker images` | Comprueban que no queda ningún contenedor ni imagen |

## 6. Resultados

- `docker container prune` eliminó **10 contenedores** y recuperó 51,96 MB.
- `docker image prune -a` eliminó **8 imágenes** y recuperó 3,898 GB.
- `docker builder prune` no tenía nada que eliminar (0 B).
- `docker ps -a` y `docker images` quedaron vacíos.

Estado tras la limpieza, según `docker system df`:

| Tipo | Total | Activos | Tamaño | Recuperable |
|---|---|---|---|---|
| Imágenes | 0 | 0 | 0 B | 0 B |
| Contenedores | 0 | 0 | 0 B | 0 B |
| Volúmenes locales | 6 | 0 | 72,62 kB | 72,62 kB (100 %) |
| Caché de construcción | 0 | 0 | 0 B | 0 B |

Volúmenes que permanecen: `data`, `labspace-content`, `labspace-socket-proxy`, `labspace_docker-creds`, `labspace_labspace-instructions` y `labspace_labspace-support`.

Redes: `bridge`, `host` y `none` (las tres por defecto) y `labspace`, que es una red creada por un laboratorio anterior.

> **Captura recomendada:** salida de `docker system df`, `docker volume ls` y `docker network ls` tras la limpieza.
> 
>
> ![Estado de Docker tras la limpieza](img/03-docker-despues.png)
> ![Estado de los volumes tras la limpieza](img/03-docker-volume.png)
> ![Estado del network tras la limpieza](img/03-docker-network.png)

## 7. Interpretación

- Tras la limpieza no queda ningún contenedor ni imagen, de modo que a partir de ahora todo lo que aparezca en Docker procederá del despliegue de la práctica.
- Al eliminar los contenedores, los 6 volúmenes pasaron de tener 5 activos a 0. Siguen ahí porque Docker no borra volúmenes al eliminar contenedores, para no perder datos.
- Cinco de los volúmenes y la red `labspace` pertenecen a un laboratorio anterior por su nombre. El volumen `data` tiene un nombre genérico, por lo que se inspeccionó antes de decidir (sección 8.1). El nombre de `labspace_docker-creds` sugería que podría contener credenciales de Docker, lo que era un motivo adicional para eliminarlo (es una deducción por el nombre, no se comprobó su contenido).
- Al terminar, Docker queda sin contenedores, imágenes, volúmenes ni redes propias, de modo que todo lo que aparezca desde ahora en los listados y en las herramientas de seguridad procederá del despliegue de la práctica.

## 8. Volúmenes y red de laboratorios anteriores

### 8.1 Inspección del volumen `data`

Primero se inspeccionó el volumen con nombre genérico para saber quién lo creó:

```bash
docker volume inspect data
```

Resultado: creado el 24-11-2026 a las 06:18 (hora local), controlador `local`, sin etiquetas (`Labels: null`) y sin opciones. Al no tener etiquetas, Docker no indica qué programa lo creó. El propietario del equipo confirmó que lo había creado él mismo mientras estudiaba Docker, por lo que no pertenece a la práctica. Su tamaño era 0 B (estaba vacío).

### 8.2 Eliminación de volúmenes y red de laboratorios anteriores

```bash
docker volume rm labspace-content labspace-socket-proxy labspace_docker-creds labspace_labspace-instructions labspace_labspace-support
docker network rm labspace
```

Docker confirmó la eliminación de los cinco volúmenes y de la red `labspace`, mostrando sus nombres.

### 8.3 Estado intermedio

```bash
docker volume ls
docker network ls
docker system df
```

| Elemento | Resultado |
|---|---|
| Volúmenes | solo `data` |
| Redes | `bridge`, `host` y `none` (las tres por defecto) |
| Imágenes | 0 (0 B) |
| Contenedores | 0 (0 B) |
| Volúmenes locales | 1 total, 0 activos, 0 B, 0 B recuperables |
| Caché de construcción | 0 (0 B) |

### 8.4 Eliminación del volumen `data`

Al no pertenecer a la práctica y estar vacío, se eliminó también:

```bash
docker volume rm data
```

Docker devolvió el nombre `data`, lo que confirma la eliminación. Con esto, el único contenido que queda en Docker son las tres redes por defecto.

> **Captura recomendada:** salida de `docker volume ls`, `docker network ls` y `docker system df` tras eliminar `data`.
>
> ![Estado final de Docker](img/03-docker-final.png)

## 9. Restauración

La eliminación es irreversible. Las imágenes pueden volver a descargarse con `docker pull` cuando se necesiten, pero los contenedores y volúmenes eliminados no pueden recuperarse. El estado inicial queda registrado en los dos ficheros de la sección 4.

## 10. Siguiente paso

Documento 04: localizar la configuración de despliegue con Docker de Open5GS, revisarla antes de ejecutarla, desplegar el núcleo con UERANSIM y registrar un equipo de usuario (UE) para obtener la línea base.