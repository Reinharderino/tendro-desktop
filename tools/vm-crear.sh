#!/usr/bin/env bash
# Crea la VM de pruebas de tendro-desktop: baja la última ISO de CachyOS (verificada
# con su SHA256), arma un disco de 40 GB y define la VM en libvirt (sesión de usuario,
# sin root) con aceleración 3D y DOS pantallas virtuales, para probar también la
# disposición de monitores. Después se abre la consola para instalar CachyOS.
#
# Uso: tools/vm-crear.sh            (o VMDIR=/otra/carpeta tools/vm-crear.sh)
#      SIN_3D=1 tools/vm-crear.sh   sin 3D (GNOME anda; Hyprland no)
#      GL_SPICE=1 tools/vm-crear.sh 3D directo en la consola (más fluido; falla con NVIDIA)
set -euo pipefail

NAME="${VM_NAME:-tendro-test}"
VMDIR="${VMDIR:-/mnt/steam/VMs/$NAME}"
MIRROR="${MIRROR:-https://mirror.cachyos.org/ISO/desktop}"
FALLBACK_ISO="261123"
RAM_MB="${RAM_MB:-6144}"
CPUS="${CPUS:-4}"
DISK_GB="${DISK_GB:-40}"
CONN="qemu:///session"

say()  { printf '\033[1;36m» %s\033[0m\n' "$*"; }
die()  { printf '\033[1;31m✗ %s\033[0m\n' "$*" >&2; exit 1; }

for c in curl sha256sum qemu-img virt-install virsh virt-manager; do
    command -v "$c" >/dev/null || die "falta '$c' (pacman -S qemu-desktop libvirt virt-install virt-manager)"
done
ls /usr/share/edk2/x64/OVMF_CODE*.fd &>/dev/null || ls /usr/share/edk2-ovmf/x64/OVMF_CODE*.fd &>/dev/null \
    || die "falta el firmware UEFI de las VMs: sudo pacman -S edk2-ovmf"
[[ -e /dev/kvm ]] || die "no hay /dev/kvm: activa la virtualización (VT-x/AMD-V) en la BIOS"
if virsh -c "$CONN" dominfo "$NAME" &>/dev/null; then
    die "ya existe la VM '$NAME' (bórrala con: virsh -c $CONN undefine --nvram $NAME)"
fi

mkdir -p "$VMDIR"
cd "$VMDIR"

# ── ISO: la carpeta más nueva del mirror (formato AAMMDD) ──
say "Buscando la última ISO de CachyOS…"
VER=$(curl -fsSL "$MIRROR/" | grep -oE '[0-9]{6}/' | tr -d / | sort -n | tail -1 || true)
VER="${VER:-$FALLBACK_ISO}"
ISO="cachyos-desktop-linux-$VER.iso"
say "Versión $VER"
curl -fL -C - -o "$ISO" "$MIRROR/$VER/$ISO"          # -C -: reanuda si se cortó
curl -fsSL -o "$ISO.sha256" "$MIRROR/$VER/$ISO.sha256"
say "Verificando SHA256…"
sha256sum -c "$ISO.sha256" || die "la ISO no coincide con su SHA256: bórrala y vuelve a correr"

# ── Disco ──
DISK="$VMDIR/$NAME.qcow2"
[[ -f $DISK ]] || qemu-img create -f qcow2 "$DISK" "${DISK_GB}G" >/dev/null
say "Disco: $DISK (${DISK_GB} GB, crece a medida que se usa)"

# ── VM ──
RENDER=$(ls /dev/dri/renderD* 2>/dev/null | head -1 || true)
if [[ ${SIN_3D:-0} == 1 || -z $RENDER ]]; then
    VIDEO=(--video "virtio,heads=2" --graphics "spice")
elif [[ ${GL_SPICE:-0} == 1 ]]; then
    # 3D directo en la ventana de virt-manager: más fluido, pero con NVIDIA falla
    # ("failed to create EGL image from DMA-BUF") y la consola queda negra.
    VIDEO=(--video "virtio,accel3d=yes,heads=2" --graphics "spice,gl.enable=yes,listen=none")
else
    # virgl renderizado por QEMU sin ventana (egl-headless) y entregado a spice ya
    # dibujado: funciona también con NVIDIA. heads=2 -> dos monitores virtuales.
    VIDEO=(--video "virtio,accel3d=yes,heads=2"
           --graphics "egl-headless,gl.rendernode=$RENDER"
           --graphics "spice")
fi
say "Creando la VM '$NAME' ($CPUS núcleos, $((RAM_MB / 1024)) GB RAM, 2 pantallas)…"
virt-install --connect "$CONN" \
    --name "$NAME" \
    --osinfo archlinux \
    --boot uefi,cdrom,hd \
    --cpu host-passthrough \
    --vcpus "$CPUS" --memory "$RAM_MB" \
    --disk "path=$DISK,bus=virtio,discard=unmap" \
    --disk "path=$VMDIR/$ISO,device=cdrom,bus=sata,readonly=on" \
    --import \
    --network user,model=virtio \
    "${VIDEO[@]}" \
    --noautoconsole
# Con --cdrom, virt-install saca la ISO al primer reinicio y la VM queda sin nada que
# arrancar; como disco cdrom + --import la ISO queda puesta hasta que la saques tú.

say "Abriendo la consola. Instala CachyOS con GNOME (como un usuario real)."
virt-manager --connect "$CONN" --show-domain-console "$NAME" &
cat <<MSG

Cuando termines de instalar y reiniciar dentro de la VM:
  1. Apaga la VM y saca la ISO (virt-manager → Detalles → SATA CDROM → Desconectar),
     o arrancará de nuevo el instalador.
  2. Saca el snapshot base:   virsh -c $CONN snapshot-create-as $NAME limpia "CachyOS recién instalado"
  3. Desde ahí, tools/test-vm.sh vuelve a 'limpia' y prueba el instalador.

Si la pantalla de la VM queda negra: virsh -c $CONN undefine --nvram $NAME
y vuelve a correr con SIN_3D=1 (sin 3D GNOME anda; Hyprland no).
MSG
