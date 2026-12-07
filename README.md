# auto-nmap-scanner

Lightweight, ShellCheck-verified Bash wrapper around **Nmap** that automates two-stage network reconnaissance:
1. **Stage 1 — Host Discovery (`-sn`):** Sweeps a target CIDR, IP range, or host list and extracts deduplicated live hosts into `IPS_targets.txt`.
2. **Stage 2 — Service Enumeration (`-sV`):** Runs targeted version detection strictly against live hosts (or directly with `--pn` when ICMP probes are filtered).

## Security Hardening
- **Option-Injection Protection:** Rejects leading-dash targets (`-*`), validates CIDR/IP/RFC-1123 host characters, and passes `--` before target arguments so user input cannot inject arbitrary Nmap flags (such as `--script` or `-iL`).
- **Strict Shell Safety:** Runs under `set -euo pipefail`, checks prerequisites (`command -v nmap`), and exits cleanly with actionable guidance if zero hosts respond to ping discovery.

## Usage

### Non-Interactive CLI
```bash
chmod +x auto-nmap.sh

# Discover live hosts in a subnet and fingerprint running services
./auto-nmap.sh -t 192.168.1.0/24 -o lan-audit

# Scan specific ports, skip ping discovery (-Pn), and emit XML + text reports
./auto-nmap.sh -t scanme.nmap.org -o scanme-report -p 22,80,443 --pn --xml
```

### Interactive Fallback
Running `./auto-nmap.sh` with no arguments prompts interactively for the target and output folder.

## Output Artifacts
- `<output_dir>/alive_hosts.gnmap` — Greppable Stage-1 discovery output
- `<output_dir>/IPS_targets.txt` — Deduplicated list of live IP addresses
- `<output_dir>/report.txt` — Stage-2 service/version scan report (`-oN`)
- `<output_dir>/report.xml` — Optional machine-readable XML output (`--xml`)

## Legal Notice
Use only against networks and hosts you own or have explicit written authorization to test.
