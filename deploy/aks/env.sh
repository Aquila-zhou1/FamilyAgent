# Shared settings for the AKS scripts. Run everything in Azure Cloud Shell (Bash).
export LOCATION="${LOCATION:-westus}"          # must be in the subscription's allowed regions
export RG="${RG:-chess-aks-rg}"
export CLUSTER="${CLUSTER:-chess-aks}"
export NODE_SIZE="${NODE_SIZE:-Standard_B2pls_v2}"
SUB_ID="$(az account show --query id -o tsv)"
export ACR="${ACR:-chessacr${SUB_ID:0:8}}"     # registry names are global: letters and digits only
export DNS_LABEL="${DNS_LABEL:-chess-${SUB_ID:0:8}}"
export HOST="${DNS_LABEL}.${LOCATION}.cloudapp.azure.com"
