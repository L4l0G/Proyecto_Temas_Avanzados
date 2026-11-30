# Sistema de Monitoreo de Equipos

Aplicación web en la nube para que el personal técnico de una organización vigile el estado de sus computadoras. Un agente instalado en cada equipo Windows reporta cada minuto el uso de CPU, memoria y disco; el sistema guarda la información, avisa cuando algo sale de lo normal y permite actuar sobre los equipos a distancia.

![Tablero de equipos](docs/tablero.png)

## Cómo funciona

1. **El agente mide el equipo.** En cada computadora corre el agente como una tarea programada de Windows. Cada minuto mide el uso de CPU, memoria y disco, y lo envía por HTTPS al servidor junto con el token de su equipo.
2. **El servidor valida y guarda.** Django comprueba el token, valida todos los datos y guarda el reporte en una transacción: si algo viene mal, no se guarda nada.
3. **Se generan las alertas.** Si una métrica supera su umbral, se crea una alerta de advertencia. Si un equipo deja de reportar más de 3 minutos, se marca como inactivo y se crea una alerta crítica.
4. **El técnico ve el estado y actúa.** El tablero muestra todos los equipos y se actualiza solo. En el detalle de cada equipo, el sistema explica qué revisar y permite detener un programa a distancia.
5. **El agente ejecuta las órdenes.** La respuesta a cada reporte incluye las órdenes pendientes de detener programas; el agente las aplica en el siguiente minuto.

![Arquitectura del sistema](docs/arquitectura.png)

### Componentes

| Componente | Dónde corre | Qué hace |
|---|---|---|
| Aplicación web (Django) | Render | Tablero, detalle de equipos, alertas, inicio de sesión y panel de administración. |
| API REST (Django REST Framework) | Render | Recibe los reportes de los agentes y gestiona el emparejamiento de equipos. |
| Base de datos (PostgreSQL) | Supabase | Equipos, historial de estados, alertas, comandos remotos, usuarios y permisos. |
| Agente de monitoreo (Python) | Cada equipo Windows | Mide el equipo, envía un reporte por minuto y cierra los programas que se le ordenen. |

### Funcionalidades

- **Tablero de equipos:** estado de todos los equipos con búsqueda y filtros por estado, ubicación y tipo de falla. Se actualiza cada minuto sin recargar la página.
- **Detalle de un equipo:** uso de CPU, memoria y disco con colores según el nivel, consejos de qué revisar y características del hardware.
- **Alertas:** panel en la campana con las alertas pendientes, las más recientes primero. Cada usuario marca las suyas como leídas y cualquiera puede marcarlas como atendidas.
- **Acciones a distancia:** detener un programa de una lista permitida, desemparejar un equipo o eliminarlo.
- **Administración:** usuarios, grupos y permisos; alta de equipos y generación de códigos de emparejamiento.
- **Modo claro y oscuro.**

### Reglas del monitoreo

| Regla | Valor |
|---|---|
| Frecuencia de reporte del agente | 1 minuto |
| Alerta de CPU alta | 85 % o más |
| Alerta de memoria alta | 90 % o más (más alta que CPU y disco porque en equipos con poca RAM un 80–85 % es normal) |
| Alerta de disco lleno | 85 % o más |
| Equipo sin respuesta | más de 3 minutos sin reportar (alerta crítica) |
| Conservación del historial | 30 días |
| Programas que se pueden detener | Brave, Microsoft Edge, PowerPoint, Excel, Word y CyberCafe |

Mientras una alerta no se atienda, no se crea otra igual para el mismo equipo. Un equipo en mantenimiento no genera alertas de "sin respuesta".

### Permisos

| Acción | Quién puede |
|---|---|
| Ver el tablero, el detalle y las alertas | Cualquier usuario con sesión |
| Detener programas, desemparejar y ver número de serie e IP | Usuarios con el permiso *Puede modificar equipo* |
| Eliminar equipos | Usuarios con el permiso *Puede eliminar equipo* |
| Entrar al panel de administración | Usuarios marcados como staff, según sus permisos |

