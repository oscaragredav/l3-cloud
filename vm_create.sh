#!/bin/bash

#================================================================
# Script: vm_create.sh
# Descripción: Crea e inicia una máquina virtual, la conecta a un
#              bridge OVS y le asigna un VLAN Tag.
#
# Parámetros:
#   $1: Nombre para la nueva VM (ej: vm1)
#   $2: Nombre del bridge OVS al que se conectará (ej: br-int)
#   $3: ID de la VLAN para la VM (ej: 100)
#   $4: Puerto VNC para acceder a la consola de la VM (ej: 5901)
#
#================================================================

# --- Verificación de Privilegios ---
if [ "$(id -u)" -ne 0 ]; then
  echo "Este script debe ser ejecutado con privilegios de superusuario (sudo)." >&2
  exit 1
fi

# --- Verificación de Parámetros ---
# Este script requiere exactamente 4 parámetros para funcionar.
if [ "$#" -ne 4 ]; then
  echo "Error: Número incorrecto de parámetros." >&2
  echo "Uso: $0 <nombre_vm> <nombre_ovs> <vlan_id> <puerto_vnc>" >&2
  exit 1
fi

# --- Asignación de Variables ---
VM_NAME=$1
OVS_BRIDGE_NAME=$2
VLAN_ID=$3
VNC_PORT=$4

# Variables adicionales basadas en los parámetros
TAP_IF_NAME="tap-${VM_NAME}" # Creamos un nombre predecible para la interfaz TAP
IMAGE_NAME="cirros-0.5.1-x86_64-disk.img" # Nombre de la imagen de disco para la VM

# --- Lógica Principal del Script ---

# 1. Verificar que la imagen de la VM exista en el directorio actual.
if [ ! -f "$IMAGE_NAME" ]; then
    echo "Error: No se encuentra el archivo de imagen '$IMAGE_NAME'." >&2
    echo "Por favor, descarga la imagen de CirrOS o asegúrate de que esté en este directorio." >&2
    exit 1
fi

echo "Paso 1: Creando la interfaz de red virtual (TAP)..."
# Crea una interfaz de tipo TAP. 'ip tuntap' es la herramienta para esto.
ip tuntap add dev "$TAP_IF_NAME" mode tap

echo "Paso 2: Activando la interfaz '$TAP_IF_NAME'..."
# Activa la interfaz, similar a "encenderla".
ip link set "$TAP_IF_NAME" up

echo "Paso 3: Conectando '$TAP_IF_NAME' al bridge OVS '$OVS_BRIDGE_NAME'..."
# Agrega la interfaz TAP como un puerto en el bridge OVS.
ovs-vsctl add-port "$OVS_BRIDGE_NAME" "$TAP_IF_NAME"

echo "Paso 4: Asignando VLAN ID '$VLAN_ID' al puerto '$TAP_IF_NAME'..."
# Configura el puerto en el switch para que todo el tráfico que entre
# desde esta interfaz sea etiquetado con el VLAN ID especificado.
ovs-vsctl set port "$TAP_IF_NAME" tag="$VLAN_ID"

echo "Paso 5: Lanzando la máquina virtual '$VM_NAME'..."
# Comando para iniciar la VM usando QEMU/KVM.
qemu-system-x86_64 \
    -name "$VM_NAME" \
    -enable-kvm \
    -vnc "0.0.0.0:${VNC_PORT}" \
    -netdev tap,id="$TAP_IF_NAME",ifname="$TAP_IF_NAME",script=no,downscript=no \
    -device e1000,netdev="$TAP_IF_NAME" \
    -daemonize \
    -snapshot \
    "$IMAGE_NAME"

echo ""
echo "--- Creación de VM finalizada ---"
echo "VM Nombre: $VM_NAME"
echo "VLAN ID:   $VLAN_ID"
echo "Accesible vía VNC en el puerto: $VNC_PORT"

exit 0