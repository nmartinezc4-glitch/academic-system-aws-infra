# Sistema Académico: Infraestructura en AWS, Contenedores y CI

[English](README.md)

Infraestructura como código (OpenTofu), definiciones de contenedores,
configuración de monitoreo y scripts de despliegue para ejecutar un sistema
académico en Symfony/PostgreSQL sobre AWS (`us-east-1`), además de un flujo de
GitHub Actions que revisa este repositorio en busca de errores y secretos
filtrados.

> **Alcance y atribución.** Este repositorio contiene únicamente el trabajo de
> infraestructura que escribí para un proyecto universitario en equipo:
> configuración de Docker y Compose, endurecimiento de base de datos y servidor
> web, monitoreo, infraestructura como código para AWS (OpenTofu), scripts de
> despliegue y un flujo de CI con controles de seguridad. La aplicación en sí es
> un proyecto de equipo: su código fuente, esquema SQL y datos pertenecen al
> equipo y **no** están incluidos. Tampoco se incluyen secretos, archivos de
> entorno ni estado de OpenTofu. Yo no escribí el código fuente de la
> aplicación; en mi copia del proyecto, los únicos cambios a nivel de aplicación
> que hice fueron actualizaciones de seguridad en las dependencias de PHP. La
> Licencia MIT aplica únicamente a los archivos de este repositorio.

## Qué incluye

Leyenda de estado:
- **Autónomo:** no necesita el código fuente de la aplicación para leerse o usarse con su propio fin. No todos estos archivos se validan en CI.
- **Requiere app:** necesita el código de la aplicación, o las imágenes y pila construidas a partir de él, para construirse o ejecutarse.
- **Referencia:** ligado a la estructura del proyecto original; no se ha ejecutado de principio a fin desde sus últimos cambios.

Los despliegues se ejecutaron desde el proyecto original, no desde este repositorio.

| Ruta | Estado | Propósito |
| --- | --- | --- |
| `.github/workflows/ci.yml` | Autónomo | Flujo público de CI (`pull_request` y `push` a `main`, permisos de solo lectura, acciones fijadas por SHA de commit y binarios verificados por SHA-256; ver el archivo para versiones y hashes exactos) con tres trabajos en paralelo: `checks` (archivos prohibidos, sintaxis shell con `bash -n`, escaneos Trivy de configuración y secretos), `tofu` (formato y `validate` para `infra/tofu-base` e `infra/tofu`) y `gitleaks` (árbol de trabajo e historial completo). No construye imágenes ni despliega. |
| `infra/tofu-base/` | Autónomo | Raíz de OpenTofu para presupuestos de costo en AWS (uno de ellos ignora créditos), con estado local cifrado. `imports.tf` adopta presupuestos preexistentes, así que revísalo antes de usarlo en otra cuenta. |
| `infra/tofu/` | Autónomo | Raíz de OpenTofu para el entorno desechable en AWS: repositorios ECR, rol IAM de instancia, grupo de seguridad sin reglas de entrada, instancia EC2 y bucket S3 privado. Estado local cifrado. |
| `infra/ecr/lifecycle-policy.json` | Autónomo | Política de ciclo de vida de ECR leída por `infra/tofu/ecr.tf`. |
| `monitoring/prometheus/prometheus.yml` | Autónomo | Configuración de recolección (scrape) de Prometheus. |
| `monitoring/grafana/grafana.ini` | Autónomo | Desactiva el toggle `sqlExpressions` para mitigar `CVE-2026-142621`, ya que la imagen fijada sigue siendo una versión afectada. Montado en solo lectura por `compose.yaml`. |
| `monitoring/grafana/provisioning/` | Autónomo | Aprovisionamiento de fuentes de datos y paneles de Grafana (`datasources/prometheus.yml`, `dashboards/dashboards.yml`). |
| `monitoring/grafana/dashboards/sistema-academico.json` | Autónomo | Definición del panel de Grafana. |
| `docs/grafana-dashboard.png` | Autónomo | Captura de pantalla del panel de Grafana. |
| `docker/app.env.example`, `docker/postgres.env.example` | Autónomo | Plantillas de variables de entorno de ejemplo sin secretos reales. |
| `.gitignore`, `LICENSE` | Autónomo | Reglas de exclusión de Git y Licencia MIT que cubre solo los archivos de este repositorio. |
| `Dockerfile`, `.dockerignore` | Requiere app | Definición de imagen de contenedores de la aplicación (etapas `app` y `web`) y exclusiones del contexto de construcción. Las imágenes base, la imagen `composer` usada en `COPY --from` y la directiva `syntax` del Dockerfile se referencian por etiqueta, no por digest. |
| `compose.yaml` | Requiere app | Pila local de Compose y perfil opcional de monitoreo. Las imágenes de monitoreo están fijadas por etiqueta y digest; la imagen local de PostgreSQL usa solo etiqueta de versión mayor. |
| `deploy/compose.prod.yaml` | Requiere app | Definición de Compose para producción (fija PostgreSQL por digest y espera los digests de `app` y `web` mediante variables de entorno). |
| `deploy/bootstrap.sh` | Requiere app | Script de preparación del host para el entorno de despliegue en producción. |
| `docker/app-entrypoint.sh` | Requiere app | Script de entrada (entrypoint) del contenedor de la aplicación. |
| `docker/nginx/default.conf` | Requiere app | Configuración del servidor Nginx para la pila de la aplicación. |
| `docker/db/init/` | Requiere app | Scripts locales de inicialización de PostgreSQL (`01-roles.sh`, `02-monitor-role.sql`). |
| `docker/db/init-prod/01-roles.sh` | Requiere app | Script de inicialización de roles de PostgreSQL en producción. |
| `scripts/backup.sh` | Requiere app | Script de respaldo para la pila en ejecución. |
| `scripts/publish-images.sh` | Requiere app | Construye y publica imágenes de contenedores para el despliegue en AWS. |
| `deploy/load-schema.sh` | Referencia | Script de carga de esquema conservado como referencia de la estructura del proyecto original (espera un directorio local de esquemas y un archivo de orden de carga). |
| `deploy/schema-order.example.txt` | Referencia | Plantilla de ejemplo de orden de carga de esquemas (se excluyen los nombres reales de archivos y tablas). |
| `scripts/send-bundle.sh` | Referencia | Script de transferencia de paquete conservado como referencia de la estructura del proyecto original. |

