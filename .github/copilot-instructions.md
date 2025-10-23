# Post-Quantum 5G Core Network (PQ_5GC) - AI Agent Instructions

## Project Overview
This is a **post-quantum cryptography (PQC) enabled 5G standalone core network testbed** based on Open5GS and UERANSIM. The architecture supports experimentation with different Key Encapsulation Mechanisms (KEMs) and Digital Signature Algorithms (DSAs) for 5G security research.

## Architecture & Core Components

### Two-Tier Docker Image Strategy
1. **Base Image** (`base/Dockerfile.base`): Builds custom OpenSSL 3.5 + LibOQS + OQS-Provider + curl with PQC support. KEMs/DSAs are selected at build time via `custom_generate.yml`.
2. **Open5GS Image** (`base/Dockerfile.open5gs`): Multi-stage build using `pq_base`, compiles Open5GS against custom crypto libraries. Accepts `--build-arg KEM_ALGORITHM=<algo>` to hardcode KEM in source (`lib/sbi/client.c`, `lib/sbi/nghttp2-server.c`).
3. **UERANSIM Image** (`ueransim/Dockerfile`): Custom fork with registration timing instrumentation from `feature/tls-measure` branch.

### Service Components (See `docker-compose.yml`)
- **5G Core NFs**: NRF, SCP, AMF, SMF, UPF, AUSF, UDM, UDR, PCF, BSF (each runs in separate container with supervisord)
- **Supporting Services**: MongoDB 4.4 (subscriber database), WebUI (commented out)
- **RAN Simulation**: UERANSIM gNB + UE containers (separate compose files: `nr-gnb.yaml`, `nr-ue.yaml`)
- **Networks**: `docker_open5gs_default` (core NFs) and `docker_open5gs_ran` (AMF-gNB interface)

### Configuration Flow
1. `.env` centralizes all config: IP addresses, MCC/MNC/TAC, subscriber data, **SIG_SCHEME** (DSA for certs), **O5GS_IMAGE** (identifies KEM variant)
2. Each NF has `<nf>_init.sh` that copies YAML template, runs `sed` substitutions from `.env` vars, then starts supervisord
3. Supervisor keeps containers alive even when NF process stops (critical for cold-start experiments)

## Critical Workflows

### Building Images
```bash
# Build base image with selected KEMs/DSAs (edit base/custom_generate.yml first)
docker build -f base/Dockerfile.base -t pq_base .

# Build Open5GS image with specific KEM (e.g., MLKEM512, HQC256)
docker build -f base/Dockerfile.open5gs --build-arg KEM_ALGORITHM=MLKEM512 -t open5gs:mlkem512 .

# Build UERANSIM (uses custom fork with timing logs)
docker build -f ueransim/Dockerfile -t m_ueransim .
```

### Certificate Generation (Run when changing SIG_SCHEME in .env)
```bash
rm -rf certs/
./gen-ca.sh          # Creates CA with DSA from .env
./gen-all.sh         # Generates certs for all NFs (calls gen-nf.sh per NF)
```
Uses OpenSSL from `/opt/openssl/bin/openssl` (set in `.env` as `SSL_BIN`). Each NF cert uses hostname pattern `<nf>.localdomain`.

### Stack Management
```bash
./up.sh              # Brings up core → gNB → UE in sequence (3x docker compose)
./down.sh            # Tears down all stacks
./reset_stack.sh     # Full reset: down → regen certs → up
```

### Running Experiments
**Cold Start Test** (`cold_start.sh`): Restarts all NFs via supervisorctl (not containers), measures UE registration time over N runs. Logs written to `/tmp/ue_times.log` in UE container.

**Warm Start Test** (`warm_start.sh`): Launches multiple UEs sequentially against running stack.

**Subscriber Management** (`mongodb/`):
```bash
docker compose up -d mongo  # Start DB first
cd mongodb
./add_subscriber.sh <IMSI> <K> <OPC>
./add_multiple.sh           # Bulk add with incremental IMSIs
./remove_all.sh             # Wipe database
```

