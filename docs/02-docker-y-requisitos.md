# 02. Comprobación de Docker y requisitos de red

**Proyecto:** Seguridad de núcleos 5G desplegados con Docker (Open5GS + UERANSIM)  
**Fase:** Preparación (Día 1)  
**Estado:** Completado. Todos los comandos son de solo lectura y no modifican el sistema.  

---

## 1. Objetivo

Comprobar que Docker funciona correctamente en el equipo, con qué privilegios puede usarlo el usuario, qué configuración de seguridad tiene el servicio (el "daemon") y si el sistema cumple los requisitos de red del plano de usuario del núcleo 5G (dispositivo `/dev/net/tun` y reenvío de paquetes). Parte de estos datos servirán después como punto de partida para los hallazgos de seguridad de la práctica.

## 2. Conceptos previos

- **Servicio (unidad de systemd):** un programa que el sistema arranca y vigila en segundo plano. Docker se ejecuta como un servicio llamado `docker`.
- **Daemon de Docker:** el proceso, ejecutado con permisos de administrador, que crea y gestiona los contenedores. Los comandos `docker ...` que escribe el usuario son solo un cliente que le envía órdenes a través de un *socket* (un fichero especial de comunicación, normalmente `/var/run/docker.sock`).
- **Grupo `docker`:** los usuarios de este grupo pueden hablar con el daemon sin usar `sudo`. Como el daemon puede crear contenedores que acceden a cualquier parte del sistema, **pertenecer a este grupo equivale en la práctica a tener permisos de administrador (root) sobre el equipo**.
- **Grupo `wheel`:** en Fedora, los usuarios de este grupo pueden usar `sudo` para ejecutar comandos como administrador.
- **Imagen y contenedor:** una imagen es el paquete de solo lectura con un programa y sus dependencias; un contenedor es una instancia en ejecución (o detenida) creada a partir de una imagen.
- **runc y containerd:** componentes de bajo nivel que Docker utiliza para crear realmente los contenedores usando funciones del kernel.
- **seccomp:** filtro del kernel que limita qué llamadas al sistema puede hacer un proceso. Docker aplica un perfil por defecto.
- **cgroupns:** *namespace* de cgroups; hace que cada contenedor vea su propia parte de la jerarquía de límites de recursos.
- **SELinux y *user namespaces* (userns):** mecanismos adicionales de aislamiento. Si no aparecen entre las opciones de seguridad de Docker, significa que Docker no los está aplicando a los contenedores.
- **Dispositivo `/dev/net/tun`:** un dispositivo del kernel que permite a un programa crear interfaces de red virtuales (túneles). El UPF del núcleo 5G lo necesita para entregar el tráfico de los usuarios.
- **Reenvío de paquetes IP (`ip_forward`):** parámetro del kernel que permite que el equipo reenvíe tráfico de una red a otra, necesario para que el tráfico 5G salga hacia Internet a través del equipo.

## 3. Estado de partida

Entorno descrito en `01-entorno-inicial.md` (Fedora 44, kernel 7.3.5, Docker 29.10.1, Docker Compose v5.8.0).

## 4. Procedimiento

```bash
systemctl is-active docker
id
docker info
docker ps -a
ls -l /dev/net/tun
sysctl net.ipv4.ip_forward
```

| Comando | Qué hace |
|---|---|
| `systemctl is-active docker` | Indica si el servicio Docker está activo |
| `id` | Muestra el usuario, su UID y los grupos a los que pertenece |
| `docker info` | Muestra la configuración y el estado del daemon de Docker |
| `docker ps -a` | Lista todos los contenedores (`-a`: también los detenidos) |
| `ls -l /dev/net/tun` | Muestra los permisos del dispositivo TUN |
| `sysctl net.ipv4.ip_forward` | Muestra el valor del reenvío de paquetes IPv4 (1 = activado) |

