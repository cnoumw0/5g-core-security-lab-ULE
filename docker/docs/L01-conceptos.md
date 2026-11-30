# L01. Imágenes y contenedores: conceptos y órdenes básicas

Lección correspondiente a la parte 1.1. La práctica realizada, con sus capturas y resultados, está en [01-conceptos.md](01-conceptos.md).

## 1. Contexto / Introducción

**Docker** es un programa que permite ejecutar aplicaciones dentro de **contenedores**, es decir, en entornos separados del resto del equipo que incluyen los programas, las bibliotecas y los ficheros que la aplicación necesita para funcionar.

En el laboratorio 5G de este proyecto, funciones del núcleo como `amf`, `smf` o `upf` se ejecutan cada una en su propio contenedor. Para evaluar su seguridad es necesario saber antes de dónde sale cada contenedor, quién lo crea, con qué usuario se ejecuta, qué permisos tiene y qué queda guardado en el equipo cuando se detiene. Esta lección explica esos fundamentos sin utilizar todavía nada de 5G.

## 2. Definiciones y conceptos clave

| Término | Definición | Ejemplo real |
|---|---|---|
| Anfitrión (*host*) | Equipo en el que se ejecuta Docker | Equipo con Fedora 44 |
| Kernel | Parte central del sistema operativo, que controla el procesador, la memoria, los discos y la red | Kernel 7.3.5 |
| Imagen | Paquete de solo lectura con ficheros, programas y configuración de arranque | `mongo:6.0` |
| Contenedor | Instancia creada a partir de una imagen, con sus propios cambios | `primer-alpine` |
| Cliente | Programa que recibe las órdenes escritas en la terminal | `docker` |
| Daemon | Programa en segundo plano que realiza el trabajo | `dockerd` |
| Socket | Punto de comunicación entre dos programas del mismo equipo | `/var/run/docker.sock` |
| containerd | Programa que gestiona la vida de los contenedores | v2.4.2 |
| runc | Programa que crea cada contenedor comunicándose con el kernel | 1.5.3 |
| Registro | Servidor que almacena imágenes | Docker Hub (`docker.io`) |
| Repositorio de imágenes | Conjunto de versiones de una imagen dentro de un registro | `grafana/grafana` |
| Etiqueta (*tag*) | Nombre que señala una versión de una imagen | `3.23` |
| Digest | Código calculado a partir del contenido, que identifica una imagen exacta | `sha256:f59abe65...` |
| Capa | Paquete de cambios en los ficheros; una imagen tiene una o varias | Línea `Pull complete` |
| Código de salida | Número que deja un programa al terminar; `0` indica que no hubo errores | `Exited (0)` |
| root | Usuario administrador de Linux, con el número 0 | `uid=0(root)` |
| Capability | Permiso concreto de administrador que concede el kernel | `NET_ADMIN`: administrar la red |

## 3. Desarrollo del contenido

### 3.1. Qué ocurre al escribir una orden
Al escribir una orden como `docker run alpine`, suceden estos pasos:

1. El cliente `docker` interpreta la orden y envía una petición al daemon, normalmente a través del socket `/var/run/docker.sock`.
2. El daemon comprueba si la imagen `alpine:latest` está guardada en el equipo.
3. Si no está, la descarga del registro.
4. Crea un contenedor a partir de ella, apoyándose en `containerd` y `runc`.
5. Arranca el programa indicado y devuelve el resultado al cliente.

> [!IMPORTANT]
> El daemon se ejecuta como `root`. Por ello, pertenecer al grupo `docker` equivale a tener control de administrador sobre el equipo, ya que se le puede pedir, por ejemplo, un contenedor con acceso a los ficheros del anfitrión.

### 3.2. Imagen y contenedor
La imagen es el punto de partida y no se modifica al usarla. El contenedor añade sobre ella una zona propia en la que se puede escribir. Si en un contenedor creado a partir de `alpine` se crea el fichero `/prueba.txt`, ese fichero no aparece en la imagen ni en otros contenedores, y desaparece al borrar el contenedor.

### 3.3. Contenedor y máquina virtual
Una máquina virtual arranca un sistema operativo completo, con su propio kernel. Un contenedor utiliza el kernel del anfitrión y se separa de los demás mediante funciones de ese kernel:

- Los **namespaces** limitan lo que el contenedor ve, como sus procesos y sus interfaces de red.
- Los **cgroups** permiten limitar y medir lo que consume, como memoria y procesador.

