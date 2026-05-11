#!/bin/bash
#
# This script is used by Batch agent which prepulls images for Batch Managed
# Container.

SCRIPT_DIR=$( cd -- "$( dirname -- "${BASH_SOURCE[0]}" )" &> /dev/null && pwd )
source "$SCRIPT_DIR"/start_containers.sh

retry_exponentially pull_image \
  "$1" \
  || { echo "Batch Managed Container fails to pull the image $1."; exit 201;}