Los botones de cada acción solo se muestran a quien tiene el permiso, y el servidor vuelve a comprobarlo en cada petición.

### Agregar un equipo

1. En el panel de administración, agrega el equipo en **Equipos** y, con la acción **Generar código de emparejamiento**, obtén un código de 6 caracteres.
2. Descarga `AgenteMonitoreo.exe` y `DesinstalarAgente.exe` de la [última versión publicada](https://github.com/L4l0G/Proyecto_Temas_Avanzados/releases/latest), cópialos a una carpeta protegida de la computadora (por ejemplo, dentro de *Archivos de programa*) y ejecuta `AgenteMonitoreo.exe` como administrador.
3. En el asistente, confirma la dirección del servidor (ya trae la de producción), pulsa **Conectar**, elige el equipo y escribe el código.
4. El agente recibe su token, crea la tarea programada y envía su primer reporte. El equipo aparece en el tablero.

Para quitarlo, ejecuta `DesinstalarAgente.exe` como administrador: borra la tarea programada, la configuración y el registro del agente.

### API del agente

La usa el agente; no requiere sesión, pero cada operación se valida con un código de un solo uso o con el token del equipo.

| Método | Ruta | Función |
|---|---|---|
| `GET` | `/api/equipos/` | Lista los equipos que esperan emparejarse. |
| `POST` | `/api/equipos/<id>/reclamar/` | Canjea el código de emparejamiento por el token del equipo (máximo 5 intentos por minuto). |
| `POST` | `/api/reportar/` | Recibe un reporte. Responde 201 si se guarda, 400 si los datos son inválidos y 403 si el token no corresponde. |

### Seguridad

- HTTPS obligatorio, con HSTS, y conexión cifrada a la base de datos.
- Contraseñas guardadas con PBKDF2; tokens de los agentes guardados solo como hash SHA-256.
- Claves y contraseñas en variables de entorno, nunca en el código.
- El agente solo cierra programas de su propia lista permitida, aunque el servidor pida otro.

## Estructura del repositorio

```
django/                  Aplicación web
  sistemamonitoreo/      Configuración del proyecto (settings, urls)
  monitoreo/             App principal: modelos, vistas, API, plantillas y pruebas
  templates/             Plantillas generales (páginas de error, panel de administración)
  build.sh               Compilación en Render
agente/                  Agente de Windows y su desinstalador (se empaquetan con PyInstaller)
assets/                  Íconos SVG
docs/                    Imágenes de este README
```

Tecnologías: Python 3.14, Django 6.1, Django REST Framework, PostgreSQL, gunicorn, WhiteNoise, psutil y PyInstaller.

## Configuración inicial

Se hace una sola vez, al clonar el repositorio. Requiere Python 3.14 y Git.

### 1. Clonar y crear el entorno virtual

```powershell
git clone https://github.com/L4l0G/Proyecto_Temas_Avanzados.git
cd Proyecto_Temas_Avanzados
python -m venv .venv
.venv\Scripts\python.exe -m pip install -r django\requirements.txt -r agente\requirements.txt
```

En VS Code, selecciona el intérprete del entorno: **Ctrl+Shift+P → Python: Select Interpreter → `.venv`**.

### 2. Crear tu archivo `.env`

El `.env` tiene contraseñas, así que **no se sube al repositorio**: cada quien tiene el suyo.

```powershell
copy django\.env.example django\.env
```

Abre `django\.env` y llénalo:

- **`DJANGO_DEBUG=True`**: déjalo así para trabajar en local. Si falta, el sistema arranca en modo producción y redirige a HTTPS.
- **`DJANGO_SECRET_KEY`**: genera una propia, no copies la de otra persona.
  ```powershell
  .venv\Scripts\python.exe -c "import secrets; print(secrets.token_urlsafe(50))"
  ```
- **Base de datos**: cada integrante usa **su propia base**, para que las pruebas de uno no afecten a los demás. Elige una opción:
  - **Supabase (recomendado, no instala nada)**: crea un proyecto gratis en [supabase.com](https://supabase.com). En **Connect**, copia la cadena del **Session pooler** (puerto 5432) y ponla en `DATABASE_URL`. Agrega `?sslmode=require` al final y reemplaza `[YOUR-PASSWORD]` por tu contraseña, sin corchetes.
  - **PostgreSQL local**: crea un usuario y una base `monitoreo` y llena las variables `DB_*`. Deja `DATABASE_URL` comentada.

> Si la contraseña tiene caracteres especiales, escríbelos codificados en `DATABASE_URL`: `@` → `%40`, `#` → `%23`, `/` → `%2F`, `:` → `%3A`.

### 3. Crear las tablas y tu usuario administrador

```powershell
cd django
..\.venv\Scripts\python.exe manage.py migrate
..\.venv\Scripts\python.exe manage.py createsuperuser
```

## Uso diario

Desde la carpeta `django`:

```powershell
..\.venv\Scripts\python.exe manage.py runserver          # http://127.0.0.1:8000
..\.venv\Scripts\python.exe manage.py test monitoreo     # pruebas
```

Después de hacer `git pull`, si alguien agregó migraciones o dependencias:

```powershell
..\.venv\Scripts\python.exe -m pip install -r requirements.txt
..\.venv\Scripts\python.exe manage.py migrate
```

## Compilar el agente

Desde la carpeta `agente`:

```powershell
..\.venv\Scripts\pyinstaller.exe AgenteMonitoreo.spec
..\.venv\Scripts\pyinstaller.exe DesinstalarAgente.spec
```

Los ejecutables quedan en `agente\dist\`, que no se sube al repositorio: se publican como archivos de una versión en **Releases** de GitHub, junto con su hash SHA-256. Instálalos en una carpeta protegida (por ejemplo, dentro de *Archivos de programa*), porque el agente corre como SYSTEM.

Para comprobar que un ejecutable descargado no fue alterado, compara su hash con el de la versión publicada:

```powershell
Get-FileHash .\AgenteMonitoreo.exe -Algorithm SHA256
```

## Reglas del equipo

- **Nunca subas** `.env`, contraseñas ni cadenas de conexión. Si necesitas compartir una, hazlo por un medio privado.
- Si cambias un modelo, crea la migración (`manage.py makemigrations`) y súbela junto con el cambio.
- Si agregas una dependencia, añádela a `django/requirements.txt` (servidor) o a `agente/requirements.txt` (agente).
- Si agregas una variable de entorno nueva, añádela también a `django/.env.example` (sin el valor real).

## Despliegue

El sistema corre en Render, con la base de datos en un proyecto de Supabase exclusivo para producción.

Configuración del servicio en Render:

| Campo | Valor |
|---|---|
| Root Directory | `django` |
| Build Command | `bash build.sh` |
| Start Command | `gunicorn sistemamonitoreo.wsgi --log-file -` |

`django/build.sh` instala las dependencias, publica los archivos estáticos, aplica las migraciones y crea el primer administrador en cada despliegue. (Render no ejecuta la línea `release:` de un Procfile.)

Variables de entorno del servicio:

- `PYTHON_VERSION=3.14`
- `DJANGO_SECRET_KEY`: una clave exclusiva de producción. Sin ella, el sistema no arranca.
- `DJANGO_DEBUG=False`
- `DJANGO_ALLOWED_HOSTS`: el dominio del sitio (por ejemplo, `mi-servicio.onrender.com`).
- `DATABASE_URL`: la cadena del Session pooler del proyecto de producción en Supabase, con `?sslmode=require` al final. No uses la de desarrollo de nadie.
- `DJANGO_SUPERUSER_USERNAME` y `DJANGO_SUPERUSER_PASSWORD`: el primer administrador. Después de crearlo se pueden borrar.
