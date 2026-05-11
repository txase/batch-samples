#!/bin/bash
#
# This script is used by Batch agent which launches Batch Managed Containers.

SCRIPT_DIR=$( cd -- "$( dirname -- "${BASH_SOURCE[0]}" )" &> /dev/null && pwd )
source "$SCRIPT_DIR"/create_configuration.sh
source "$SCRIPT_DIR"/start_containers.sh

###########################
# The command line: helper#
###########################
display_help() {
    echo "This script is used for launching containers by the Batch Agent."
    echo "Usage: bmc run [options...]"
    echo
    echo "options:"
    echo "   -a       Args for the Command."
    echo "   -c       Command to execute."
    echo "   -e       Environment variable to set in the container."
    echo "   -h       Display this help text."
    echo "   -i       The Url to pull the container image from."
    echo "   -v       Volumes to mount(bind mount) from the host machine files or directories into the container."
    echo "   -w       Current working directory of the command."
    exit 0
}

args=()
command=()
envs=()
image=''
working_dir='/'
volume=()
while getopts 'a:c:e:hi:v:w:' flag; do
  case "${flag}" in
    a) args+=("${OPTARG}");;
    c) command+=("${OPTARG}");;
    e) envs+=("${OPTARG}");;
    h) display_help;;
    i) image="${OPTARG}";;
    v) volume+=("${OPTARG}");;
    w) working_dir="${OPTARG}";;
    *) echo "Error: Unexpected option found!"
       exit 1;;
  esac
done

create_configuration \
  args \
  command \
  envs \
  "${image}" \
  volume \
  "${working_dir}" \
  || { echo "Batch Managed Container fails to create container configurations."; exit 200;}

start_container \
  "${POD_NAME}" \
  "${POD_FILE}" \
  "${CONTAINER_NAME}" \
  "${CONTAINER_FILE}"
