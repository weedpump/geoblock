#!/bin/bash

# Configuration
ACTION=""
COUNTRY=""
SET_PREFIX="geo-block-"

# Parse arguments
while [[ $# -gt 0 ]]; do
  case $1 in
    --ban)   ACTION="ban"; shift ;;
    --unban) ACTION="unban"; shift ;;
    --country) COUNTRY="${2,,}"; shift 2 ;;
    *) echo "Error: Unknown parameter $1"; exit 1 ;;
  esac
done

# Validate input
if [[ -z "$COUNTRY" ]]; then
    echo "Error: --country [ISO] required."
    exit 1
fi

SET_NAME="${SET_PREFIX}${COUNTRY}"

# Execute Ban Action
if [[ "$ACTION" == "ban" ]]; then
    echo "Fetching IP data for ${COUNTRY^^}..."
    IP_DATA=$(curl -s "https://www.ipdeny.com/ipblocks/data/countries/${COUNTRY}.zone")
    
    if [[ -z "$IP_DATA" ]]; then
        echo "Error: Failed to retrieve data for ${COUNTRY^^}."
        exit 1
    fi

    echo "Configuring firewall sets and rules..."
    # Initialize ipset with hash:net storage
    ipset create "$SET_NAME" hash:net 2>/dev/null
    
    # Insert DROP rules at top of INPUT and FORWARD chains
    iptables -C INPUT -m set --match-set "$SET_NAME" src -j DROP 2>/dev/null || iptables -I INPUT 1 -m set --match-set "$SET_NAME" src -j DROP
    iptables -C FORWARD -m set --match-set "$SET_NAME" src -j DROP 2>/dev/null || iptables -I FORWARD 1 -m set --match-set "$SET_NAME" src -j DROP

    # Clear existing entries and perform bulk population
    ipset flush "$SET_NAME"
    echo "$IP_DATA" | xargs -I {} ipset add "$SET_NAME" {} 2>/dev/null

    echo "Success: ${COUNTRY^^} is now blocked on INPUT and FORWARD chains."

# Execute Unban Action
elif [[ "$ACTION" == "unban" ]]; then
    echo "Removing block for ${COUNTRY^^}..."
    
    # Remove iptables hooks
    iptables -D INPUT -m set --match-set "$SET_NAME" src -j DROP 2>/dev/null
    iptables -D FORWARD -m set --match-set "$SET_NAME" src -j DROP 2>/dev/null
    
    # Remove ipset from kernel memory
    ipset destroy "$SET_NAME" 2>/dev/null
    
    echo "Success: Block for ${COUNTRY^^} has been removed."

else
    echo "Error: Specify --ban or --unban."
    exit 1
fi
