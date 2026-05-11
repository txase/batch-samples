#!/bin/bash
SCRIPT_DIR=$( cd -- "$( dirname -- "${BASH_SOURCE[0]}" )" &> /dev/null && pwd )
# cni config
mkdir -p /etc/cni/net.d
cp "$SCRIPT_DIR"/configs/10-containerd-net.conflist /etc/cni/net.d/10-containerd-net.conflist
# containerd config
mkdir -p /etc/containerd
cp "$SCRIPT_DIR"/configs/config.toml /etc/containerd/config.toml
# crictl config
cp "$SCRIPT_DIR"/configs/crictl.yaml /etc/crictl.yaml
# gcfsd config
cp "$SCRIPT_DIR"/configs/gcfsd.service /etc/systemd/system/gcfsd.service
# snapshotter config
mkdir -p /etc/containerd-gcfs-grpc && touch /etc/containerd-gcfs-grpc/config.toml
cp "$SCRIPT_DIR"/configs/snapshotter.service /etc/systemd/system/snapshotter.service
# Enable containerd, gcfsd and snapshotter.
systemctl stop gcfsd snapshotter containerd docker
systemctl daemon-reload
systemctl enable gcfsd snapshotter containerd docker
systemctl start gcfsd snapshotter containerd docker
