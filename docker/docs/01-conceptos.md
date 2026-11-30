# 01. Imágenes y contenedores: conceptos y órdenes básicas

**Fecha:** 30/11/2026
**Fase:** Bloque A (aprendizaje de Docker y su seguridad), parte 1.1
**Estado:** completado

## 1. Objetivo
Comprender qué son una imagen y un contenedor y practicar las órdenes básicas para descargarlos, crearlos, comprobarlos y borrarlos. Es el paso previo para analizar la seguridad de los contenedores: es necesario saber de qué imagen procede cada uno, con qué usuario se ejecuta y qué permisos tiene.

## 2. Conceptos previos
| Término | Definición | Ejemplo |
|---|---|---|
| Anfitrión | Equipo en el que se ejecuta Docker | Equipo con Fedora 44 |
| Cliente | Programa que recibe las órdenes escritas en la terminal | `docker` |
| Daemon | Programa en segundo plano que realiza el trabajo | `dockerd` |
| Imagen | Paquete de solo lectura a partir del cual se crean contenedores | `alpine:latest` |
| Contenedor | Instancia de una imagen, que se puede arrancar, detener y borrar | `primer-alpine` |
| Registro | Servidor que almacena imágenes | Docker Hub |
| Etiqueta | Nombre que señala una versión de una imagen | `3.23` |
| Digest | Código que identifica el contenido exacto de una imagen | `sha256:f59abe65...` |
| Código de salida | Número que deja un programa al terminar; `0` indica que no hubo errores | `Exited (0)` |
| root | Usuario administrador de Linux, con el número 0 | `uid=0(root)` |
| Modo privilegiado | Concede al contenedor todos los permisos de administrador del kernel y acceso a los dispositivos | `--privileged` |

## 3. Estado de partida
- Fedora 44. Docker 29.10.1 (cliente y daemon), API 1.57, containerd v2.4.2, runc 1.5.3.
- Imágenes existentes, del laboratorio 5G: `docker_open5gs`, `docker_ueransim`, `docker_metrics`, `mongo:6.0` y `grafana/grafana:11.3.0`.
- Ningún contenedor, ni en ejecución ni detenido.

## 4. Procedimiento

### 4.1. Comprobar el cliente y el daemon
```bash
docker version
```
Muestra la versión del cliente y la del daemon. Solo lee información.

![Versión de Docker](img/01-conceptos/version-docker.png)

### 4.2. Crear la estructura de carpetas
```bash
cd ~/Documents/practica-Docker/5g-core-security-lab-ULE
mkdir -p docker/docs/img/01-conceptos docker/labs docker/scripts docker/results
touch docker/README.md docker/docs/img/01-conceptos/.gitkeep docker/labs/.gitkeep docker/scripts/.gitkeep docker/results/.gitkeep
find docker | sort
git status --untracked-files=all
```
`mkdir -p` crea las carpetas, incluidas las intermedias; `touch` crea ficheros vacíos; `find` lista el contenido y `sort` lo ordena; `git status` muestra los cambios sin guardarlos. Git no guarda carpetas vacías, por lo que se añade un fichero `.gitkeep`, cuyo nombre es una costumbre.

![Estructura](img/01-conceptos/estructura.png)

Después se eliminó el `.gitkeep` innecesario y se guardaron los cambios:
```bash
rm docker/docs/img/01-conceptos/.gitkeep
git add docker/
git commit -m "Crea la estructura del bloque de Docker"
git push
```
`git add` prepara los ficheros, `git commit -m` los guarda con un mensaje y `git push` los envía a GitHub.

### 4.3. Anotar el estado de partida
```bash
docker image ls
docker ps -a
```
La primera orden lista las imágenes; la segunda, todos los contenedores (`-a` incluye los detenidos).

![Estado inicial](img/01-conceptos/estado-inicial.png)

### 4.4. Descargar una imagen
```bash
docker pull alpine
docker image ls
```
`docker pull` descarga la imagen sin crear contenedores. Al no indicar etiqueta se usa `latest`.

![Descarga](img/01-conceptos/descarga-alpine.png)

### 4.5. Crear y arrancar un contenedor
```bash
docker run --name primer-alpine alpine cat /etc/os-release
docker ps
docker ps -a
```
`docker run` crea y arranca un contenedor; `--name` le pone nombre; lo escrito después de la imagen es la orden que se ejecuta dentro. `cat /etc/os-release` muestra los datos de la distribución.

![Primer contenedor](img/01-conceptos/primer-contenedor.png)

### 4.6. Inspeccionar el contenedor
```bash
docker inspect primer-alpine > docker/results/01-inspect-primer-alpine.json
head -n 30 docker/results/01-inspect-primer-alpine.json
docker inspect --format 'Estado: {{.State.Status}} | Código: {{.State.ExitCode}}' primer-alpine
docker inspect --format 'Imagen: {{.Config.Image}} | Orden: {{.Config.Cmd}} | Usuario: "{{.Config.User}}"' primer-alpine
docker inspect --format 'Privilegiado: {{.HostConfig.Privileged}} | Red: {{.HostConfig.NetworkMode}}' primer-alpine
```
`docker inspect` devuelve los datos en formato JSON; `>` los guarda en un fichero; `head -n 30` muestra las 30 primeras líneas; `--format` selecciona datos concretos.

![Inspección](img/01-conceptos/inspeccion.png)

### 4.7. Comprobar el usuario
```bash
docker run --rm alpine id
docker ps -a
```
`--rm` borra el contenedor cuando termina; `id` muestra el usuario y sus grupos.