> **Captura recomendada:** terminal con la salida de `id` 
> ![Salida de id ](img/02-docker-data.png)
>
> y de `docker info`.  
> 
> ![Salida de docker info](img/02-docker-info.png)
> 

## 5. Resultados

| Elemento | Resultado |
|---|---|
| Servicio Docker | `active` |
| Grupos del usuario | `toutou`, `wheel`, `docker` |
| Contexto SELinux del usuario | `unconfined_u:unconfined_r:unconfined_t` |
| Cliente Docker | "Docker Engine - Community", plugins buildx v0.39.1 y compose v5.8.0 |
| Servidor Docker | 29.10.1, containerd y runc v1.5.3 |
| Controlador de almacenamiento | overlayfs (con snapshotter de containerd) |
| Controlador de logs | json-file |
| Cgroup | versión 2, controlador `systemd` |
| Opciones de seguridad del daemon | `seccomp` (perfil por defecto) y `cgroupns` |
| Recursos vistos por Docker | 16 CPUs, 11,31 GiB de memoria |
| Swarm | inactivo |
| Live Restore | desactivado |
| Cortafuegos | `iptables+firewalld` |
| Contenedores existentes (antes de la limpieza del documento 03) | 10, todos detenidos |
| Imágenes existentes (antes de la limpieza del documento 03) | 8 |
| `/dev/net/tun` | `crw-rw-rw-` (existe y es accesible para todos los usuarios) |
| `net.ipv4.ip_forward` | 1 |

## 6. Interpretación

**Resultados que permiten avanzar:**

- El servicio está activo y el usuario puede ejecutar comandos de Docker sin `sudo`, por lo que el despliegue puede hacerse desde el usuario normal.
- `/dev/net/tun` existe y el reenvío de paquetes ya está activado (Docker suele activarlo al arrancar). Son dos requisitos previsibles del UPF; se confirmarán al desplegar el núcleo.
- Los cgroups v2 con controlador `systemd` son la configuración actual recomendada.

**Observaciones relevantes para la parte de seguridad** (son observaciones preliminares, no hallazgos confirmados; se comprobarán con Docker Bench y con pruebas controladas):

1. **El usuario pertenece al grupo `docker`.** Como se explicó en los conceptos, esto equivale a tener privilegios de administrador sobre el equipo. Es habitual en entornos de laboratorio, pero es un riesgo que debe documentarse en la matriz de hallazgos.
2. **Entre las opciones de seguridad del daemon solo aparecen `seccomp` y `cgroupns`.** No aparece `selinux`, lo que sugiere que Docker no está aplicando el etiquetado de SELinux a los contenedores aunque el sistema esté en modo *Enforcing*. Tampoco aparecen `userns` (remapeo de usuarios) ni `rootless`, por lo que el usuario *root* dentro de un contenedor equivale al *root* del equipo en cuanto a identidad. Hay que confirmarlo con una prueba (por ejemplo, mirando el contexto SELinux de un proceso de contenedor) antes de afirmarlo en el informe.
3. **Live Restore desactivado** y **registro de logs `json-file` sin límite configurado visible**: son aspectos que Docker Bench suele revisar.
4. **Existen contenedores e imágenes de pruebas anteriores** (por ejemplo `ubuntu`, `hello-world` y componentes de `labspace`). Para que la línea base sea limpia y reproducible, y para que Trivy no mezcle imágenes ajenas a la práctica, conviene decidir si se eliminan antes de empezar. En este documento no se borró nada; la limpieza se realizó después y se documenta en `03-limpieza-docker.md`.

## 7. Restauración

No es necesaria: los comandos solo consultan información y no cambian ninguna configuración.

## 8. Problemas encontrados

Ninguno.

## 9. Siguiente paso

Documento 03: dejar Docker limpio (sin contenedores, imágenes ni volúmenes de laboratorios anteriores) antes de empezar el despliegue, guardando antes una copia del estado inicial.