### Qué no incluye

Las siguientes categorías se excluyen intencionalmente de este repositorio:
- Código fuente de la aplicación y manifiestos de dependencias.
- Definiciones de esquema SQL y datos iniciales.
- Documentación e informes del equipo.
- Secretos, archivos de entorno con valores reales y archivos de estado de OpenTofu.
- Evidencia local de verificación que contenga identificadores de cuenta o metadatos privados.

## Arquitectura

### Pila local (`compose.yaml`)

```text
Navegador ─▶ 127.0.0.1 ─▶ web (Nginx) ─▶ app (PHP-FPM) ─▶ db (PostgreSQL)

perfil monitoring:
  Grafana ─▶ Prometheus ─▶ nginx-exporter ─▶ web
                        └▶ postgres-exporter ─▶ db
```

*(En `docs/grafana-dashboard.png` se incluye una captura de pantalla del panel local de Grafana.)*

### Entorno en AWS (`infra/tofu` e `infra/tofu-base`)

`infra/tofu` es desechable; `infra/tofu-base` es persistente.

```text
AWS (us-east-1)
  ├── Controles persistentes de costo (`infra/tofu-base`): AWS Budgets (solo notificaciones, incluido un presupuesto mensual sin créditos)
  └── Entorno desechable (`infra/tofu`):
        ├── Repositorios privados en ECR (`ecr.tf`) + política de ciclo de vida (`infra/ecr/lifecycle-policy.json`)
        ├── Bucket S3 privado (`s3.tf`)
        └── Instancia EC2 (`instance.tf`)
              ├── Rol IAM de instancia (`iam.tf`)
              ├── Grupo de seguridad sin reglas de entrada; salida TCP 80 y 443 permitida (`network.tf`; el 443 también es necesario para Session Manager)
              └── Pila de producción (`deploy/compose.prod.yaml`) accesible únicamente mediante reenvío de puertos de AWS Systems Manager Session Manager
```

## Decisiones y evidencia

Lo siguiente se comprobó sobre el despliegue original, no desde este repositorio:

- **Sin acceso entrante:** el grupo de seguridad no tiene reglas de entrada.
- **Metadatos de instancia:** IMDSv2 es obligatorio; un contenedor no pudo obtener un token.
- **Rol de base de datos con mínimo privilegio:** el rol de la aplicación no puede crear tablas ni ejecutar `COPY ... PROGRAM`.
- **Secretos basados en archivos:** los secretos de la aplicación y de la base de datos no aparecieron en `docker inspect`.
- **Etiquetas de imagen inmutables:** volver a subir una etiqueta existente con contenido distinto fue rechazado.