Por esta razón, en un contenedor `alpine` el fichero `/etc/os-release` indica Alpine Linux, aunque el kernel siga siendo el del equipo con Fedora.

### 3.4. Nombre de una imagen
En `docker.io/library/alpine:latest`:

| Parte | Significado |
|---|---|
| `docker.io` | Registro |
| `library` | Espacio de Docker Hub para las imágenes oficiales |
| `alpine` | Repositorio |
| `latest` | Etiqueta que se usa cuando no se escribe ninguna |

La etiqueta `latest` no garantiza que sea la versión más reciente. Una etiqueta puede pasar a señalar otro contenido y dos etiquetas pueden señalar la misma imagen. El digest identifica un contenido exacto, por lo que conviene anotarlo para repetir una práctica.

### 3.5. Estados de un contenedor
| Estado | Significado |
|---|---|
| `Created` | Existe, pero no se ha arrancado |
| En ejecución (`Up`) | Su programa principal está funcionando |
| `Exited (código)` | Su programa principal terminó o se paró; el contenedor sigue guardado |

Un contenedor permanece en ejecución mientras funciona su programa principal. Un contenedor cuya orden es `cat /etc/os-release` se detiene enseguida, porque `cat` muestra el fichero y termina.

### 3.6. Órdenes básicas
| Orden | Función |
|---|---|
| `docker version` | Muestra las versiones del cliente y del daemon |
| `docker pull imagen:etiqueta` | Descarga una imagen sin crear contenedores |
| `docker image ls` | Lista las imágenes guardadas |
| `docker create` | Crea un contenedor sin arrancarlo |
| `docker start` | Arranca un contenedor existente; con `-a` muestra su salida |
| `docker run` | Descarga la imagen si falta, crea un contenedor nuevo y lo arranca |
| `docker ps` | Lista los contenedores en ejecución; con `-a`, todos |
| `docker inspect` | Muestra todos los datos en formato JSON; con `--format`, solo los elegidos |
| `docker rm` | Borra un contenedor detenido |
| `docker image rm` | Borra una imagen que ningún contenedor esté usando |

En `docker run`, las opciones se escriben antes del nombre de la imagen, y lo escrito después es la orden que se ejecuta dentro del contenedor. `--name` asigna un nombre y `--rm` borra el contenedor cuando termina.

### 3.7. Primeras cuestiones de seguridad
- **Usuario.** En las imágenes probadas (`alpine` y `bash`), al no indicar un usuario, la orden se ejecutó como `root`.
- **Modo privilegiado.** La opción `--privileged` concede todas las capabilities y acceso a los dispositivos del anfitrión, y retira protecciones como `seccomp` (filtro de las peticiones al kernel) y las de `SELinux` o `AppArmor` (restricciones de acceso a recursos). Las órdenes siguen ejecutándose dentro del contenedor, pero quien lo controle dispone de medios para llegar a controlar el anfitrión.
- **Imagen.** Una imagen puede contener programas vulnerables o código malicioso, por lo que importa su origen y su versión exacta.

## 4. Ejemplos y aplicaciones

### Ejemplo resuelto
```bash
docker run --name primer-alpine alpine cat /etc/os-release
docker ps -a
```
Se crea y arranca `primer-alpine`, que muestra los datos de Alpine Linux y queda en estado `Exited (0)`.

### Ejercicios realizados
| N.º | Enunciado | Solución | Idea que se aprende |
|---|---|---|---|
| 1 | Descargar `alpine` con la etiqueta `3.23` | `docker pull alpine:3.23` y `docker image ls` | Su ID difiere del de `latest` porque el contenido es distinto |
| 2 | Crear y arrancar `ejercicio-version` | `docker run --name ejercicio-version alpine:3.23 cat /etc/os-release` | Queda en `Exited (0)` |
| 3 | Ejecutar `id` en un contenedor temporal de `bash` | `docker run --name ejercicio-3 --rm bash id` | Se ejecuta como `root` y no queda guardado |
| 4 | Consultar imagen, orden y modo privilegiado | `docker inspect --format 'imagen: {{.Config.Image}} \| orden: {{.Config.Cmd}} \| privilegiado: {{.HostConfig.Privileged}}' ejercicio-version` | El resultado fue `false` |
| 5 | Borrar el contenedor y la imagen | `docker rm ejercicio-version prueba` y `docker image rm alpine:3.23` | Primero los contenedores y después la imagen |

