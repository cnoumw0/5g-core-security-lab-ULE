# L02. Ciclo de vida de un contenedor, registros y entrada en un contenedor en ejecución

Lección correspondiente a la parte 1.2. La práctica realizada, con sus capturas y resultados, está en [02-ciclo-vida.md](02-ciclo-vida.md).

## 1. Contexto / Introducción

En la parte 1.1 se vio qué es un contenedor y cómo se crea. Esta lección explica qué le ocurre **mientras existe**: cómo arranca, cómo se detiene, qué escribe y cómo se puede entrar en él cuando ya está funcionando.

En el laboratorio 5G de este proyecto, cada función del núcleo (`amf`, `smf`, `upf`...) es un contenedor que se detiene, se reinicia y escribe mensajes. Para analizar su seguridad hay que saber interpretar tres fuentes de información: **el código con el que terminó un contenedor**, **su registro** y **lo que se puede hacer desde dentro de él**. También hay que saber qué se puede afirmar con cada una y qué no. Esta lección no utiliza todavía nada de 5G.

## 2. Definiciones y conceptos clave

| Término | Definición | Ejemplo real |
|---|---|---|
| Proceso | Programa en ejecución | El bucle `sh -c 'while true; ...'` |
| PID | Número que identifica a cada proceso | PID 1 dentro del contenedor; 21250 en el anfitrión |
| PID 1 | Primer proceso del contenedor. Si termina, el contenedor termina | El `sh` de `reloj` |
| Señal | Aviso que el kernel o un programa envía a un proceso | `SIGTERM`, `SIGKILL` |
| `SIGTERM` (15) | Petición de terminar; el proceso puede gestionarla o ignorarla | Primera señal de `docker stop` |
| `SIGKILL` (9) | Terminación forzosa; no se puede capturar ni ignorar | `docker kill` |
| Manejador de señal | Parte de un programa que decide qué hacer al recibir una señal | `docker-init` lo tiene; el `sh` de `reloj`, no |
| Plazo de gracia | Tiempo que `docker stop` espera tras `SIGTERM` (10 s por defecto) | 10,478 s del reinicio |
| `docker-init` | Programa pequeño que, con `--init`, se pone como PID 1 y reenvía las señales | `reloj-init` |
| Código 128 + n | Convenio: terminado por la señal n | 137 y 143 |
| OOM killer | Mecanismo del kernel que mata un proceso cuando se agota la memoria | Posible causa de un 137 (documentado, no probado) |
| Salida estándar (canal 1) y salida de errores (canal 2) | Los dos canales por los que un programa escribe | `normal` y `fallo` |
| Registro (*log*) | Lo que el contenedor escribió por esos dos canales | `docker logs reloj` |
| Redirección | Enviar un canal a un archivo o a otro canal | `2>/dev/null` |
| Tubería (`\|`) | Pasa la salida de una orden a la siguiente (solo el canal 1) | `docker logs reloj \| wc -l` |
| Pausar | Congelar los procesos sin terminarlos | `Up 55 minutes (Paused)` |

## 3. Desarrollo del contenido

### 3.1. Estados de un contenedor
| Estado | Significado | Procesos |
|---|---|---|
| `Created` | Existe, pero nunca se ha arrancado | No hay |
| `Up` | En marcha | En ejecución |
| `Up (Paused)` | En marcha, pero congelado | Existen, congelados, con su estado en memoria |
| `Exited (código)` | Terminó o se paró; sigue guardado | No hay: terminaron |

Un contenedor `Exited` se puede arrancar de nuevo con `docker start`, pero el proceso será **uno nuevo**: no recuerda nada del anterior. En cambio, al reanudar un contenedor pausado, el proceso continúa **donde se quedó**.

### 3.2. El PID 1
El programa principal de un contenedor es su proceso con PID 1. Mientras funciona, el contenedor está `Up`; cuando termina, pasa a `Exited`. En el anfitrión es un proceso normal con otro número y, si dentro es `root`, aparece también con `root` (en el equipo de pruebas, el PID 21250).

> [!NOTE]
> Que el contenedor no use *user namespaces* es una apreciación a confirmar en el estudio de Linux (parte 2.2).

### 3.3. Parar, matar y reiniciar
| Orden | Qué envía | Cuándo termina |
|---|---|---|
| `docker stop` | `SIGTERM` y, si no ha terminado a los 10 s, `SIGKILL` | Cuando el proceso obedece, o a los 10 s |
| `docker kill` | `SIGKILL` | Al instante |
| `docker restart` | Lo mismo que `stop` y después `start` | Parada más arranque |