### Data Collection
```bash
# After experiments, extract logs from UE container
docker cp ue:/tmp/ue_times.log ue_logs/ue_times.log

# Parse registration times
python3 parse_ue_times.py   # Outputs average time in nanoseconds
```

## Project-Specific Conventions

### File Naming & Structure
- Each NF has folder: `<nf>/<nf>_init.sh` (entrypoint) + `<nf>.yaml` (config template)
- Template vars use `UPPERCASE_SNAKE_CASE` matching `.env` keys (e.g., `AMF_IP`, `TLS_DIR`)
- Init scripts use `sed -i 's|VAR|'$VAR'|g'` pattern for substitution

### Supervisord Usage
- Config template: `base/nf.conf.template` → processed by `open5gs_init.sh`
- NFs run as supervisor programs, enabling `docker exec <nf> supervisorctl restart <nf>`
- This pattern allows process restarts without container restarts (key for cold-start timing)

### Custom Open5GS Modifications
- Fork: `https://github.com/saianirudhm/open5gs.git` branch `var-kem`
- KEM algorithm hardcoded at build time in `lib/sbi/client.c` and `lib/sbi/nghttp2-server.c`
- Uses custom curl/OpenSSL via `PKG_CONFIG_PATH` during meson build

### Network Function Dependency Chain
Start order (see `docker-compose.yml` `depends_on`):
1. NRF (service discovery)
2. SCP (service communication proxy)
3. AUSF, UDM, UDR, PCF, BSF
4. AMF, SMF
5. UPF

AMF has dual interfaces: control plane on `docker_open5gs_default`, N2 interface on `docker_open5gs_ran`.

## Common Pitfalls

1. **MongoDB Version**: Must use 4.4 (5.x requires AVX). Pull `mongo:4.4` explicitly.
2. **Certificate Mismatch**: Changing `SIG_SCHEME` requires `./reset_stack.sh` to regenerate all certs.
3. **KEM vs DSA**: `.env` has `SIG_SCHEME` (certs) and `O5GS_IMAGE` (identifies KEM). These are independent.
4. **Log Extraction Timing**: Must `docker cp ue:/tmp/ue_times.log` BEFORE stopping UE container.
5. **Restart vs Restart**: `./restart_nfs.sh` uses supervisorctl (process-level), not `docker restart` (container-level).

## Quick Reference Commands
```bash
# Check NF status
docker exec amf supervisorctl status

# Restart single NF
docker exec amf supervisorctl restart amf

# Launch 10 UEs with auto-increment IMSI
docker exec ue /UERANSIM/build/nr-ue -n 10 -c /UERANSIM/config/ueransim-ue.yaml

# View NF logs
docker logs -f amf                    # Container logs
tail -f log/amf.log                   # Open5GS logs (if volume mounted)
```

## Code Modification Guidelines

### Adding a New NF
1. Create `<nf>/<nf>_init.sh` + `<nf>/<nf>.yaml`
2. Add volume mount + environment in `docker-compose.yml`
3. Update `base/open5gs_init.sh` to handle `COMPONENT_NAME=<nf>`
4. Add to `restart_nfs.sh` and `gen-all.sh` if needs certs

### Changing Crypto Algorithms
1. Edit `base/custom_generate.yml` to enable/disable KEMs or DSAs
2. Rebuild base image: `docker build -f base/Dockerfile.base -t pq_base .`
3. Rebuild Open5GS: `docker build -f base/Dockerfile.open5gs --build-arg KEM_ALGORITHM=<new_kem> -t open5gs:<tag> .`
4. Update `.env`: Set `O5GS_IMAGE=open5gs:<tag>` and `SIG_SCHEME=<new_dsa>`
5. Run `./reset_stack.sh`

### Environment Variable Lookup
All runtime config lives in `.env`. Check there before modifying hardcoded values. Template processing happens in `*_init.sh` scripts using `sed`.
