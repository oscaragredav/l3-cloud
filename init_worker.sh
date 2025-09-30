#!/bin/bash

#================================================================
# Script: init_worker.sh
# Descripción: Inicializa un nodo Worker creando un bridge OVS
# y conectando las interfaces de red de datos.
#
# Parámetros:
#   $1: Nombre del bridge OVS a crear (ej: br-int)
#   $@: Nombres de las interfaces a conectar al bridge (ej: ens4)
#
#================================================================

# --- Verificación de Privilegios ---
# Se necesita ser superusuario para ejecutar comandos de ovs-vsctl.
if [ "$(id -u)" -ne 0 ]; then
  echo "Este script debe ser ejecutado con privilegios de superusuario (sudo)." >&2
  exit 1
fi

# --- Verificación de Parámetros ---
# Se requiere al menos el nombre del bridge y una interfaz.
if [ "$#" -lt 2 ]; then
  echo "Error: Faltan parámetros." >&2
  echo "Uso: $0 <nombre_ovs> <interfaz1> [interfaz2] ..." >&2
  exit 1
fi

# --- Asignación de Variables ---
OVS_BRIDGE_NAME=$1
# Se elimina el primer parámetro (nombre del bridge) de la lista de argumentos.
# El resto de argumentos ($@) serán las interfaces a conectar.
shift

# --- Protección de la Interfaz ens3 ---
for iface in "$@"; do
  # Comparamos si la interfaz actual es exactamente "ens3".
  if [ "$iface" == "ens3" ]; then
    # Si es "ens3", mostramos un error crítico y terminamos el script.
    echo "ERROR CRÍTICO: Se ha intentado modificar la interfaz de gestión 'ens3'." >&2
    echo "Esta acción está prohibida para prevenir la pérdida de conexión. Abortando." >&2
    exit 1 # Salimos con un código de error.
  fi
done

# --- Lógica Principal del Script ---

# 1. Crear un OVS local si no existe. 
# El comando 'ovs-vsctl br-exists' verifica si el bridge ya fue creado.
# El comando retorna un código de salida 0 si existe, y diferente de 0 si no.
if ! ovs-vsctl br-exists "$OVS_BRIDGE_NAME"; then
  echo "El bridge '$OVS_BRIDGE_NAME' no existe. Creándolo ahora..."
  ovs-vsctl add-br "$OVS_BRIDGE_NAME"
  echo "Bridge '$OVS_BRIDGE_NAME' creado exitosamente."
else
  echo "El bridge '$OVS_BRIDGE_NAME' ya existe. No se tomará ninguna acción."
fi

# 2. Conectar la(s) interfaz(ces) al OVS. 
# Se itera sobre todos los parámetros restantes, que son los nombres de las interfaces.
for iface in "$@"; do
  echo "Conectando la interfaz '$iface' al bridge '$OVS_BRIDGE_NAME'..."
  ovs-vsctl add-port "$OVS_BRIDGE_NAME" "$iface"
done

echo ""
echo "--- Configuración final del Worker ---"
# Muestra el estado actual de Open vSwitch para verificación.
ovs-vsctl show
echo "Inicialización del Worker finalizada."

exit 0