La razón por la que `docker stop` a veces tarda 10 s está en el PID 1. Según la documentación de Linux, un proceso con PID 1 no recibe la acción por defecto de una señal, y por eso ignora `SIGTERM` salvo que tenga un manejador. Esto se comprobó con mediciones:

| Contenedor | PID 1 | Resultado |
|---|---|---|
| `reloj` | `sh` sin manejador | Reinicio de 10,478 s; código 137 |
| `reloj-init` (con `--init`) | `docker-init`, que reenvía la señal al `sh` | Parada de 0,162 s; código 143 |

Que `docker-init` reenvíe la señal y que el `sh` ya no sea PID 1 es la explicación que da la documentación. El mecanismo no se ha comprobado directamente.

> [!IMPORTANT]
> Durante el plazo de gracia el proceso sigue funcionando. Por eso el reinicio de `reloj` **no dejó ningún hueco** en el registro: el bucle siguió escribiendo hasta que llegó `SIGKILL`.

### 3.4. Códigos de salida
| Código | Significado |
|---|---|
| 0 | Terminó sin errores |
| 137 (128 + 9) | Terminado por `SIGKILL` |
| 143 (128 + 15) | Terminado por `SIGTERM` |

El código indica **qué señal** terminó el proceso, pero **no quién** la envió. Un 137 puede proceder de `docker kill`, de `docker stop` tras 10 s o del OOM killer del kernel (esto último, según la documentación). Por eso un 137 es una pista, no una prueba de una acción intencionada.

### 3.5. El registro
`docker logs` muestra lo que el contenedor escribió por la salida estándar (canal 1) y por la salida de errores (canal 2). Docker lo guarda mientras el contenedor exista:

| Acción | ¿Se conserva el registro? |
|---|---|
| `stop`, `start`, `pause`, `restart`, `kill` | Sí |
| `docker rm` | No |

Comprobado con `reloj`: tras todas esas operaciones, la primera línea de su registro seguía siendo del 02/12 a las 12:55:03.

| Opción | Efecto |
|---|---|
| `-t` | Añade la hora de cada línea |
| `--tail N` | Solo las últimas N líneas |
| `--since 20s` | Solo las escritas en los últimos 20 s |
| `-f` | Sigue el registro en directo |

**Redirecciones.** `docker logs` escribe el canal 1 del contenedor por su canal 1 y el canal 2 por su canal 2, de modo que se pueden separar:

| Orden | Resultado |
|---|---|
| `docker logs c 2>/dev/null` | Solo la salida estándar |
| `docker logs c 1>/dev/null` | Solo la salida de errores |
| `docker logs c > a.txt 2> b.txt` | Cada canal a su archivo |
| `docker logs c 2>&1` | Los dos canales juntos (en pantalla no se nota) |

La tubería `|` solo transporta el canal 1, por lo que los mensajes de error siguen apareciendo en pantalla aunque se use.

> [!WARNING]
> Una hipótesis **sin comprobar**: el driver de registro `json-file` guarda el registro en un archivo del disco del anfitrión y, con la configuración vacía que se vio en `reloj` (`LogConfig` con `Config {}`), podría no tener límite de tamaño. El único dato medido es que `reloj-init` escribió 34967 líneas en unos 10 s. Se comprobará en la parte 1B.

### 3.6. Entrar en un contenedor
| Orden | Qué crea | Al salir (`exit`) |
|---|---|---|
| `docker exec -it c sh` | Un proceso **adicional** en un contenedor ya en marcha | El contenedor sigue `Up` |
| `docker run -it imagen sh` | Un contenedor nuevo cuyo PID 1 es el `sh` | El contenedor pasa a `Exited` |

`-i` mantiene abierta la entrada y `-t` asigna una terminal; juntas permiten escribir órdenes.

### 3.7. Pausar
`docker pause` congela los procesos sin terminarlos y `docker unpause` los reanuda. El tiempo de funcionamiento no se reinicia (`Up 55 minutes (Paused)`), y en el registro queda un hueco: 74 segundos entre las 13:49:45 y las 13:50:59 en la prueba. Según la documentación de Docker, el proceso no recibe señal alguna y no se entera de que está pausado (no comprobado).

### 3.8. Primeras cuestiones de seguridad
- Un código 137 no prueba que alguien detuviera el contenedor a propósito.
- El registro sirve para investigar un incidente y sigue existiendo tras parar el contenedor.
- `docker exec` permite ejecutar procesos dentro de cualquier contenedor a quien pueda usar Docker.
- `docker pause` detiene la actividad de un contenedor sospechoso sin perder su estado.

