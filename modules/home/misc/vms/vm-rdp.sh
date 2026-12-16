#!/usr/bin/env bash
set -euo pipefail

# --- Defaults ---
VM_NAME=""
RDP_USER=""
RDP_PASS=""
VM_IP=""
LIBVIRT_URI="qemu:///session"
BRIDGE="virbr0"
AUTO_START=false
AUTO_STOP=false
EXTRA_ARGS=()

usage() {
  cat <<EOF
Usage: $(basename "$0") -n <vm_name> [options] [-- freerdp-args...]

Required:
  -n, --name <name>       Libvirt VM domain name

Options:
  -u, --user <username>   RDP username
  -p, --pass <password>   RDP password (default: empty)
  -i, --ip <address>      Target IP address (skips auto-detection)
  -s, --start             Start the VM if it is currently shut off
  -q, --quick             Start VM if shut off, and shut down upon exit
  -c, --connect <uri>     Libvirt URI (default: qemu:///session)
  -b, --bridge <device>   Bridge interface for ARP fallback (default: virbr0)
  -h, --help              Show this help message

Any arguments after '--' are forwarded directly to sdl-freerdp.
EOF
  exit "${1:-0}"
}

# --- Check Required Commands on PATH ---
for cmd in virsh sdl-freerdp awk ip; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    echo "Error: Required command '$cmd' is not installed or not in PATH." >&2
    exit 1
  fi
done

# --- Parse Arguments ---
while [[ $# -gt 0 ]]; do
  case "$1" in
    -n|--name)
      VM_NAME="$2"
      shift 2
      ;;
    -u|--user)
      RDP_USER="$2"
      shift 2
      ;;
    -p|--pass|--password)
      RDP_PASS="$2"
      shift 2
      ;;
    -i|--ip)
      VM_IP="$2"
      shift 2
      ;;
    -s|--start)
      AUTO_START=true
      shift
      ;;
    -q|--quick)
      AUTO_START=true
      AUTO_STOP=true
      shift
      ;;
    -c|--connect)
      LIBVIRT_URI="$2"
      shift 2
      ;;
    -b|--bridge)
      BRIDGE="$2"
      shift 2
      ;;
    -h|--help)
      usage 0
      ;;
    --)
      shift
      EXTRA_ARGS+=("$@")
      break
      ;;
    *)
      # Allow passing a standalone IP address as a positional argument
      if [[ -z "$VM_IP" && "$1" =~ ^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
        VM_IP="$1"
      else
        EXTRA_ARGS+=("$1")
      fi
      shift
      ;;
  esac
done

# --- Validate Inputs ---
if [[ -z "$VM_NAME" ]]; then
  echo "Error: VM name is required." >&2
  usage 1
fi

VIRSH="virsh -c $LIBVIRT_URI"

# --- VM State Check & Startup ---
VM_STATE="$($VIRSH domstate "$VM_NAME" 2>/dev/null || echo "unknown")"

if [[ "$VM_STATE" != "running" ]]; then
  if [[ "$AUTO_START" == true ]]; then
    echo ":: VM '$VM_NAME' is $VM_STATE. Starting..."
    $VIRSH start "$VM_NAME"
  else
    echo "Error: VM '$VM_NAME' is not running (state: $VM_STATE)." >&2
    echo "Pass -s (--start) or -q (--quick) to start it automatically." >&2
    exit 1
  fi
fi

# --- Graceful Shutdown Trap for --quick ---
cleanup() {
  if [[ "$AUTO_STOP" == true ]]; then
    echo ":: Stopping VM '$VM_NAME'..."
    $VIRSH shutdown "$VM_NAME" >/dev/null 2>&1 || true
  fi
}
trap cleanup EXIT

# --- IP Resolution Helper ---
get_ip() {
  local ip=""

  # 1. QEMU guest agent
  ip=$($VIRSH domifaddr "$VM_NAME" --source agent 2>/dev/null \
    | awk '/ipv4/ && $4 !~ /^127\./ { sub(/\/.*/, "", $4); print $4; exit }' || true)
  if [[ -n "$ip" ]]; then echo "$ip"; return 0; fi

  # 2. Libvirt DHCP leases
  ip=$($VIRSH domifaddr "$VM_NAME" --source lease 2>/dev/null \
    | awk '/ipv4/ { sub(/\/.*/, "", $4); print $4; exit }' || true)
  if [[ -n "$ip" ]]; then echo "$ip"; return 0; fi

  # 3. ARP table lookup
  ip=$(ip neigh show dev "$BRIDGE" 2>/dev/null | awk '{print $1; exit}' || true)
  if [[ -n "$ip" ]]; then echo "$ip"; return 0; fi

  return 1
}

# --- 1. Resolve IP Address ---
if [[ -z "$VM_IP" ]]; then
  echo -n ":: Resolving IP for '$VM_NAME'..."
  for _ in {1..30}; do
    if VM_IP="$(get_ip)"; then
      echo " found ($VM_IP)"
      break
    fi
    echo -n "."
    sleep 1.5
  done
  echo ""
fi

if [[ -z "$VM_IP" ]]; then
  echo "Error: Could not determine IP address for '$VM_NAME'." >&2
  echo "Pass it manually via -i <ip>." >&2
  exit 1
fi

# --- Auto-plug tap0 into virbr0 silently without password ---
sudo ip link set tap0 master virbr0

# --- 2. Wait for Windows RDP Service (Port 3389) ---
echo -n ":: Waiting for RDP on $VM_IP:3389..."
PORT_READY=false
for _ in {1..30}; do
  if timeout 1 bash -c "cat < /dev/null > /dev/tcp/$VM_IP/3389" 2>/dev/null; then
    PORT_READY=true
    echo " ready!"
    break
  fi
  echo -n "."
  sleep 1.5
done
echo ""

if [[ "$PORT_READY" == false ]]; then
  echo "Error: Timed out waiting for port 3389 on $VM_IP." >&2
  echo "Ensure Remote Desktop is enabled in Windows Settings and the network is set to 'Private'." >&2
  exit 1
fi

# --- Construct FreeRDP Command ---
RDP_CMD=(
  sdl-freerdp
  # "/f" 
  # "-sdl-connection-dialog"
  "/v:$VM_IP"
  "/dynamic-resolution"
  "/gfx:AVC444"
  "/network:lan"
  "+clipboard"
  "/sound:sys:pulse"
  "/microphone:sys:pulse"
  "/cert:ignore"
  "/p:$RDP_PASS"
)

[[ -n "$RDP_USER" ]] && RDP_CMD+=("/u:$RDP_USER")

# --- Launch Session ---
SDL_VIDEODRIVER=wayland "${RDP_CMD[@]}" "${EXTRA_ARGS[@]}"
