#!/bin/bash
# Build ORB-SLAM3 inside the dev container (source on SSD mount).
set -euo pipefail

ORB_ROOT="${ORB_ROOT:-/workspace/dev/ORB_SLAM3}"
LOG="${ORB_ROOT}/build.log"

cd "$ORB_ROOT"
echo "=== ORB-SLAM3 build started $(date -Is) ===" | tee "$LOG"
echo "Working directory: $(pwd)" | tee -a "$LOG"

# Clean main ORB-SLAM3 build (keep Thirdparty artifacts when possible)
rm -rf build
rm -f lib/libORB_SLAM3.so
rm -rf Thirdparty/Sophus/build

if [[ ! -f Vocabulary/ORBvoc.txt && -f Vocabulary/ORBvoc.txt.tar.gz ]]; then
  echo "Extracting ORB vocabulary..." | tee -a "$LOG"
  tar -xf Vocabulary/ORBvoc.txt.tar.gz -C Vocabulary
fi

chmod +x build.sh
./build.sh 2>&1 | tee -a "$LOG"

echo "=== ORB-SLAM3 build finished $(date -Is) ===" | tee -a "$LOG"
if [[ -f "$ORB_ROOT/lib/libORB_SLAM3.so" ]]; then
  echo "SUCCESS: libORB_SLAM3.so built" | tee -a "$LOG"
  ls -la "$ORB_ROOT/lib/libORB_SLAM3.so" | tee -a "$LOG"
  exit 0
else
  echo "FAILED: libORB_SLAM3.so not found" | tee -a "$LOG"
  exit 1
fi
