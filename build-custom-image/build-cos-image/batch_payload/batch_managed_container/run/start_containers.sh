#!/bin/bash
#
# This script is used for image pulling and starting containers.

function pull_image() {
  local -r image="$1"
  echo "Pulling images ${image}..."

  local token
  token=$(sudo -g nobody /usr/share/google/get_metadata_value service-accounts/default/token | jq -r ".access_token")
  crictl pull --creds="oauth2accesstoken:${token}" "${image}"
}

# Retries command until successful or up to 300 attempts.
# Sleeps for 1 second between the attempts.
# Suitable for retrying commands with credentials because
# it doesn't log any information
function retry_quiet() {
  local -r cmd=("$@")
  local -r max_retries=300
  local -r retry_delay=1

  for ((i = 1; i < ${max_retries}; i++)); do
    if "${cmd[@]}"; then
      return 0
    fi
    sleep "${retry_delay}"
  done

  # Let any final error propagate all the way out to any error traps.
  "${cmd[@]}"
}

# Retries command until successful or up to 3 attempts. The sleep
# time increase exponentially. This function is used to handle
# requests which can fail due to transient issues.
function retry_exponentially() {
  local -r cmd=("$@")
  local -r max_retries=3
  local retry_delay=2

  for ((i = 1; i < ${max_retries}; i++)); do
    if "${cmd[@]}"; then
      return 0
    fi
    sleep "${retry_delay}"
    retry_delay=(2 * retry_delay)
  done

  # Let any final error propagate all the way out to any error traps.
  "${cmd[@]}"
}

# Returns whether container is stopped according to the inspect command
function container_stopped() {
  local -r con_id="$1"

  local state
  state=$(crictl inspect \
    --output go-template --template '{{.status.state}}' "${con_id}")
  [[ "${state}" != "CONTAINER_RUNNING" ]]
}

function start_container() {
  local -r pod_name=$1
  local -r pod_file=$2
  local -r container_name=$3
  local -r container_file=$4

  # Clean up when the program is interrupted.
  trap 'clean_up_and_exit ${pod_name} ${pod_file} ${container_name} ${container_file}' SIGTERM
  retry_exponentially crictl runp /var/lib/google/"${pod_file}" \
  || { echo "Batch Image streaming failed to run a pod for containers."; clean_up "${pod_name} ${pod_file} ${container_name} ${container_file}"; exit 202;}
  pod_id=$(crictl pods --name "${pod_name}" -q)
  retry_exponentially crictl create "${pod_id}" /var/lib/google/"${container_file}" /var/lib/google/"${pod_file}" \
  || { echo "Batch Image streaming failed to create a container."; clean_up "${pod_name} ${pod_file} ${container_name} ${container_file}"; exit 203;}
  container_id=$(crictl ps --name "${container_name}" -q -a)
  retry_exponentially crictl start "${container_id}" \
  || { echo "Batch Image streaming failed to start a container."; clean_up "${pod_name} ${pod_file} ${container_name} ${container_file}"; exit 204;}
  retry_exponentially crictl attach "${container_id}" \
  || { echo "Batch Image streaming failed to attach a container."; clean_up "${pod_name} ${pod_file} ${container_name} ${container_file}"; exit 205;}

  # crictl attach does not output the exit status of the container. We must
  # instead get this from crictl inspect.
  retry_quiet container_stopped "${container_id}"

  local exit_code
  exit_code=$(crictl inspect \
        --output go-template --template '{{.status.exitCode}}' "${container_id}")
  # Clean up when container is finished.
  clean_up "${pod_name}" "${pod_file}" "${container_name}" "${container_file}"
  echo "Task exit code is ${exit_code}"
  exit "$exit_code"
}

function clean_up_and_exit() {
  local -r pod_name=$1
  local -r pod_file=$2
  local -r container_name=$3
  local -r container_file=$4

  clean_up "${pod_name}" "${pod_file}" "${container_name}" "${container_file}"
  echo "Batch Image streaming has been interrupted."
  exit 206
}

function clean_up() {
  local -r pod_name=$1
  local -r pod_file=$2
  local -r container_name=$3
  local -r container_file=$4

  echo "Cleaning up Image streaming configs..."
  pod_id=$(crictl pods --name "${pod_name}" -q)
  container_id=$(crictl ps --name "${container_name}" -q -a)
  # Stop pod will stop running containers.
  crictl stopp "${pod_id}" 2> /dev/null
  # Containers in running state cannot be removed.
  crictl rm "${container_id}" 2> /dev/null
  crictl rmp "${pod_id}" 2> /dev/null
  # Clean up configurations.
  rm /var/lib/google/"${container_file}" 2> /dev/null
  rm /var/lib/google/"${pod_file}" 2> /dev/null
}
