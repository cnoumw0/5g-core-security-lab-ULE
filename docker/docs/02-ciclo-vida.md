# 02. Ciclo de vida de un contenedor, registros y entrada en un contenedor en ejecución

**Fecha:** 02/12/2026 al 04/12/2026
**Fase:** Bloque A (aprendizaje de Docker y su seguridad), parte 1.2
**Estado:** completado

## 1. Objetivo
Comprender por qué estados pasa un contenedor desde que se crea hasta que se borra, qué ocurre con su programa principal cuando se detiene, se pausa o se reinicia, cómo se leen los mensajes que escribe (su registro) y cómo se ejecuta una orden dentro de un contenedor que ya está en marcha. Es necesario para el análisis de seguridad porque un código de salida, un registro o una terminal dentro de un contenedor son tres de las fuentes de información principales ante un incidente, y porque hay que saber qué puede afirmarse con cada una de ellas y qué no.

## 2. Conceptos previos
| Término | Definición | Ejemplo |
|---|---|---|
| Proceso | Programa en ejecución | El bucle `sh -c 'while true; ...'` |
| PID | Número que identifica a cada proceso | PID 1 dentro del contenedor; 21250 en el anfitrión |
| PID 1 | Primer proceso del contenedor. Si termina, el contenedor termina | El `sh` del contenedor `reloj` |
| Señal | Aviso que el kernel o un programa envía a un proceso | `SIGTERM`, `SIGKILL` |
| `SIGTERM` (señal 15) | Petición de terminar. El proceso puede gestionarla o ignorarla | Primera señal de `docker stop` |
| `SIGKILL` (señal 9) | Terminación forzosa. No se puede capturar ni ignorar | `docker kill` |
| Manejador de señal | Parte de un programa que decide qué hacer al recibir una señal | `docker-init` lo tiene; el `sh` de `reloj`, no |
| Plazo de gracia | Tiempo que `docker stop` espera tras `SIGTERM` antes de usar `SIGKILL` (10 s por defecto) | 10,478 s del reinicio |
| `docker-init` | Programa pequeño que, con la opción `--init`, se coloca como PID 1 y reenvía las señales al programa real | Contenedor `reloj-init` |
| Código de salida 128 + n | Convenio por el que un programa terminado por la señal n deja el código 128 + n | 137 (128 + 9) y 143 (128 + 15) |
| Salida estándar (*stdout*, canal 1) | Salida normal de un programa | La palabra `normal` |
| Salida de errores (*stderr*, canal 2) | Mensajes de error de un programa | La palabra `fallo` |
| Registro (*log*) | Lo que el contenedor ha escrito por los canales 1 y 2, guardado por Docker | `docker logs reloj` |
| Redirección | Enviar un canal a un archivo o a otro canal | `2>/dev/null` |
| Tubería (`\|`) | Pasa la salida de una orden como entrada de la siguiente. Solo transporta el canal 1 | `docker logs reloj \| wc -l` |
| `/dev/null` | Archivo especial que descarta todo lo que se escribe en él | `1>/dev/null` |
| Segundo plano (`-d`) | El contenedor funciona sin ocupar la terminal | `docker run -d` |
| `-i` y `-t` | `-i` mantiene abierta la entrada; `-t` asigna una terminal. Juntas (`-it`) permiten escribir órdenes | `docker exec -it reloj sh` |
| Pausar | Congelar los procesos de un contenedor sin terminarlos | `docker pause reloj` |

## 3. Estado de partida
- Fedora 44. Docker 29.10.1 (cliente y daemon), API 1.57, containerd v2.4.2, runc 1.5.3.
- Imagen utilizada: `alpine:latest` (descargada en la parte 1.1; versión 3.24.4 según el documento 01). También permanece `bash:latest`, que no se usa en este paso.
- Ningún contenedor existente al empezar. El laboratorio 5G no se ha ejecutado en este paso.

## 4. Procedimiento

