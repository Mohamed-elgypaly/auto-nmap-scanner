#!/usr/bin/env bash
# auto-nmap.sh — Two-stage host discovery and service enumeration wrapper for Nmap
# Hardened against option injection, empty host lists, and unsafe paths.

set -euo pipefail

TARGET=""
OUT_DIR=""
PORTS=""
TIMING="3"
SKIP_PING=0
EMIT_XML=0

usage() {
  cat <<'EOF'
Usage:
  ./auto-nmap.sh -t <target> -o <output_dir> [options]
  ./auto-nmap.sh   # interactive prompt fallback

Options:
  -t, --target <target>   Target IPv4, CIDR (e.g. 192.168.1.0/24), IP range, or hostname
  -o, --output <dir>      Output directory for scan artifacts
  -p, --ports <spec>      Optional Nmap port range/list (e.g. 22,80,443 or 1-1000)
  -T <0-5>                Nmap timing template (default: 3)
      --pn                Skip host-discovery ping stage (-Pn) when ICMP is filtered
      --xml               Also write machine-readable XML output (report.xml)
  -h, --help              Show this help message
EOF
}

validate_target() {
  local t="$1"
  if [[ -z "$t" || "$t" == -* ]]; then
    echo "[!] Error: Target cannot be empty or start with '-'." >&2
    return 1
  fi
  if [[ ! "$t" =~ ^[A-Za-z0-9._:-]+(/[0-9]{1,3})?$ ]]; then
    echo "[!] Error: Invalid target format '$t'. Allowed: IP, CIDR, range, or RFC-1123 hostname." >&2
    return 1
  fi
}

validate_ports() {
  local p="$1"
  if [[ -n "$p" && ! "$p" =~ ^[0-9,-]+$ ]]; then
    echo "[!] Error: Invalid port specification '$p'." >&2
    return 1
  fi
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    -t|--target)
      TARGET="${2:-}"
      shift 2
      ;;
    -o|--output)
      OUT_DIR="${2:-}"
      shift 2
      ;;
    -p|--ports)
      PORTS="${2:-}"
      shift 2
      ;;
    -T)
      TIMING="${2:-}"
      shift 2
      ;;
    -T[0-5])
      TIMING="${1#-T}"
      shift
      ;;
    --pn|--Pn)
      SKIP_PING=1
      shift
      ;;
    --xml)
      EMIT_XML=1
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "[!] Unknown option: $1" >&2
      usage >&2
      exit 1
      ;;
  esac
done

if [[ -z "$TARGET" ]]; then
  read -r -p "Enter target IP, CIDR, or hostname (e.g. 192.168.1.0/24): " TARGET
fi

if [[ -z "$OUT_DIR" ]]; then
  read -r -p "Enter output directory name: " OUT_DIR
fi

validate_target "$TARGET"
validate_ports "$PORTS"

if [[ ! "$TIMING" =~ ^[0-5]$ ]]; then
  echo "[!] Error: Timing template (-T) must be an integer between 0 and 5." >&2
  exit 1
fi

if [[ -z "$OUT_DIR" || "$OUT_DIR" == -* ]]; then
  echo "[!] Error: Output directory cannot be empty or start with '-'." >&2
  exit 1
fi

if ! command -v nmap >/dev/null 2>&1; then
  echo "[!] Error: 'nmap' is not installed or not in PATH." >&2
  exit 1
fi

mkdir -p -- "$OUT_DIR"
AliveFile="${OUT_DIR}/alive_hosts.gnmap"
TargetsFile="${OUT_DIR}/IPS_targets.txt"
ReportFile="${OUT_DIR}/report.txt"
XmlFile="${OUT_DIR}/report.xml"

if [[ "$SKIP_PING" -eq 1 ]]; then
  echo "[*] --pn enabled: bypassing ping sweep and writing '$TARGET' directly to ${TargetsFile}..."
  printf '%s\n' "$TARGET" > "$TargetsFile"
else
  echo "[*] Stage 1/2: Running host discovery (-sn) against '$TARGET'..."
  nmap -sn -oG "$AliveFile" -- "$TARGET"
  awk '/Status: Up/{print $2}' "$AliveFile" | sort -u > "$TargetsFile"
fi

HOST_COUNT="$(wc -l < "$TargetsFile" | tr -d ' ')"
if [[ "$HOST_COUNT" -eq 0 ]]; then
  echo "[!] No live hosts responded during ping discovery."
  echo "    Tip: Re-run with '--pn' if ICMP/ping probes are filtered by a firewall."
  exit 0
fi

echo "[*] Stage 2/2: Enumerating services (-sV -T${TIMING}) across ${HOST_COUNT} live host(s)..."
SCAN_ARGS=(-sV "-T${TIMING}" -iL "$TargetsFile" -oN "$ReportFile")
if [[ -n "$PORTS" ]]; then
  SCAN_ARGS+=(-p "$PORTS")
fi
if [[ "$SKIP_PING" -eq 1 ]]; then
  SCAN_ARGS+=(-Pn)
fi
if [[ "$EMIT_XML" -eq 1 ]]; then
  SCAN_ARGS+=(-oX "$XmlFile")
fi

nmap "${SCAN_ARGS[@]}"
echo "[+] Scan complete. Results saved in '${OUT_DIR}/' (${ReportFile})."
