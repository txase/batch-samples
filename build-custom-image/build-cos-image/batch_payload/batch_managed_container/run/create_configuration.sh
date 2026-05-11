#!/bin/bash
#
# This script is used to create pod and container configuration.

function volume_to_json() {
    local -a volume_arr=("$@")
    local -a volume_json
    local volume_json_temp
    for v in "${volume_arr[@]}"
    do
      volume_json_temp=${v}
      local IFS=:
      read -r host_path container_path read_only <<< "$volume_json_temp"
      # Convert VALUE to "VALUE", escaping JSON special characters
      # Validate the readonly value in the frontend
      host_path="$(echo -n "${host_path}" | /var/lib/google/jq -R)"
      container_path="$(echo -n "${container_path}" | /var/lib/google/jq -R)"
      local IFS=' '
      volume_json+=("{\"container_path\":${container_path},\"host_path\":${host_path},\"readonly\":${read_only}}")
    done
    local IFS=','
    echo "[${volume_json[*]}]" | /var/lib/google/jq
}

function args_to_json() {
  local -a args_in=("$@")
  local -a args_json
  local arg
  for arg in "${args_in[@]}"
  do
    # Convert VALUE to "VALUE", escaping JSON special characters
    # and append to the array
    args_json+=("$(echo -n "${arg}" | /var/lib/google/jq -s -R)")
  done
  # Join JSON arg objects in a JSON array string (delimited by `,`)
  local IFS=','
  echo "[${args_json[*]}]" | /var/lib/google/jq
}

function envs_to_json() {
  local -a envs_in=("$@")
  local -a envs_json_temp
  local env_json
  local env
  for env in "${envs_in[@]}"; do
    # Convert KEY=VALUE to {"key": "KEY", "value": "VALUE"}
    # Use jq to escape special chars in KEY and VALUE
    env_json="$(echo -n "${env}" | /var/lib/google/jq -s -R)"
    envs_json_temp+=("{\"key\":${env_json/=/\",\"value\":\"}}")
  done
  # Join JSON arg objects in a JSON array string (delimited by `,`)
  local IFS=','
  echo "[${envs_json_temp[*]}]" | /var/lib/google/jq
}

function create_configuration() {
  local -n _args=$1
  local -n _command=$2
  local -n _envs=$3
  local -r image=$4
  local -n _volume=$5
  local -r working_dir=$6

  local -r uuid=$(uuidgen)
  args_json=$(args_to_json "${_args[@]}")
  envs_json=$(envs_to_json "${_envs[@]}")
  volume_json=$(volume_to_json "${_volume[@]}")
  if [[ -n ${command} ]]
  then
    # Add double quotes to the command if the command is not empty.
    command="\"${command}\""
  fi

  echo "Creating container configuration files..."

  POD_NAME="pod-${uuid}"
  POD_FILE="./${POD_NAME}.json"
  cat > "/var/lib/google/${POD_FILE}" <<EOF
{
  "metadata": {
    "name": "${POD_NAME}",
    "namespace": "default",
    "attempt": 1
  },
  "linux": {
    "security_context": {
      "namespace_options" : {
        "network": 2
      }
    }
  },
  "log_directory": "/tmp/"
}
EOF
  CONTAINER_NAME=container-${uuid}
  CONTAINER_FILE=./${CONTAINER_NAME}.json
  cat > "/var/lib/google/${CONTAINER_FILE}" <<-EOF
{
  "metadata": {
    "name": "${CONTAINER_NAME}"
  },
  "image": {
    "image": "${image}"
  },
  "command": [
    ${command}
  ],
  "args": ${args_json[0]},
  "working_dir": "${working_dir}",
  "envs": ${envs_json[0]},
  "mounts": ${volume_json[0]},
  "log_path": "container-${uuid}.log"
}
EOF
}