### 4.1. Arrancar un contenedor en segundo plano
```bash
docker run -d --name reloj alpine sh -c 'while true; do date; sleep 2; done'
docker ps
```
`-d` arranca el contenedor en segundo plano. Lo escrito tras el nombre de la imagen es la orden del contenedor: `sh -c '...'` ejecuta el texto entre comillas como un programa del intérprete `sh`; `while true; do ...; done` repite sin fin; `date` escribe la fecha y la hora y `sleep 2` espera 2 segundos. Así el contenedor genera una línea cada 2 segundos y no termina.

> **Captura:** `docker ps` mostrando `reloj` en estado `Up`.
> ![Reloj en marcha](img/02-ciclo-vida/reloj-en-marcha.png)

### 4.2. Leer el registro
```bash
docker logs --tail 5 reloj
docker logs -t --tail 5 reloj
docker logs -f reloj
docker logs -t --since 20s reloj
```
`docker logs` muestra lo que el contenedor ha escrito. `--tail 5` limita la salida a las 5 últimas líneas; `-t` añade la hora a la que Docker recibió cada línea; `-f` sigue el registro en directo (se sale con `Ctrl+C`, que no detiene el contenedor); `--since 20s` muestra solo lo escrito en los últimos 20 segundos.

> **Captura:** salida de `docker logs` con y sin `-t`.
> ![Registros](img/02-ciclo-vida/registros.png)

### 4.3. Parar y arrancar
```bash
time docker stop reloj
docker ps -a
docker start reloj
```
`time` mide cuánto tarda la orden que le sigue. `docker stop` envía `SIGTERM` al proceso con PID 1 y, si no ha terminado en 10 segundos, `SIGKILL`. `docker start` arranca de nuevo un contenedor existente, con un proceso nuevo.

El contenedor terminó con el código `Exited (137)`, que corresponde a `SIGKILL`: el `sh` que hace de PID 1 ignoró `SIGTERM` y fue necesario forzar la terminación.

> **Captura:** tiempo de `docker stop`, estado `Exited (137)` y contenedor arrancado de nuevo.
> ![Parar y arrancar](img/02-ciclo-vida/parar-arrancar.png)

### 4.4. Comprobar que el registro se conserva
```bash
docker logs -t reloj | head -n 3
docker logs -t reloj | wc -l
```
`head -n 3` muestra las 3 primeras líneas y `wc -l` cuenta las líneas. Las primeras líneas pertenecían a la ejecución anterior a la parada, por lo que parar y arrancar no borra el registro.

> **Captura:** primeras líneas del registro y recuento.
> ![Registro conservado](img/02-ciclo-vida/registro-conservado.png)

### 4.5. Parar con `--init`
```bash
docker run -d --init --name reloj-init alpine sh -c 'while true; do date; sleep 2; done'
time docker stop reloj-init
docker inspect --format 'Estado: {{.State.Status}} | Código: {{.State.ExitCode}}' reloj-init
```
`--init` coloca `docker-init` como PID 1, que reenvía `SIGTERM` al `sh`. La parada tardó **0,162 s** y el código fue **143** (128 + 15, terminado por `SIGTERM`).

> **Captura:** parada rápida y código 143.
> ![Parada rápida con init](img/02-ciclo-vida/init-parada-rapida.png)

### 4.6. Separar la salida normal y la de errores
En una primera ejecución de `reloj-init` se escribió por error `sleep2` (sin espacio). El bucle dejó de esperar y escribió, sin pausa, un error por cada vuelta (véase el apartado 8). Aprovechando ese registro se separaron los dos canales:
```bash
docker logs reloj-init > /tmp/salida.txt 2> /tmp/errores.txt
head -n 5 /tmp/errores.txt
wc -l /tmp/salida.txt /tmp/errores.txt
```
`> /tmp/salida.txt` guarda el canal 1 en ese archivo; `2> /tmp/errores.txt` guarda el canal 2 en otro. Se usó `/tmp` para no guardar archivos grandes en el repositorio.

> **Captura:** primeras líneas de errores y recuento de líneas.
> ![Registro con error](img/02-ciclo-vida/init-registro-error.png)

Después se comprobó que la conclusión sobre `--init` se mantenía:

> ![Comprobación final de init](img/02-ciclo-vida/init-comprobacion-final.png)