> [!NOTE]
> La barra invertida de `\|` solo sirve para que la tabla se vea bien. En la terminal se escribe `|`.

## 5. Errores comunes / Dudas

| Confusión | Explicación correcta |
|---|---|
| «La imagen se ejecuta» | Se ejecuta un contenedor creado a partir de la imagen |
| «Crear y arrancar son lo mismo» | `create` solo crea; `run` crea y arranca |
| «`docker run` vuelve a arrancar el contenedor anterior» | Crea siempre uno nuevo; para uno existente se usa `start` |
| «`docker start` no ha hecho nada» | Sin `-a` no muestra la salida del contenedor |
| «Si está detenido, ya no existe» | Sigue guardado hasta que se borra |
| «`docker ps` muestra todos» | Solo los que están en ejecución; para todos se usa `-a` |
| «Una etiqueta distinta es siempre otra imagen» | Dos etiquetas pueden señalar la misma imagen |
| «Se puede repetir el nombre de un contenedor» | Mientras exista, otro con el mismo nombre produce un error |
| Error `conflict` al borrar una imagen | Un contenedor la usa: se borra primero el contenedor |
| «Si no es privilegiado, es seguro» | Quedan otros riesgos, como ejecutarse como `root` o usar una imagen vulnerable |

> [!CAUTION]
> No se debe forzar un borrado ni usar órdenes de limpieza general, como `docker system prune`, sin saber qué se va a eliminar.

## 6. Resumen / Esquema visual

```text
Registro (Docker Hub)
      │  docker pull
      ▼
   Imagen ──────────── docker image rm ──► borrada (si nadie la usa)
      │  docker create
      ▼
 Contenedor "Created"
      │  docker start            (docker run = pull si falta + create + start)
      ▼
 En ejecución  ◄── visible con docker ps
      │  termina su programa principal
      ▼
 "Exited (código)"  ◄── visible con docker ps -a
      │  docker rm               (--rm lo hace automáticamente)
      ▼
   Borrado
```

## 7. Conclusión / Cierre

Una imagen es el paquete de partida y un contenedor es una instancia de ella. El cliente envía las órdenes y el daemon las realiza. Los contenedores comparten el kernel del anfitrión, por lo que su aislamiento no es total. Ante cualquier contenedor conviene preguntarse **de qué imagen sale y en qué versión exacta**, **con qué usuario se ejecuta** y **si es privilegiado**.

## 8. Preguntas de autoevaluación

Responder sin consultar la lección y comparar después con la solución.

**1. ¿Qué diferencia hay entre una imagen y un contenedor?**
<details><summary>Ver solución</summary>

La imagen es un paquete de solo lectura. El contenedor es una instancia creada a partir de ella, con sus propios cambios, que se puede arrancar, detener y borrar.
</details>

**2. ¿Qué hacen el cliente y el daemon cuando se escribe una orden?**
<details><summary>Ver solución</summary>

El cliente envía la petición al daemon. Este la realiza, apoyándose en `containerd` y `runc`, y devuelve el resultado.
</details>

**3. ¿Qué diferencia hay entre `docker run` y `docker start`?**
<details><summary>Ver solución</summary>

`run` parte de una imagen y crea un contenedor nuevo, que arranca. `start` arranca un contenedor que ya existe; con `-a` se ve su salida.
</details>

**4. ¿Qué significa `Exited (0)` y con qué orden se ve?**
<details><summary>Ver solución</summary>

El programa principal terminó (`Exited`) sin errores (`0`). Se ve con `docker ps -a`.
</details>

**5. ¿Por qué anotar el digest en lugar de la etiqueta `latest`?**
<details><summary>Ver solución</summary>

Porque el digest identifica el contenido exacto de la imagen, mientras que la etiqueta puede pasar a señalar otro.
</details>

**6. Aparece `conflict` al borrar una imagen. ¿Qué ocurre y qué se hace sin forzar?**
<details><summary>Ver solución</summary>

Algún contenedor, aunque esté detenido, usa la imagen. Se localiza con `docker ps -a`, se borra con `docker rm` y después se borra la imagen.
</details>

**7. ¿Da igual que un contenedor sea privilegiado y se ejecute como `root` porque está aislado?**
<details><summary>Ver solución</summary>

No. El aislamiento no es total, ya que se comparte el kernel. El modo privilegiado retira protecciones y, junto con `root`, permite que quien controle el contenedor llegue a controlar el anfitrión. Conviene dar solo los permisos necesarios y usar un usuario sin permisos de administrador.
</details>