![Usuario](img/01-conceptos/usuario-root.png)

### 4.8. Borrar contenedores
```bash
docker image rm alpine
docker rm primer-alpine prueba
docker ps -a
docker image ls
```
`docker image rm` borra imágenes y `docker rm` borra contenedores. La primera orden falló, como se esperaba, porque un contenedor usaba la imagen.

![Borrado](img/01-conceptos/borrar-contenedores.png)

### 4.9. Ejercicios
**Ejercicio 1. Descargar una versión concreta**
```bash
docker pull alpine:3.23
docker image ls
```
![Ejercicio 1](img/01-conceptos/ejercicio-1.png)

**Ejercicio 2. Crear y arrancar un contenedor con nombre**
```bash
docker run --name ejercicio-version alpine:3.23 cat /etc/os-release
```
Como prueba adicional se separó la creación del arranque:
```bash
docker create --name prueba alpine:3.23 cat /etc/os-release
docker start prueba
docker start -a prueba
```
`docker create` crea sin arrancar; `docker start` arranca un contenedor existente; `-a` muestra su salida en la terminal.

![Ejercicio 2](img/01-conceptos/ejercicio-2.png)
![Ejercicio 2, prueba adicional](img/01-conceptos/ejercicio-2-1.png)

**Ejercicio 3. Contenedor temporal**
```bash
docker run --name ejercicio-3 --rm bash id
docker ps -a
```
![Ejercicio 3](img/01-conceptos/ejercicio-3.png)

**Ejercicio 4. Inspeccionar**
```bash
docker inspect --format 'imagen: {{.Config.Image}} | orden: {{.Config.Cmd}} | privilegiado: {{.HostConfig.Privileged}}' ejercicio-version
```
![Ejercicio 4](img/01-conceptos/ejercicio-4.png)

**Ejercicio 5. Limpiar**
```bash
docker rm ejercicio-version prueba
docker image rm alpine:3.23
docker image ls
docker ps -a
```
![Ejercicio 5](img/01-conceptos/ejercicio-5.png)
![Ejercicio 5, comprobación](img/01-conceptos/ejercicio-5-1.png)

## 5. Resultado

### 5.1. Imágenes utilizadas
| Imagen | Versión mostrada | Digest o ID | Tamaño en disco |
|---|---|---|---|
| `alpine:latest` | 3.24.4 | `sha256:f59abe656b692d901e184be3445e084786602108599d2a51d229c0f5a48c71bf` | 14 MB |
| `alpine:3.23` | 3.23.8 | `sha256:469c9ea410b9215eaee7976ba6c0639039b444be8e5d638f7abbada189971eb2` | 14 MB |
| `bash:latest` | no consultada | ID `589adbc588d8` | 24,9 MB |

### 5.2. Comprobaciones
| Comprobación | Resultado |
|---|---|
| `primer-alpine` | `Exited (0)`; visible solo con `docker ps -a` |
| Configuración de `primer-alpine` | Usuario vacío, no privilegiado, red `bridge` |
| Usuario en un contenedor `alpine` | `uid=0(root)` |
| Usuario en un contenedor `bash` | `uid=0(root)` |
| Contenedores creados con `--rm` | No aparecen en la lista tras terminar |
| `ejercicio-version` | `Exited (0)`, no privilegiado |
| Borrado de la imagen en uso | Error `conflict` |
| Estado final | Ningún contenedor; `alpine:3.23` borrada |

## 6. Interpretación
- Un contenedor permanece en ejecución mientras funciona su programa principal. Al terminar `cat`, quedó detenido, pero guardado.
- El contenedor muestra los ficheros de su imagen (Alpine), aunque utiliza el kernel del anfitrión.
- En las pruebas realizadas, al no configurarse un usuario, las órdenes se ejecutaron como `root`. Es un aspecto que debe revisarse en el análisis de seguridad.
- Un contenedor privilegiado pierde protecciones que lo separan del anfitrión, por lo que quien lo controle puede llegar a controlar el equipo. No se ha probado en este paso; se comprobará en el laboratorio aislado.
- Una etiqueta puede cambiar de contenido; para repetir una práctica conviene anotar el digest.

## 7. Restauración
Al terminar no queda ningún contenedor. Permanecen dos imágenes añadidas en este paso, que pueden borrarse si no se van a utilizar:
```bash
docker image rm alpine:latest bash:latest
```
No deben borrarse las imágenes del laboratorio 5G.

## 8. Problemas encontrados y solución
| Situación | Explicación y solución |
|---|---|
| `conflict: unable to delete alpine:latest` | Un contenedor detenido usaba la imagen. Se borraron los contenedores; no se forzó el borrado |
| Contenedor `prueba` con la orden `sh`, creado fuera del guion | Terminó con código 0; probablemente porque `sh` no tenía conectada ninguna entrada. Se borró |
| Apareció la imagen `bash:latest` | No formaba parte del guion; se utilizó en el ejercicio 3 |
| `docker start` solo mostró el nombre | Es lo normal; con `-a` se ve la salida del contenedor |
| `docker ps` usado para comprobar un borrado | Solo muestra contenedores en ejecución; se repitió con `docker ps -a` |
| Duda entre crear y arrancar | El enunciado no era preciso: `run` crea y arranca; `create` solo crea |

## 9. Siguiente paso
Parte 1.2: ciclo de vida de un contenedor, registros y entrada en un contenedor en ejecución.