Para limpiar: `docker rm reloj-init` y `rm /tmp/salida.txt /tmp/errores.txt`.

### 4.7. Consultar el código de salida y la política de reinicio
```bash
docker inspect --format 'Fin: {{.State.FinishedAt}} | Código: {{.State.ExitCode}} | Reinicio: {{.HostConfig.RestartPolicy.Name}}' reloj
```
Muestra cuándo terminó el contenedor, con qué código y qué política de reinicio tiene. La política es `no`: Docker no lo arranca solo al terminar.

### 4.8. Ver los procesos dentro y fuera del contenedor
```bash
docker exec reloj ps
docker top reloj
ps -ef | grep 'while true'
```
`docker exec` ejecuta una orden dentro de un contenedor en marcha. `ps` lista procesos; dentro del contenedor, el `sh` del bucle es el **PID 1**. `docker top` muestra los procesos del contenedor tal como los ve el anfitrión, y `ps -ef | grep 'while true'` busca ese mismo proceso en el equipo, donde tiene otro número (en una de las ejecuciones, 21250) y aparece con el usuario `root`.

> **Capturas:** procesos dentro del contenedor y en el equipo.
> ![Dentro de reloj](img/02-ciclo-vida/dentro-de-reloj.png)
> ![Proceso en el equipo](img/02-ciclo-vida/proceso-en-el-equipo.png)

### 4.9. Entrar en un contenedor
```bash
docker exec -it reloj sh
ps
exit
docker ps
docker run -it --name interactivo alpine sh
exit
docker ps -a
```
Con `docker exec -it reloj sh` se abre una terminal en un contenedor que ya funciona: el `sh` es un proceso **adicional**, y al salir el contenedor sigue en estado `Up`. Con `docker run -it ... sh`, el `sh` es el **PID 1**: al salir termina y el contenedor pasa a `Exited`.

> **Capturas:** entrada con `exec` y con `run -it`.
> ![Entrar en reloj](img/02-ciclo-vida/entrar-en-reloj.png)
> ![Run interactivo](img/02-ciclo-vida/run-interactivo.png)

### 4.10. Pausar y reanudar
```bash
docker pause reloj
docker ps
date -u
docker unpause reloj
docker logs -t --since 2026-12-04T13:49:40Z reloj | head -n 5
```
`docker pause` congela los procesos sin terminarlos; `date -u` muestra la hora en UTC, la misma que usa el registro. Estando pausado, `docker ps` mostró `Up 55 minutes (Paused)`: el tiempo de funcionamiento no se reinició. En el registro, entre la línea de las 13:49:45 y la siguiente, de las 13:50:59, hay un hueco de **74 segundos**, el tiempo que el contenedor estuvo pausado.

> **Capturas:** estado pausado y hueco en el registro.
> ![Pausar](img/02-ciclo-vida/pausar.png)
> ![Hueco de la pausa](img/02-ciclo-vida/hueco-pausa.png)

### 4.11. Reiniciar
```bash
time docker restart reloj; docker logs -t --since 30s reloj
docker inspect --format 'Inicio: {{.State.StartedAt}}' reloj
docker logs -t reloj | head -n 2
```
`docker restart` equivale a parar y arrancar. Tardó **10,478 s**, porque el `sh` ignoró `SIGTERM` y se agotó el plazo de gracia. Durante esos 10 s el bucle siguió escribiendo, por lo que **no hay un hueco** en el registro; la señal de que cambió el proceso es que entre las dos últimas líneas pasó 1,07 s en lugar de 2. La hora de arranque que guarda Docker (`14:08:54.740`) coincide con ese cambio. La primera línea de todo el registro es del 02/12/2026 a las 12:55:03, de modo que el reinicio no borró el registro.

> **Capturas:** reinicio y registro conservado.
> ![Reiniciar](img/02-ciclo-vida/reiniciar-contenedor.png)
> ![Registro tras el reinicio](img/02-ciclo-vida/reinicio-registro-conservado.png)

### 4.12. Matar
```bash
time docker kill reloj; docker inspect --format 'Estado: {{.State.Status}} | Código: {{.State.ExitCode}}' reloj
```
`docker kill` envía `SIGKILL` directamente, sin plazo de gracia. Tardó **0,228 s** y dejó el estado `exited` con el código **137**.

