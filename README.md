# Seguridad de núcleos 5G desplegados con Docker

Práctica de investigación que evalúa la postura de seguridad de un núcleo 5G desplegado con Docker (inicialmente **Open5GS**, validado con **UERANSIM**) y comprueba si los problemas detectados por herramientas de seguridad se traducen en riesgos reales para sus funciones (AMF, SMF, NRF, UPF...).

Herramientas: **Docker Bench for Security** (host, daemon y contenedores), **Trivy** (imágenes, dependencias, CVE, secretos, SBOM) y **Falco** (comportamiento en ejecución).

## Entorno

| Elemento | Valor |
|---|---|
| Sistema operativo | Fedora Linux 44 |
| Kernel | 7.3.5-200.fc44.x86_64 |
| Docker / Compose | 29.10.1 / v5.8.0 |
| SELinux / cgroups | Enforcing / v2 |

## Estructura del repositorio

```text
├── README.md
├── docs/       # Documentación paso a paso (cada fichero explica un paso)
├── deploy/     # Ficheros Compose y configuraciones
├── scripts/    # Scripts de pruebas y de restauración
├── results/    # JSON, SBOM, alertas de Falco, logs y capturas
└── matrix/     # Matriz hallazgo-validación-impacto-mitigación
```

## Índice de documentación

| Documento | Contenido |
|---|---|
| [`docs/00-plantilla.md`](docs/00-plantilla.md) | Plantilla para documentar cada paso |
| [`docs/01-entorno-inicial.md`](docs/01-entorno-inicial.md) | Verificación del equipo y versiones |
| [`docs/02-docker-y-requisitos.md`](docs/02-docker-y-requisitos.md) | Estado de Docker y requisitos de red |

## Estado

En curso: preparación del entorno y despliegue de la línea base.

## Arrancar y detener el laboratorio

Requisito: haber completado el despliegue descrito en
[docs/04](docs/04-localizacion-despliegue.md).

```bash
./scripts/iniciar-laboratorio.sh   # arranca núcleo, gNB y UE y prueba el tráfico
./scripts/detener-laboratorio.sh   # detiene todo y conserva los abonados
```
