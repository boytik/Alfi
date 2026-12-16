#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
cat alfi/alfi/Progress.swift checks/ProgressChecks.swift | swift -
