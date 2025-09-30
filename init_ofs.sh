#!/bin/bash

#================================================================
# Script: init_ofs.sh (VERSIÓN RESILIENTE)
# Descripción: Inicializa el nodo OpenFlow Switch (OFS).
#              Garantiza la limpieza de interfaces y bridges previos.
#
# Parámetros:
#   $1: Nombre del bridge OVS a crear (ej: br-data)
#   $@: Nombres de todas las interfaces a conectar (ej: ens4 ens5 ens6 ens7)
#
#================================================================

# --- Verificación de Privilegios y Parámetros (sin cambios) ---
if [ "$(id -u)" -ne 0 ]; then
  echo "Este script debe ser ejecutado con privilegios de superusuario (sudo)." >&2
  exit 1
fi

if [ "$#" -lt 2 ]; then
  echo "Error: Faltan parámetros." >&2
  echo "Uso: $0 <nombre_ovs> <interfaz1> <interfaz2> ..." >&2
  exit 1
fi

# --- Asignación de Variables ---
OVS_BRIDGE_NAME=$1
shift

# --- Protección de la Interfaz ens3 ---
# Recorremos cada interfaz proporcionada como parámetro.
for iface in "$@"; do
  # Comparamos si la interfaz actual es exactamente "ens3".
  if [ "$iface" == "ens3" ]; then
    # Si es "ens3", mostramos un error crítico y terminamos el script.
    echo "ERROR CRÍTICO: Se ha intentado modificar la interfaz de gestión 'ens3'." >&2
    echo "Esta acción está prohibida para prevenir la pérdida de conexión. Abortando." >&2
    exit 1 # Salimos con un código de error.
  fi
done

# --- 1. FASE DE LIMPIEZA (Idempotencia) ---
# Esta sección resuelve los conflictos de intentos previos.

echo "--- FASE DE LIMPIEZA: Eliminando configuraciones previas ---"

# A. Intentar desconectar todas las interfaces de CUALQUIER bridge existente.
# Esto resuelve el conflicto de que 'ens4' ya esté en el bridge 'OFS'.
for iface in "$@"; do
  # ovs-vsctl del-port es seguro: solo hace algo si el puerto existe.
  # Intentamos eliminar el puerto del bridge 'OFS' (el conflictivo)
  if ovs-vsctl port-to-br "$iface" | grep -q "OFS"; then
    echo "  -> Desconectando '$iface' del bridge 'OFS'."
    ovs-vsctl del-port OFS "$iface"
  fi
done

# B. Eliminar el bridge antiguo que tenía las interfaces.
if ovs-vsctl br-exists "OFS"; then
  echo "  -> Eliminando el bridge 'OFS' antiguo para usar '$OVS_BRIDGE_NAME'."
  ovs-vsctl del-br "OFS"
fi

# C. Eliminar el bridge objetivo si existe de una ejecución fallida (ej: br-data)
if ovs-vsctl br-exists "$OVS_BRIDGE_NAME"; then
  echo "  -> Eliminando el bridge '$OVS_BRIDGE_NAME' incompleto."
  ovs-vsctl del-br "$OVS_BRIDGE_NAME"
fi

echo "--- Limpieza finalizada. Entorno listo para configuración. ---"


# --- 2. Lógica Principal del Script (Fase de Creación) ---

# 2.1. Crear el bridge OVS. (Ahora sabemos que no existe)
echo "Creando el bridge OVS central: '$OVS_BRIDGE_NAME'..."
ovs-vsctl add-br "$OVS_BRIDGE_NAME"

# 2.2. Iterar sobre cada interfaz, limpiarla y agregarla al bridge.
for iface in "$@"; do
  echo "Procesando interfaz '$iface'..."

  # Limpiar configuraciones IP de la interfaz.
  echo "  -> Limpiando cualquier dirección IP de '$iface'."
  ip addr flush dev "$iface" || { echo "Advertencia: No se pudo limpiar la IP de '$iface'. Continuando."; }

  # Agregar la interfaz como un puerto al bridge OVS.
  echo "  -> Agregando '$iface' al bridge '$OVS_BRIDGE_NAME'."
  ovs-vsctl add-port "$OVS_BRIDGE_NAME" "$iface"
done

echo ""
echo "--- Configuración final del OFS ---"
ovs-vsctl show
echo "Inicialización del OFS finalizada."

exit 0