> **Captura:** tiempo, estado y código.
> ![Matar](img/02-ciclo-vida/matar-contenedor.png)

### 4.13. Ejercicios
Los redactó y ejecutó el estudiante sin que se le dieran las órdenes.

**Ejercicio 1. Arrancar y comprobar**
```bash
docker start reloj
docker ps -a
docker exec reloj ps
```
Resultado: `Up 3 seconds`, y el PID 1 dentro del contenedor es `sh -c while true; do date; sleep 2; done`.
![Ejercicio 1](img/02-ciclo-vida/ejercicio-1.png)

**Ejercicio 2. Registro acotado**
```bash
docker logs -t --since 20s reloj | wc -l
```
Resultado: **10** líneas (separación real entre líneas de unos 2,003 s).
![Ejercicio 2](img/02-ciclo-vida/ejercicio-2.png)

**Ejercicio 3. Pausa**
```bash
docker pause reloj
docker ps
docker unpause reloj
docker ps
```
Resultado: `Up 12 minutes (Paused)` y, después, `Up 12 minutes`.
![Ejercicio 3](img/02-ciclo-vida/ejercicio-3.png)

**Ejercicio 4. Terminación inmediata**
```bash
docker kill reloj
docker inspect --format 'estado: {{.State.Status}} | codigo: {{.State.ExitCode}}' reloj
```
Resultado: `exited` y código 137.
![Ejercicio 4](img/02-ciclo-vida/ejercicio-4.png)

**Ejercicio 5. Canales de salida**
```bash
docker run --name ej-error alpine sh -c 'echo normal && echo fallo >&2'
docker logs ej-error 2>/dev/null
docker logs ej-error 1>/dev/null
docker rm ej-error
```
Resultado: la primera muestra solo `normal` y la segunda solo `fallo`.
![Ejercicio 5](img/02-ciclo-vida/ejercicio-5.png)

## 5. Resultado

### 5.1. Mediciones
| Medición | Resultado |
|---|---|
| `docker stop reloj` (PID 1 sin manejador) | Esperó el plazo de gracia completo; `Exited (137)` |
| `docker stop reloj-init` (con `--init`) | 0,162 s; código 143 |
| `docker restart reloj` | 10,478 s |
| `docker kill reloj` | 0,228 s; código 137 |
| Pausa | `Up 55 minutes (Paused)`; hueco de 74 s en el registro (13:49:45 a 13:50:59) |
| Hora de arranque tras el reinicio | `2026-12-04T14:08:54.740788023Z` |
| Primera línea del registro de `reloj` | `2026-12-02T12:55:03.375829709Z` |
| Líneas en los últimos 20 s | 10 |
| Registro con la errata `sleep2` | 34967 líneas en unos 10 s (17484 y 17483 en los dos archivos) |

### 5.2. Archivos generados
Los archivos `/tmp/salida.txt` y `/tmp/errores.txt` se crearon fuera del repositorio y se borraron al terminar.