## 4. Ejemplos y aplicaciones

### Ejemplo resuelto
```bash
docker run -d --name reloj alpine sh -c 'while true; do date; sleep 2; done'
time docker restart reloj
docker logs -t --since 30s reloj
```
Se crea un contenedor que escribe la hora cada 2 s. El reinicio tarda algo más de 10 s, porque el `sh` ignora `SIGTERM`, y el registro no tiene hueco.

### Ejercicios realizados
| N.º | Enunciado | Solución | Idea que se aprende |
|---|---|---|---|
| 1 | Arrancar `reloj` y comprobar que su PID 1 es el `sh` del bucle | `docker start reloj`, `docker ps -a` y `docker exec reloj ps` | `exec` ejecuta una orden dentro del contenedor |
| 2 | Contar las líneas escritas en los últimos 20 s | `docker logs -t --since 20s reloj \| wc -l` (resultado: 10) | `--since` y la tubería |
| 3 | Pausar, reanudar y comparar el estado | `docker pause`, `docker ps`, `docker unpause`, `docker ps` | `(Paused)` y el tiempo no se reinicia |
| 4 | Terminar sin esperar 10 s y ver el código | `docker kill reloj` y `docker inspect --format '...{{.State.ExitCode}}' reloj` (137) | `SIGKILL` inmediato |
| 5 | Escribir `normal` por un canal y `fallo` por el otro, y mostrarlos por separado | `docker run --name ej-error alpine sh -c 'echo normal && echo fallo >&2'`, y `docker logs ej-error 2>/dev/null` o `1>/dev/null` | Las dos órdenes van **dentro** de `sh -c '...'` |

> [!NOTE]
> La barra invertida de `\|` solo sirve para que la tabla se vea bien. En la terminal se escribe `|`.

## 5. Errores comunes / Dudas

| Confusión | Explicación correcta |
|---|---|
| «`docker stop` siempre fuerza el cierre» | Envía `SIGTERM` y solo usa `SIGKILL` si pasan 10 s; con `--init` tardó 0,162 s |
| «El código 137 significa que alguien usó `kill`» | Indica `SIGKILL`, no quién lo envió (`kill`, `stop` o el OOM killer) |
| «Lo que escribo tras `;` va al contenedor» | `;` y `&&` separan órdenes de la terminal; lo del contenedor va entre comillas en `sh -c '...'` |
| «Parar o reiniciar borra el registro» | Solo `docker rm` lo borra |
| «`run -it` y `exec -it` son lo mismo» | Con `run -it` el `sh` es el PID 1 y al salir el contenedor se detiene; con `exec` es un proceso adicional |
| «Pausar es parar» | Pausar congela los procesos y conserva su estado; parar los termina |
| «Un `Exited` ya no existe» | Sigue guardado hasta `docker rm`; se ve con `docker ps -a` |
| «Se reinicia sin dejar rastro en el registro» | Si el PID 1 ignora `SIGTERM`, el proceso sigue escribiendo durante el plazo de gracia |
| `docker logs c 2>` | Una redirección necesita destino: `2>/dev/null` |
| `{{Status.ExitCode}}` | Los campos llevan punto inicial y ruta completa: `{{.State.ExitCode}}` |
| «El registro llena la memoria» | Con `json-file` se guarda en el disco del anfitrión (hipótesis sobre su crecimiento sin comprobar) |

> [!CAUTION]
> Un bucle mal escrito puede generar miles de líneas de registro en segundos (34967 en unos 10 s con la errata `sleep2`). Conviene probar los bucles con pocas vueltas antes de dejarlos en marcha.

## 6. Resumen / Esquema visual

```text
 docker run / docker start
        │
        ▼
 ┌──────────────┐  docker pause   ┌────────────────┐
 │      Up      │ ──────────────► │ Up (Paused)    │
 │ (en marcha)  │ ◄────────────── │ (congelado)    │
 └──────────────┘  docker unpause └────────────────┘
        │
        │ docker stop    → SIGTERM, y a los 10 s SIGKILL
        │ docker kill    → SIGKILL inmediato
        │ el PID 1 termina por sí solo
        ▼
 ┌──────────────┐  docker start   proceso NUEVO (vuelve a Up)
 │ Exited (cód.)│ ───────────────►
 └──────────────┘
        │ docker rm
        ▼
   borrado (el registro desaparece)
```