Decisiones sobre repositorio, monitoreo y estado:

- **Repositorio público separado construido desde una lista blanca:** exportado con `git archive` desde la copia privada para excluir por defecto código de la aplicación, esquemas SQL, documentación del equipo, secretos y archivos de estado, y luego revisado con escaneos de secretos y patrones antes de publicar.
- **Sincronización basada en parches:** las actualizaciones de infraestructura desde la copia privada se aplican mediante parches de `git diff` (excluyendo archivos específicos del repositorio) en lugar de copiar directorios completos, preservando las diferencias propias del repo público.
- **Sin versiones repetidas en la prosa:** las etiquetas fijadas, los digests y las versiones exactas de herramientas viven en `compose.yaml`, `deploy/compose.prod.yaml`, `Dockerfile`, `.github/workflows/ci.yml` e `infra/*/versions.tf` para evitar desfase en la documentación.
- **Estado local cifrado de OpenTofu:** configurado en `infra/tofu/encryption.tf` e `infra/tofu-base/encryption.tf` con una frase de paso suministrada únicamente vía `TF_VAR_state_passphrase` (nunca versionada ni guardada en `.tfvars`).
- **Mitigación del toggle de Grafana verificada por comportamiento observable:** configurar `GF_FEATURE_TOGGLES_SQLEXPRESSIONS` no desactivó el toggle en las pruebas; montar `grafana.ini` en solo lectura sí lo hizo. En `featureToggles` de `/api/frontend/settings`, la clave aparecía en `true` antes y ausente después (2026-12-23).
- **Tres presupuestos en AWS Budgets:** dos presupuestos de gasto neto (que incluyen créditos de AWS) más un presupuesto mensual sin créditos (`3 USD`, alertas al 80 % y 100 %, solo notificaciones) para vigilar el uso bruto antes de agotar créditos.

## Integración continua

El flujo público (`.github/workflows/ci.yml`) se ejecuta en `pull_request` y `push` a `main` con `permissions: contents: read`. Las acciones están fijadas por SHA completo de commit y los binarios de herramientas se verifican por SHA-256 (no se realiza verificación criptográfica de firmas en CI).

| Comportamiento verificado | Dónde se demostró |
| --- | --- |
| Versionar un archivo prohibido hace fallar el CI | PR #1 |
| Un error de sintaxis shell hace fallar el CI (`bash -n`) | PR #1 |
| Trivy señala el puerto 22 abierto a internet (`AWS-0107`, `HIGH`) | PR #1 |
| Un checksum SHA-256 alterado de Trivy hace fallar la instalación | PR #1 |
| La política de SHA completo bloquea una acción referenciada por etiqueta al preparar el trabajo | PR #1 |
| `tofu fmt` falla con archivos de OpenTofu sin formatear | PR #2 |
| `tofu validate` falla ante una referencia desconocida y un archivo faltante | PR #2 |
| Un lockfile de proveedor alterado hace fallar `tofu init` | PR #2 |
| `gitleaks` detecta un secreto genérico en el árbol de trabajo y, tras borrarlo, en el historial de Git | PR #3 |
| Un checksum SHA-256 alterado de `gitleaks` hace fallar la instalación | PR #3 |

**Qué no cubre el CI:** Trivy (versión fijada en `ci.yml`) no escanea `compose.yaml` ni `deploy/compose.prod.yaml` (comprobado); el CI no construye ni publica imágenes, no despliega en AWS y solo verifica la sintaxis de los scripts shell; no ejecuta los scripts de despliegue.

## Riesgos aceptados

*(Las cifras de vulnerabilidades se midieron el 2026-12-25 con Trivy `0.76.2`, BD de vulnerabilidades v2 `2026-12-25 19:14:42 UTC`. Las imágenes de monitoreo se escanearon con `trivy image --scanners vuln --severity HIGH,CRITICAL` sin `--ignore-unfixed`; la imagen de PostgreSQL de producción se escaneó con `--ignore-unfixed`, como se indica en su fila. Las fechas de revisión son puntos de control de mantenimiento autoimpuestos.)*