## 6. Interpretación
- **Cómo termina un contenedor depende de su PID 1.** Comprobado: con `sh` como PID 1, la parada espera el plazo completo (reinicio de 10,478 s) y termina con 137; con `--init`, tarda 0,162 s y termina con 143. Según la documentación de Linux, un PID 1 solo actúa ante `SIGTERM` si tiene un manejador; el `sh` no lo tiene y `docker-init` sí, y reenvía la señal. Ese mecanismo no se ha comprobado directamente.
- **El código de salida dice qué señal terminó el proceso, no quién la envió.** El 137 apareció tanto con `docker stop` (tras 10 s) como con `docker kill`. Según la documentación de Docker, también lo produce el mecanismo del kernel que mata procesos por falta de memoria (no probado). Para la seguridad: un 137 en un contenedor de un núcleo 5G es una pista, no una conclusión.
- **El registro persiste mientras exista el contenedor.** Comprobado con parada, arranque, pausa y reinicio. Sirve para investigar un incidente, y solo desaparece con `docker rm`.
- **Riesgo supuesto, no comprobado:** el registro de `reloj` usa el driver `json-file` con la configuración vacía (`LogConfig` con `Config {}`), por lo que podría no tener límite de tamaño. El único dato medido es que `reloj-init` escribió 34967 líneas en unos 10 s. Se comprobará en la parte 1B midiendo el ritmo de crecimiento del archivo de registro (ruta que da `docker inspect --format '{{.LogPath}}'`), sin llenar el disco.
- **Un contenedor es un proceso del anfitrión.** El mismo programa tiene PID 1 dentro y otro número en el equipo, y aparece con `root`. Que no se estén usando *user namespaces* es una apreciación que falta confirmar.
- **`docker exec` permite ejecutar procesos dentro de cualquier contenedor en marcha** a quien pueda usar Docker. En las observaciones preliminares del laboratorio 5G, así se obtuvieron las claves de MongoDB.
- **Pausar conserva el estado.** Útil para detener la actividad de un contenedor sospechoso sin perder lo que tiene en memoria. Según la documentación, el proceso no recibe ninguna señal y no se entera (no comprobado).

## 7. Restauración
Comprobar los contenedores que quedan con `docker ps -a` y borrar los de este paso (`reloj`, `interactivo` y `ej-error` si aún existen). Los que estén en marcha se paran antes:
```bash
docker stop reloj
docker rm reloj interactivo
```
Las imágenes `alpine:latest` y `bash:latest` proceden de la parte 1.1 y pueden borrarse si no se van a usar. No deben borrarse las imágenes del laboratorio 5G.

## 8. Problemas encontrados y solución
| Situación | Explicación y solución |
|---|---|
| Errata `sleep2` (sin espacio) en `reloj-init` | `sleep2` no existe, así que el bucle escribió `sh: sleep2: not found` sin pausa: 34967 líneas en unos 10 s. Además se cambiaron a la vez dos condiciones (`--init` y la errata), por lo que esa prueba no aislaba el efecto de `--init`. Se repitió la comprobación y la conclusión se mantuvo. Se conserva como ejemplo de lo rápido que puede crecer un registro |
| `head -n` sin número de líneas | `head -n` necesita un número; se corrigió a `head -n 5` |
| Estimación incorrecta del tiempo en marcha de `reloj-init` | Se calculó que había funcionado unos 25 s y fueron unos 10 s. Se corrigió con las horas del registro |
| Predicción incorrecta: `reloj` seguiría en marcha | Dos días después estaba `Exited (137)`, porque los contenedores se habían detenido al cerrar la sesión |
| Predicción incorrecta: última línea del registro tras reanudar | Se esperaba anterior a la hora actual; fue posterior porque las dos órdenes se escribieron por separado |
| Predicción incorrecta: hueco de 10 s en el reinicio | No hay hueco: el `sh` ignoró `SIGTERM` y el bucle siguió escribiendo durante el plazo de gracia |
| `docker logs -t --since 20s` sin nombre de contenedor | Error `requires 1 argument` |
| `{{Status.ExitCode}}` | Error `function "Status" not defined`: los campos llevan punto inicial y ruta completa (`.State.ExitCode`) |
| Ejercicio 2: enunciado poco claro | «Órdenes encadenadas» se refería a la tubería con `wc -l`; se aclaró y se repitió |
| Ejercicio 5: `docker run ... echo normal; echo fallo >&2` | El `;` separó dos órdenes **de la terminal**: `echo fallo` se ejecutó fuera del contenedor y `docker logs` mostró solo `normal`. Se corrigió con `sh -c '...'` |
| Redirecciones incompletas o sin efecto | `2>` sin destino da error de sintaxis; `2>&1` y `1>&2` no ocultan nada en pantalla. Para ver un solo canal se descarta el otro con `/dev/null` |
| Error de interpretación con el código 137 | Se supuso que solo `docker kill` produce 137; también lo produce `docker stop` tras el plazo de gracia |

## 9. Siguiente paso
Parte 2.1 del plan: usuarios, permisos y procesos en Linux, aplicados a contenedores. Antes, en la parte 1B, se comprobará la hipótesis sobre el crecimiento del registro.
