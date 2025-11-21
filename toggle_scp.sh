#!/bin/bash
set -euo pipefail

MODE=${1:-}

if [ "$MODE" != "enable" ] && [ "$MODE" != "disable" ]; then
    echo "Usage: $0 [enable|disable]"
    echo ""
    echo "  enable  - Enable SCP (direct communication via SCP proxy)"
    echo "  disable - Disable SCP (direct NRF-based discovery)"
    exit 1
fi

echo "=========================================="
echo "Toggling SCP: $MODE"
echo "=========================================="
echo ""

# List of NFs that use SCP (exclude NRF and UPF)
NFS_WITH_SCP="amf ausf udm udr pcf bsf smf nssf"

if [ "$MODE" == "enable" ]; then
    echo "[+] Enabling SCP in NF configs..."
    
    # Uncomment scp block in each NF yaml
    for nf in $NFS_WITH_SCP; do
        if [ -f "${nf}/${nf}.yaml" ]; then
            # Enable SCP discovery (uncomment scp: and uri: lines)
            # Handle both indentation patterns:
            # Pattern 1: "      # scp:" -> "      scp:" (6 spaces - ausf/udm/udr)
            # Pattern 2: "        # scp:" -> "        scp:" (8 spaces - amf/pcf/bsf/smf/nssf)
            sed -i 's|^\(      \)# scp:$|\1scp:|g' "${nf}/${nf}.yaml"
            sed -i 's|^\(        \)# scp:$|\1scp:|g' "${nf}/${nf}.yaml"
            
            # Pattern 1: "      #   - uri:" -> "        - uri:" (6->8 spaces)
            # Pattern 2: "        #   - uri:" -> "          - uri:" (8->10 spaces)
            sed -i 's|^      #   - uri: https://scp|        - uri: https://scp|g' "${nf}/${nf}.yaml"
            sed -i 's|^        #   - uri: https://scp|          - uri: https://scp|g' "${nf}/${nf}.yaml"
            
            echo "  ✓ ${nf}"
        fi
    done
    
    # Uncomment SCP service in docker-compose.yml
    echo "[+] Enabling SCP service in docker-compose.yml..."
    # Uncomment the scp: line and all indented content until next service
    # Pattern: "  # scp:" -> "  scp:"
    # Pattern: "  #   xxx" -> "    xxx" (remove "# " prefix, preserving indentation)
    sed -i '/^  # scp:/,/^  [a-z]/ {
        /^  # scp:/ s|^  # scp:|  scp:|
        /^  #   / s|^  #   |    |
    }' docker-compose.yml
    
    # Uncomment SCP in depends_on for all services
    sed -i 's|^      # - scp$|      - scp|g' docker-compose.yml
    
    # Add SCP to restart_nfs.sh NFS list
    echo "[+] Adding SCP to restart_nfs.sh..."
    sed -i 's|^NFS="nrf ausf|NFS="nrf scp ausf|g' restart_nfs.sh
    
    # Uncomment SCP in staggered mode
    sed -i 's|^    # docker exec scp supervisorctl start scp|    docker exec scp supervisorctl start scp|g' restart_nfs.sh
    # Uncomment the sleep line immediately after the scp start command (line after docker exec scp)
    sed -i '/^    docker exec scp supervisorctl start scp/{ n; s|^    # sleep \$DELAY|    sleep \$DELAY|; }' restart_nfs.sh
    
    # Add SCP to measure_single_combo.sh NF_CONTAINERS
    echo "[+] Adding SCP to measure_single_combo.sh..."
    sed -i 's|^NF_CONTAINERS="nrf ausf|NF_CONTAINERS="nrf scp ausf|g' measure_single_combo.sh
    
    # Add SCP to 1a_collect_cpu_traces.sh NF_CONTAINERS
    echo "[+] Adding SCP to 1a_collect_cpu_traces.sh..."
    sed -i 's|^NF_CONTAINERS="nrf ausf|NF_CONTAINERS="nrf scp ausf|g' 1a_collect_cpu_traces.sh
    
    # Add SCP to 2b_measure_cpu_single.sh NF_CONTAINERS
    echo "[+] Adding SCP to 2b_measure_cpu_single.sh..."
    sed -i 's|^NF_CONTAINERS="nrf scp ausf|NF_CONTAINERS="nrf scp ausf|g' 2b_measure_cpu_single.sh
    sed -i 's|^NF_CONTAINERS="nrf ausf|NF_CONTAINERS="nrf scp ausf|g' 2b_measure_cpu_single.sh
    
    # Add SCP to 3b_test_all_nf_restarts.sh NFS_TO_TEST
    echo "[+] Adding SCP to 3b_test_all_nf_restarts.sh..."
    sed -i 's|^NFS_TO_TEST="nrf ausf|NFS_TO_TEST="nrf scp ausf|g' 3b_test_all_nf_restarts.sh
    
