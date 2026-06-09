#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CHART_DIR="${SCRIPT_DIR}/helm/istio-lab"
RELEASE_NAME="${RELEASE_NAME:-istio-lab}"
BOOKINFO_URL="${BOOKINFO_URL:-https://raw.githubusercontent.com/istio/istio/release-1.24/samples/bookinfo/platform/kube/bookinfo.yaml}"

usage() {
  cat <<EOF
Usage: $0 [install|upgrade|template|uninstall]

  install   - bootstrap cluster deps + helm install
  upgrade   - helm upgrade
  template  - render manifests to stdout (dry-run)
  uninstall - helm uninstall release

Env:
  RELEASE_NAME   helm release name (default: istio-lab)
  SKIP_CLUSTER   set to 1 to skip kind/istio/bookinfo bootstrap
EOF
}

bootstrap_cluster() {
  if [[ "${SKIP_CLUSTER:-0}" == "1" ]]; then
    return
  fi
  if ! kind get clusters 2>/dev/null | grep -qx 'istio-lab'; then
    kind create cluster --name istio-lab --config "${SCRIPT_DIR}/kind-config.yaml"
  fi
  if ! kubectl get ns istio-system &>/dev/null; then
    istioctl install --set profile=demo -y
  fi
  kubectl label namespace default istio-injection=enabled --overwrite
  kubectl apply -f "${BOOKINFO_URL}"
  kubectl -n istio-system patch svc istio-ingressgateway --type='json' \
    -p='[{"op":"replace","path":"/spec/ports/1/nodePort","value":30080}]' 2>/dev/null || true
}

cmd="${1:-install}"
case "${cmd}" in
  install)
    bootstrap_cluster
    helm upgrade --install "${RELEASE_NAME}" "${CHART_DIR}"
  ;;
  upgrade)
    helm upgrade "${RELEASE_NAME}" "${CHART_DIR}" "${@:2}"
  ;;
  template)
    helm template "${RELEASE_NAME}" "${CHART_DIR}" "${@:2}"
  ;;
  uninstall)
    helm uninstall "${RELEASE_NAME}"
  ;;
  *)
    usage
    exit 1
  ;;
esac
