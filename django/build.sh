#!/usr/bin/env bash
# Compilación en Render (Build Command: "bash build.sh", con Root Directory "django").
# Render no ejecuta la línea "release:" del Procfile, así que las migraciones y los archivos estáticos se hacen aquí.
set -o errexit

pip install -r requirements.txt
python manage.py collectstatic --no-input
python manage.py migrate --no-input
# Crea el primer administrador si están definidas DJANGO_SUPERUSER_USERNAME y DJANGO_SUPERUSER_PASSWORD;
# si ya existe o faltan las variables, no hace nada.
python manage.py crear_superusuario_inicial
