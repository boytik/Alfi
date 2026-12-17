#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
cat alfi/alfi/Progress.swift checks/ProgressChecks.swift | swift -
cat alfi/alfi/DeviceRegistry.swift alfi/alfi/RemotePush.swift checks/PushChecks.swift | swift -