| Orden | Señal | Proceso | Registro |
|---|---|---|---|
| `docker stop` | `SIGTERM` y `SIGKILL` | Termina | Se conserva |
| `docker kill` | `SIGKILL` | Termina | Se conserva |
| `docker restart` | como `stop` y luego arranque | Se sustituye | Se conserva |
| `docker pause` | ninguna | Congelado | Se conserva |
| `docker rm` | ninguna | No existe | **Se borra** |

## 7. Conclusión / Cierre

Un contenedor existe hasta que se borra, y su proceso con PID 1 vive hasta que termina, se pausa o se reinicia. Cómo termina depende de si ese proceso obedece `SIGTERM`: en las mediciones, 10,478 s con un `sh` que la ignora y 0,162 s con `--init`. El código de salida indica qué señal lo terminó, no quién la envió, y el registro persiste mientras el contenedor exista. Ante un contenedor que ha terminado conviene preguntarse **qué señal lo terminó**, **si hay otra evidencia de quién la envió** y **qué dice su registro**.

## 8. Preguntas de autoevaluación

Responder sin consultar la lección y comparar después con la solución.

**1. ¿Qué diferencia hay entre un contenedor `Exited` y uno `Paused`? ¿Qué le pasa al proceso en cada caso?**
<details><summary>Ver solución</summary>

En `Exited` no hay ningún proceso en ejecución: terminó y dejó un código de salida, aunque el contenedor sigue guardado y puede arrancarse con un proceso nuevo. En `Paused` los procesos siguen existiendo pero congelados, con su estado en memoria, y se reanudan en el mismo punto.
</details>

**2. ¿Qué dos señales usa `docker stop`, en qué orden y cuándo pasa de una a otra?**
<details><summary>Ver solución</summary>

Primero `SIGTERM`, que el proceso puede gestionar. Si no ha terminado al agotarse el plazo de gracia (10 s por defecto), envía `SIGKILL`, que lo termina de forma forzosa.
</details>

**3. Una parada con `sh` como PID 1 tardó 10 s y con `--init` 0,162 s. ¿Por qué?**
<details><summary>Ver solución</summary>

Un PID 1 ignora `SIGTERM` salvo que tenga un manejador, y el `sh` no lo tiene, por lo que se agota el plazo y llega `SIGKILL`. Con `--init`, el PID 1 es `docker-init`, que sí gestiona la señal y la reenvía al `sh`, que ya no es PID 1 y termina (código 143).
</details>

**4. ¿Qué diferencia hay entre salir de `docker run -it alpine sh` y de `docker exec -it reloj sh`?**
<details><summary>Ver solución</summary>

En `run -it`, el `sh` es el PID 1, así que al salir el contenedor termina y pasa a `Exited`. En `exec`, el `sh` es un proceso adicional dentro de un contenedor que ya estaba en marcha: al salir solo termina él y el contenedor sigue `Up`.
</details>

**5. Se ejecutó `docker run --name ej-error alpine echo normal; echo fallo >&2` y `docker logs` mostró solo `normal`. ¿Por qué?**
<details><summary>Ver solución</summary>

El `;` separó dos órdenes de la terminal. Docker solo recibió `docker run ... echo normal`, y `echo fallo >&2` la ejecutó la propia terminal, fuera del contenedor. Para que ambas se ejecuten dentro hay que ponerlas entre comillas en `sh -c '...'`.
</details>

**6. Un contenedor aparece como `Exited (137)`. ¿Qué se puede afirmar y qué no?**
<details><summary>Ver solución</summary>

Se puede afirmar que el proceso terminó por `SIGKILL` (128 + 9). No se puede afirmar quién la envió: pudo ser `docker kill`, `docker stop` tras el plazo de gracia o el OOM killer del kernel, y por tanto tampoco que fuera intencionado.
</details>

**7. ¿Qué pasa con el registro al parar, reiniciar y borrar un contenedor? Formula una hipótesis sobre el riesgo de que no tenga límite y cómo la comprobarías.**
<details><summary>Ver solución</summary>

Al parar o reiniciar se conserva; al borrar con `docker rm` desaparece. Hipótesis: si un contenedor escribe de forma continua y el driver `json-file` no tiene límite configurado, el archivo de registro crece en el disco del anfitrión hasta agotar el espacio libre. Verificación: localizar el archivo con `docker inspect --format '{{.LogPath}}'`, medir su tamaño en dos instantes para estimar el ritmo de crecimiento y comprobar si hay `max-size` y `max-file` configurados. No se ha ejecutado todavía.
</details>