elif [ "$MODE" == "disable" ]; then
    echo "[+] Disabling SCP in NF configs..."
    
    # Comment out scp block in each NF yaml
    for nf in $NFS_WITH_SCP; do
        if [ -f "${nf}/${nf}.yaml" ]; then
            # Disable SCP discovery (comment scp: and uri: lines)
            # Handle both indentation patterns:
            # Pattern 1: "      scp:" -> "      # scp:" (6 spaces - ausf/udm/udr)
            # Pattern 2: "        scp:" -> "        # scp:" (8 spaces - amf/pcf/bsf/smf/nssf)
            sed -i 's|^\(      \)scp:$|\1# scp:|g' "${nf}/${nf}.yaml"
            sed -i 's|^\(        \)scp:$|\1# scp:|g' "${nf}/${nf}.yaml"
            
            # Pattern 1: "        - uri:" -> "      #   - uri:" (8->6 spaces with comment)
            # Pattern 2: "          - uri:" -> "        #   - uri:" (10->8 spaces with comment)
            sed -i 's|^        - uri: https://scp|      #   - uri: https://scp|g' "${nf}/${nf}.yaml"
            sed -i 's|^          - uri: https://scp|        #   - uri: https://scp|g' "${nf}/${nf}.yaml"
            
            echo "  ✓ ${nf}"
        fi
    done
    
    # Comment out SCP service in docker-compose.yml
    echo "[+] Disabling SCP service in docker-compose.yml..."
    # Comment the scp: line and all indented content until next service
    # Pattern: "  scp:" -> "  # scp:"
    # Pattern: "    xxx" -> "  #   xxx" (add "# " prefix after first 2 spaces)
    sed -i '/^  scp:/,/^  [a-z]/ {
        /^  scp:/ s|^  scp:|  # scp:|
        /^    / s|^    |  #   |
    }' docker-compose.yml
    
    # Comment out SCP in depends_on for all services
    sed -i 's|^      - scp$|      # - scp|g' docker-compose.yml
    
    # Remove SCP from restart_nfs.sh NFS list
    echo "[+] Removing SCP from restart_nfs.sh..."
    sed -i 's|^NFS="nrf scp ausf|NFS="nrf ausf|g' restart_nfs.sh
    
    # Comment out SCP in staggered mode
    sed -i 's|^    docker exec scp supervisorctl start scp|    # docker exec scp supervisorctl start scp|g' restart_nfs.sh
    # Comment the sleep line immediately after the scp start command (line after # docker exec scp)
    sed -i '/^    # docker exec scp supervisorctl start scp/{ n; s|^    sleep \$DELAY|    # sleep \$DELAY|; }' restart_nfs.sh
    
    # Remove SCP from measure_single_combo.sh NF_CONTAINERS
    echo "[+] Removing SCP from measure_single_combo.sh..."
    sed -i 's|^NF_CONTAINERS="nrf scp ausf|NF_CONTAINERS="nrf ausf|g' measure_single_combo.sh
    
    # Remove SCP from 1a_collect_cpu_traces.sh NF_CONTAINERS
    echo "[+] Removing SCP from 1a_collect_cpu_traces.sh..."
    sed -i 's|^NF_CONTAINERS="nrf scp ausf|NF_CONTAINERS="nrf ausf|g' 1a_collect_cpu_traces.sh
    
    # Remove SCP from 2b_measure_cpu_single.sh NF_CONTAINERS
    echo "[+] Removing SCP from 2b_measure_cpu_single.sh..."
    sed -i 's|^NF_CONTAINERS="nrf scp ausf|NF_CONTAINERS="nrf ausf|g' 2b_measure_cpu_single.sh
    
    # Remove SCP from 3b_test_all_nf_restarts.sh NFS_TO_TEST
    echo "[+] Removing SCP from 3b_test_all_nf_restarts.sh..."
    sed -i 's|^NFS_TO_TEST="nrf scp ausf|NFS_TO_TEST="nrf ausf|g' 3b_test_all_nf_restarts.sh
fi

echo ""
echo "=========================================="
echo "SCP toggle complete!"
echo ""