| Riesgo | Detalles y controles actuales | Fecha de revisión |
| --- | --- | --- |
| Imágenes externas y directiva `syntax` sin digest | `Dockerfile` referencia sus imágenes base, la imagen `composer` usada en `COPY --from` y la directiva `# syntax=` por etiqueta; `compose.yaml` referencia la imagen local de PostgreSQL solo por etiqueta de versión mayor. Construir con `--pull` puede descargar una imagen con menos de 14 días de antigüedad, y Trivy no comprueba la edad de la imagen. | 2026-12-30 |
| Imagen fijada de PostgreSQL en producción con vulnerabilidades corregibles | La imagen fijada en `deploy/compose.prod.yaml` reporta `1 CRITICAL` y `43 HIGH` (`44` hallazgos, `35` CVE únicos) con parche disponible (escaneada el 2026-12-25 con `trivy image --scanners vuln --severity HIGH,CRITICAL --ignore-unfixed`). El `CRITICAL` (`CVE-2025-68121`, `crypto/tls`) está en la biblioteca estándar de Go compilada dentro de `gosu`, que el entrypoint usa únicamente para pasar de `root` a `postgres`. Se evalúa como no alcanzable porque `gosu` no realiza conexiones TLS; esto no se ha verificado con `govulncheck`. Los hallazgos `HIGH` no se han evaluado individualmente aquí. El puerto de la base de datos no está publicado. | 2026-12-30 |
| Paquetes Docker y `containerd` retenidos | Los paquetes Docker y `containerd` están retenidos en el host, por lo que no reciben parches automáticos de seguridad hasta su revisión y actualización manual. | 2026-12-30 |
| Cobertura del escaneo nativo de ECR | El escaneo nativo de imágenes en ECR devuelve `None`; el control real de vulnerabilidades es Trivy antes de subir las imágenes. | 2026-12-30 |
| Versiones fijadas de herramientas en CI | Revisar las versiones fijadas de Trivy, OpenTofu y `gitleaks` en `.github/workflows/ci.yml` (seguimiento en la issue pública #4). | 2026-12-30 |
| Pila de monitoreo y `CVE-2026-142621` en Grafana | Las cuatro imágenes de monitoreo fijadas en `compose.yaml` reportan `0 CRITICAL` (escaneadas el 2026-12-25 con `trivy image --scanners vuln --severity HIGH,CRITICAL`). Grafana reporta `0 CRITICAL` y `107 HIGH` (`14` CVE únicos; `7` en `bin/grafana`, `100` en plugins incluidos) y está afectada por `CVE-2026-142621` (corregida en `13.3.4`, publicada el 2026-12-22; esperando 14 días); mitigada con `sqlExpressions = false` en `monitoring/grafana/grafana.ini` (montado en solo lectura), enlazada solo a `127.0.0.1`, sin acceso anónimo, sin usuarios `Viewer` y no desplegada en AWS. Prometheus reporta `0 CRITICAL` y `12 HIGH` (`5` CVE únicos; `6` por binario Go `prometheus`/`promtool`, `0` en paquetes del SO). Nginx exporter reporta `0 CRITICAL` y `6 HIGH` (`5` CVE únicos). Postgres exporter reporta `0 CRITICAL` y `6 HIGH` (`5` CVE únicos). | 2027-01-05 |
| Desfase de versión del helper de credenciales de ECR | `amazon-ecr-credential-helper` se instala desde Ubuntu `universe` (verificado por `apt`), pero la versión empaquetada de Ubuntu va rezagada respecto a la versión upstream. | 2027-01-15 |
| Comprobación de cifrado del bucket S3 (`AVD-AWS-0132`) | El bucket usa SSE-S3 en lugar de una clave KMS administrada por el cliente. Ignorado mediante `#trivy:ignore:AVD-AWS-0132:exp:2027-06-06` en `infra/tofu/s3.tf` (fecha conservadora de revisión, no una expiración de AWS; el CI fallará intencionalmente en esa fecha). | 2027-06-06 |
| Salida HTTP/HTTPS (`AVD-AWS-0104`) | El grupo de seguridad permite salida TCP 80 y 443 (`#trivy:ignore:AVD-AWS-0104` en `infra/tofu/network.tf`) para descargar paquetes/imágenes y para Session Manager (443). | Permanente |
| Sin terminación TLS en AWS | La instancia no tiene reglas de entrada públicas y solo se accede mediante reenvío de puertos de Session Manager. | Sin fecha |
| Integridad de herramientas solo por SHA-256 | El CI verifica los binarios descargados por SHA-256 sin verificación criptográfica de firmas. | Sin fecha |
| Cobertura limitada de análisis estático | Trivy no escanea archivos Compose; ShellCheck aún no está fijado en CI. | Sin fecha |

## Limitaciones y diferencias con el proyecto original

- **No es ejecutable por sí solo para la aplicación completa:** construir y ejecutar la aplicación requiere el código fuente en Symfony y el esquema SQL del equipo, que no forman parte de este repositorio.
- **Scripts de despliegue conservados como referencia:** `deploy/load-schema.sh` y `scripts/send-bundle.sh` se ajustaron para eliminar rutas y nombres específicos del proyecto, y no se han ejecutado de principio a fin desde sus últimos cambios.
- **Diferencias exclusivas del repositorio público:** este repositorio usa su propio `.gitignore`, `.github/workflows/ci.yml` y `LICENSE`; `Dockerfile` apunta las etiquetas de origen a este repositorio; `deploy/load-schema.sh` usa `../schema` como valor por defecto para `SCHEMA_DIR`; `deploy/schema-order.example.txt` reemplaza el archivo privado de orden de carga; `scripts/send-bundle.sh` incluye una cabecera de referencia y una ruta generalizada; se provee `infra/tofu-base/terraform.tfvars.example` como plantilla; y las descripciones de `variables.tf` están en inglés.
- **Último punto sincronizado:** sincronizado desde la copia privada hasta el commit `780a790`.

## Cómo usar

### Requisitos previos

- OpenTofu que cumpla la restricción exacta de versión en `infra/tofu/versions.tf` e `infra/tofu-base/versions.tf`.
- Docker y Docker Compose (para validar o adaptar la pila local al combinarla con una aplicación Symfony/PostgreSQL compatible).
- Credenciales de AWS CLI con permisos para `us-east-1`: necesarias **únicamente** para `tofu plan` o `tofu apply`, no para la validación local (`-backend=false` y `validate`).

### Configuración de OpenTofu y cifrado de estado

1. Copia `infra/tofu-base/terraform.tfvars.example` a `infra/tofu-base/terraform.tfvars` (ignorado por Git) y completa tus propios valores. Revisa `infra/tofu-base/imports.tf` antes de ejecutar contra una cuenta nueva de AWS, ya que adopta presupuestos preexistentes.
2. Proporciona la frase de paso para cifrar el estado (mínimo 16 caracteres) de forma interactiva para que no quede en el historial del shell ni en `.tfvars`:

```bash
read -rsp "State passphrase: " TF_VAR_state_passphrase; echo
export TF_VAR_state_passphrase
```

3. Ejecuta la validación local sin credenciales de AWS ni cambios sobre recursos en AWS:

```bash
tofu -chdir=infra/tofu-base init -lockfile=readonly -backend=false
tofu -chdir=infra/tofu-base validate
tofu -chdir=infra/tofu init -lockfile=readonly -backend=false
tofu -chdir=infra/tofu validate
```

> **Advertencia sobre estado local:** ambas raíces de OpenTofu usan `backend "local" {}` con cifrado del lado del cliente. El archivo local cifrado de estado es un punto único de fallo: si se pierde, OpenTofu pierde el seguimiento de los recursos administrados. Mantén una copia cifrada fuera del directorio de trabajo (por ejemplo en `~/tofu-state` y un respaldo externo privado).

### Notas de costo (estimaciones) y destrucción de recursos

- Ejecutar dos ciclos completos de creación y destrucción del entorno desechable en AWS costó aproximadamente **1.07 USD brutos** (~0.50 USD por ciclo, estimado antes de créditos de AWS, observado en diciembre de 2026).
- Los presupuestos de AWS de solo notificaciones no generan costo adicional; envían alertas, pero no detienen el gasto.
- **Destrucción de recursos:** `tofu destroy` aplica **únicamente** a `infra/tofu`, no a `infra/tofu-base` (que es persistente). Revisa el plan con cuidado antes de confirmar: `destroy` es irreversible y elimina la instancia, sus datos y todos los recursos gestionados en esa raíz. Respalda antes cualquier dato que quieras conservar.

## Licencia

Publicado bajo la [Licencia MIT](LICENSE). La licencia aplica únicamente a los archivos de infraestructura de este repositorio, no implica respaldo de ninguna universidad y no cubre el código de la aplicación del equipo excluido.
