#!/bin/bash
# Toggle internal laptop keyboard (ITE Device)
# Detecta dinámicamente los IDs del teclado interno

DEVICE_PATTERN="ITE.*Device.*8910.*Keyboard"

# Obtener todos los IDs que coincidan con el patrón
IDS=$(xinput list | grep -iE "$DEVICE_PATTERN" | grep -oP 'id=\K\d+')

if [ -z "$IDS" ]; then
    notify-send "Teclado portátil" "Error: No se encontró el dispositivo" -t 3000
    exit 1
fi

# Obtener el estado del primer dispositivo encontrado
FIRST_ID=$(echo "$IDS" | head -1)
ENABLED=$(xinput list-props "$FIRST_ID" 2>/dev/null | grep "Device Enabled" | awk '{print $NF}')

if [ "$ENABLED" = "1" ]; then
    for id in $IDS; do
        xinput disable "$id" 2>/dev/null
    done
    notify-send "Teclado portátil" "Desactivado" -t 2000
else
    for id in $IDS; do
        xinput enable "$id" 2>/dev/null
    done
    notify-send "Teclado portátil" "Activado" -t 2000
fi
