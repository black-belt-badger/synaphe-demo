#!/usr/bin/env bash
set -euo pipefail
IFS=$'\n\t'
cd "$(dirname "$0")/.."
git rev-parse HEAD
awk '/^- completed:/{name=""; commit=""} /    commit:/{commit=$2} /    name:/{name=$2} /    version:/ && name!=""{print name, $2, commit}' stack.yaml.lock
exe=$(stack "$@" exec -- which synaphe-demo)
python3 verification/review.py "$exe"
