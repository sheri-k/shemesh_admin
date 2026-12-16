#!/usr/bin/env bash
set -euo pipefail

# One build serves both databases; pick one with the dashboard's toggle.
echo "Building Flutter web..."
flutter build web
echo "Done. Output: build/web/"
