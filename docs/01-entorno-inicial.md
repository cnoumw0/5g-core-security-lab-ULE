# 01. Verificación del entorno de trabajo

**Proyecto:** Seguridad de núcleos 5G desplegados con Docker (Open5GS + UERANSIM)
**Fase:** Preparación (Día 1)
**Estado:** Entorno verificado; falta comprobar el funcionamiento de Docker (documento 02)

---

## 1. Objetivo

Antes de instalar o desplegar nada, es necesario conocer con precisión el equipo en el que se realizará toda la campaña experimental. Este documento recoge qué sistema operativo, qué versión del kernel, qué herramientas y qué recursos (memoria y disco) están disponibles, y explica qué implica cada dato para el resto de la práctica. Registrar estas versiones desde el principio permite que cualquier otra persona pueda reproducir el entorno y que los resultados puedan compararse más adelante.

## 2. Conceptos previos

- **Sistema operativo (SO):** el programa base que gestiona el hardware y permite ejecutar el resto de programas. Aquí es **Fedora Linux**, una distribución de Linux.
- **Kernel (núcleo):** la parte central del sistema operativo. Controla la memoria, los procesos, la red y el acceso a los dispositivos, y es el componente que Docker utiliza para aislar los contenedores.
- **Contenedor:** un proceso (o grupo de procesos) que se ejecuta aislado del resto del sistema, pero compartiendo el kernel del equipo anfitrión.
- **Docker / Podman:** herramientas para crear y ejecutar contenedores. **Docker Compose** permite arrancar varios contenedores a la vez a partir de un fichero de configuración.
- **SELinux:** un mecanismo de seguridad del kernel que restringe qué puede hacer cada proceso, incluso si se ejecuta como administrador. En modo *Enforcing* bloquea activamente lo que la política no permite.
- **cgroups (grupos de control):** funcionalidad del kernel que limita y mide los recursos (CPU, memoria...) que usa un conjunto de procesos. Docker la utiliza para los límites de recursos de los contenedores.

## 3. Comandos ejecutados

Todos son de **solo lectura**: consultan información y no modifican el sistema.

```bash
cat /etc/os-release
uname -r
git --version
docker --version
docker compose version
podman --version
free -h
df -h /
getenforce
stat -fc %T /sys/fs/cgroup
```

| Comando | Qué hace |
|---|---|
| `cat /etc/os-release` | Muestra el nombre y la versión de la distribución |
| `uname -r` | Muestra la versión del kernel en ejecución |
| `git --version` | Versión de Git (control de versiones) |
| `docker --version` | Versión de Docker |
| `docker compose version` | Versión de Docker Compose |
| `podman --version` | Versión de Podman |
| `free -h` | Memoria RAM y swap, en unidades legibles (`-h`) |
| `df -h /` | Espacio en disco de la partición raíz |
| `getenforce` | Modo de funcionamiento de SELinux |
| `stat -fc %T /sys/fs/cgroup` | Tipo de sistema de ficheros de cgroups (indica su versión) |

> **Captura recomendada:** terminal con la salida completa de los comandos.
> Guardar como `img/01-entorno-salida.png`.
>
> ![Salida de los comandos de verificación del entorno](img/01-entorno-salida.png)

## 4. Resultados obtenidos

| Elemento | Resultado |
|---|---|
| Sistema operativo | Fedora Linux 44 (Forty Four) |
| Kernel | 7.3.5-200.fc44.x86_64 |
| Git | 2.56.1 |
| Docker | 29.10.1 (build c48360f) |
| Docker Compose | v5.8.0 |
| Podman | 5.8.9 |
| Memoria RAM | 11 GiB total, 7,7 GiB disponibles |
| Swap | 8 GiB, sin usar |
| Disco (`/`) | 475 GB totales, 433 GB libres |
| SELinux | Enforcing |
| cgroups | `cgroup2fs` |

## 5. Interpretación de cada resultado

- **Fedora 44, kernel 7.3.5.** El sufijo `x86_64` indica una arquitectura de 64 bits, y `fc44` que el paquete del kernel procede de Fedora 44. Es un kernel muy reciente, por lo que cualquier componente que dependa de un módulo de kernel externo podría presentar problemas de compatibilidad. Es uno de los motivos para elegir Open5GS como primer núcleo.
- **Docker, Docker Compose, Podman y Git instalados.** No es necesario instalar nada de esto. Que Docker y Podman convivan es normal en Fedora, pero debe tenerse presente, porque ambos pueden ocupar los mismos puertos o redes.
- **Memoria.** El dato relevante es la memoria *disponible* (7,7 GiB), que es la que pueden usar nuevos programas sin recurrir al swap. Para un núcleo 5G con simulador y herramientas de seguridad debería ser suficiente, aunque es una estimación que se confirmará durante el despliegue; conviene cerrar aplicaciones pesadas durante las pruebas.
- **Disco.** Los 433 GB libres son más que suficientes para imágenes de contenedores, SBOM, logs y capturas.
- **SELinux en Enforcing.** El sistema aplica activamente su política. Puede afectar al montaje de directorios del equipo dentro de los contenedores (a veces requiere opciones de etiquetado como `:z`), y forma parte del estudio de aislamiento de la práctica. Si Docker lo utiliza o no se comprobará con `docker info`.
- **cgroups v2.** El valor `cgroup2fs` indica la versión 2 (jerarquía unificada), la usada actualmente por Docker para limitar recursos.

## 6. Conclusión

El equipo cumple los requisitos básicos para comenzar: dispone de las herramientas principales, de memoria y disco suficientes, y de un sistema con SELinux y cgroups v2 que resultan relevantes para el estudio de aislamiento. Quedan por verificar el estado del servicio Docker, los permisos del usuario para usarlo y los requisitos de red del núcleo 5G.

## 7. Siguiente paso

Documento 02: comprobar que el servicio Docker está activo, que el usuario puede ejecutar contenedores, la configuración de seguridad que muestra `docker info` y la disponibilidad de `/dev/net/tun` y del reenvío de paquetes, necesarios para el plano de usuario del núcleo 5G.
