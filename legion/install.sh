#!/bin/bash
# Control de ventiladores en Lenovo Legion 5 Pro 16ACH6H (Pop!_OS / Ubuntu).
#
# Deja instalado:
#   - legion-laptop via DKMS (se recompila solo en cada kernel)
#   - legiond + legiond-onresume (reaplican la curva; la EC la resetea)
#   - curva agresiva como preset "performance-ac"
#   - regla udev para el boton de maximo de la barra i3
#
# Idempotente: se puede reejecutar sin romper nada.
set -e

DIR=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" &>/dev/null && pwd)
REPO="${LLL_REPO:-$HOME/LenovoLegionLinux}"
STAMP=$(date +%Y%m%d)

if [ "$EUID" -ne 0 ]; then
    echo "Ejecutar como root: sudo $0" >&2
    exit 1
fi

# El usuario real, no root: la regla udev da permisos a su grupo.
REAL_USER="${SUDO_USER:-$USER}"

echo "=== 0/8 Comprobando hardware ==="
VENDOR=$(cat /sys/class/dmi/id/sys_vendor 2>/dev/null)
PRODUCT=$(cat /sys/class/dmi/id/product_version 2>/dev/null)
BIOS=$(cat /sys/class/dmi/id/bios_version 2>/dev/null)
echo "$VENDOR / $PRODUCT / BIOS $BIOS"
if [ "$VENDOR" != "LENOVO" ]; then
    echo "No es un Lenovo. Aborto." >&2
    exit 1
fi

echo
echo "=== 1/8 Dependencias ==="
apt-get update -qq
apt-get install -y --no-install-recommends \
    dkms build-essential "linux-headers-$(uname -r)" \
    libinih-dev git lm-sensors \
    python3-yaml python3-pip python3-build python3-installer python3-setuptools

echo
echo "=== 2/8 Fuentes de LenovoLegionLinux ==="
if [ -d "$REPO/.git" ]; then
    echo "ya existe en $REPO"
else
    git clone https://github.com/johnfanv2/LenovoLegionLinux.git "$REPO"
    chown -R "$REAL_USER:$REAL_USER" "$REPO"
fi

echo
echo "=== 3/8 CLI de Python (legion_cli) ==="
if command -v legion_cli >/dev/null 2>&1; then
    echo "ya instalado: $(command -v legion_cli)"
else
    ( cd "$REPO" && bash deploy/python_install_pip_pkg.sh )
fi

echo
echo "=== 4/8 Opciones del modulo ==="
# En kernel >=7.0 el driver in-tree lenovo_wmi_gamezone ya gestiona
# platform_profile. Si legion-laptop tambien lo registra, chocan.
cat > /etc/modprobe.d/legion-laptop.conf <<'EOF'
options legion-laptop enable_platformprofile=0
EOF
echo "/etc/modprobe.d/legion-laptop.conf"

echo
echo "=== 5/8 Modulo legion-laptop via DKMS ==="
# DKMS es lo que evita quedarse sin control de ventiladores tras actualizar
# el kernel: sin el, el .ko queda atado a la version con la que se compilo.
( cd "$REPO/kernel_module" && make dkms )

echo
echo "=== 6/8 legiond ==="
# No se usa 'make': su regla de enlace pone -linih ANTES de los objetos y
# GNU ld descarta la libreria (undefined reference to ini_parse).
cd "$REPO/extra/service/legiond"
rm -f modules/*.o ./*.o legiond legiond-ctl
CF="-O2 -Wall"
for f in modules/output.c modules/parseconf.c modules/powerstate.c \
         modules/setapply.c legiond.c legiond-ctl.c; do
    cc $CF -c "$f" -o "${f%.c}.o"
done
cc $CF modules/*.o legiond.o -o legiond -linih
cc $CF legiond-ctl.o -o legiond-ctl -linih
install -m 755 legiond /usr/bin/legiond
install -m 755 legiond-ctl /usr/bin/legiond-ctl

install -d /etc/legion_linux
[ -f /etc/legion_linux/legiond.ini ] || \
    install -m 644 "$REPO/extra/service/legiond.ini" /etc/legion_linux/legiond.ini

install -m 644 "$REPO/extra/service/legiond.service" \
        /etc/systemd/system/legiond.service
install -m 644 "$REPO/extra/service/legiond-onresume.service" \
        /etc/systemd/system/legiond-onresume.service
systemctl daemon-reload
systemctl enable --now legiond.service
systemctl enable legiond-onresume.service

echo
echo "=== 7/8 Curva agresiva ==="
# legiond ejecuta "legion_cli fancurve-write-preset-to-hw performance-ac",
# que resuelve contra /etc/legion_linux. Por eso la curva va con ESE nombre.
if [ -f /etc/legion_linux/performance-ac.yaml ] && \
   [ ! -f "/etc/legion_linux/performance-ac.yaml.bak.$STAMP" ]; then
    cp /etc/legion_linux/performance-ac.yaml \
       "/etc/legion_linux/performance-ac.yaml.bak.$STAMP"
    echo "backup: performance-ac.yaml.bak.$STAMP"
fi
install -m 644 "$DIR/fancurve-agresiva.yaml" /etc/legion_linux/performance-ac.yaml
legion_cli fancurve-write-file-to-hw /etc/legion_linux/performance-ac.yaml 2>&1 \
    | grep -v dmesg | tail -1

echo
echo "=== 8/8 Regla udev (boton de maximo) ==="
install -m 644 "$DIR/99-legion-fan.rules" /etc/udev/rules.d/99-legion-fan.rules
udevadm control --reload-rules
# Aplicar ya, sin esperar a un re-trigger del dispositivo.
P=/sys/devices/platform/legion
if [ -e "$P/fan_fullspeed" ]; then
    chgrp video "$P/fan_fullspeed" "$P/powermode"
    chmod 664 "$P/fan_fullspeed" "$P/powermode"
fi
if ! id -nG "$REAL_USER" | grep -qw video; then
    echo "AVISO: $REAL_USER no esta en el grupo 'video'."
    echo "       sudo usermod -aG video $REAL_USER  (requiere reloguear)"
fi

echo
echo "=== Verificacion ==="
H=$(for d in /sys/class/hwmon/hwmon*; do
        [ "$(cat "$d/name" 2>/dev/null)" = "legion_hwmon" ] && echo "$d" && break
    done)
if [ -n "$H" ]; then
    echo "hwmon:     $H"
    echo "RPM:       $(cat "$H/fan1_input")/$(cat "$H/fan2_input")"
    echo "CPU:       $(( $(cat "$H/temp1_input") / 1000 ))C"
else
    echo "AVISO: legion_hwmon no aparece. Revisa 'lsmod | grep legion_laptop'."
fi
echo "legiond:   $(systemctl is-active legiond.service)"
echo
echo "=== HECHO ==="
