# Control de ventiladores — Lenovo Legion 5 Pro 16ACH6H

Ventiladores más agresivos y un botón de máximo en la barra de i3, sobre
[LenovoLegionLinux](https://github.com/johnfanv2/LenovoLegionLinux).

```bash
sudo ./install.sh
```

Probado en Pop!_OS 22.04, kernel 7.0.11, BIOS `GKCN65WW`.

## Qué instala

| | |
|---|---|
| `legion-laptop` | Módulo del kernel, vía **DKMS** |
| `legiond` | Reaplica la curva (arranque, resume, AC, cambio de modo) |
| `performance-ac.yaml` | Curva agresiva, en `/etc/legion_linux/` |
| `99-legion-fan.rules` | Permisos para el botón de máximo |

El bloque `FAN` de i3blocks vive en `../.config/i3blocks/scripts/fan`.

## Cosas que costaron descubrir

**DKMS no es opcional.** Sin él el módulo queda atado al kernel con el que se
compiló, y al actualizar desaparece — sin él **no hay control de ventiladores ni
lectura de RPM en absoluto**: ni `pwm*` ni `fan*_input` en hwmon. Pasó de forma
silenciosa durante meses. Si algo va raro, lo primero es `lsmod | grep legion_laptop`.

**`enable_platformprofile=0`.** Desde el kernel 7.0 el driver in-tree
`lenovo_wmi_gamezone` ya gestiona `platform_profile`; si `legion-laptop` también
lo registra, chocan. En kernel ≥7.0 el módulo además crea un dispositivo
*virtual* en vez de enlazar `PNP0C09`, que ya pertenece a `acpi-ec`.

**La curva va en `/etc/legion_linux/`, no en `~/.config/`.** `legiond` no lee
YAML directamente: ejecuta `legion_cli fancurve-write-preset-to-hw performance-ac`,
y el CLI resuelve presets contra `DEFAULT_CONFIG_DIR = /etc/legion_linux`.

**El Makefile de `legiond` tiene un bug de orden de enlace**: mete `-linih` en
`CFLAGS`, que acaba antes de los objetos, y GNU ld descarta la librería
(`undefined reference to ini_parse`). El instalador compila a mano.

**El máximo necesita modo custom.** `fan_fullspeed` solo lo respeta la EC en
`powermode` 255; en performance acepta la escritura y la revierte sin error.
La escala del `powermode` es la de WMI:

| Modo | Valor |
|---|---|
| low-power | 1 |
| balanced | 2 |
| performance | 3 |
| custom | **255** |

El modo `max-power` (224) **no existe en este modelo** — `model_v0` no declara
`has_extreme_powermode`.

**Unidades de la curva**: el `pwm` de sysfs es `RPM ÷ 39.2`. Los ventiladores
llegan a ~6000 RPM reales; el `MAX_RPM 10000` del driver es nominal.

## La curva

Tope 5800 RPM. Empieza a empujar a 42°C en vez de 54°C, que es lo que evita
llegar a los 80 tan rápido.

| CPU °C | Stock | Aquí |
|---|---|---|
| 70 | 2600 | 3400 |
| 76 | 2800 | 3800 |
| 81 | 3500 | 4200 |
| 86 | 3800 | 5400 |
| 90+ | 4200 | 5800 |

`fancurve-original-stock.yaml` es la curva de fábrica, por si hay que volver:

```bash
sudo legion_cli fancurve-write-file-to-hw fancurve-original-stock.yaml
```

## El botón

Clic izquierdo en el bloque `FAN` → ~6000 RPM. Guarda el modo de potencia
actual, salta a custom, activa `fan_fullspeed`, y al segundo clic lo restaura
todo. El LED del botón de encendido se pone morado mientras está activo: eso
lo pinta el firmware para indicar el modo custom, no se configura.

Funciona sin `sudo` gracias a la regla udev, acotada a `fan_fullspeed` y
`powermode` para el grupo `video`. El resto de `/sys/devices/platform/legion`
—límites de potencia, overclock, curva— sigue siendo solo-root. No se usa
`pkexec` porque esta máquina no tiene agente polkit corriendo.
