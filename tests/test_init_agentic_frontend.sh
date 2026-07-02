#!/bin/bash
set -euo pipefail

# Setup repo root and test dir
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TEMP_DIR=$(mktemp -d)
trap 'rm -rf "$TEMP_DIR"' EXIT

# Setup mocked path
MOCK_BIN_DIR="${TEMP_DIR}/bin"
mkdir -p "$MOCK_BIN_DIR"
export PATH="${MOCK_BIN_DIR}:${PATH}"

# Mock npm
cat << 'EOF' > "${MOCK_BIN_DIR}/npm"
#!/bin/bash
set -euo pipefail
if [[ "$1" == "init" ]]; then
  echo '{}' > package.json
elif [[ "$1" == "install" ]]; then
  exit 0
elif [[ "$1" == "pkg" && "$2" == "set" ]]; then
  ARG="$3"
  if [[ "$ARG" == scripts.lint* ]]; then
    VAL=$(echo "$ARG" | cut -d= -f2-)
    jq ".scripts.lint = \"${VAL}\"" package.json > package.json.tmp && mv package.json.tmp package.json
  elif [[ "$ARG" == scripts.format* ]]; then
    VAL=$(echo "$ARG" | cut -d= -f2-)
    jq ".scripts.format = \"${VAL}\"" package.json > package.json.tmp && mv package.json.tmp package.json
  elif [[ "$ARG" == lint-staged.*.\{js,ts,jsx,tsx\}* ]]; then
    VAL=$(echo "$ARG" | cut -d= -f2-)
    if ! jq 'has("lint-staged")' package.json | grep -q true; then
      jq '. + { "lint-staged": {} }' package.json > package.json.tmp && mv package.json.tmp package.json
    fi
    jq ".[\"lint-staged\"][\"*.{js,ts,jsx,tsx}\"] = \"${VAL}\"" package.json > package.json.tmp && mv package.json.tmp package.json
  elif [[ "$ARG" == lint-staged.*.\{json,md\}* ]]; then
    VAL=$(echo "$ARG" | cut -d= -f2-)
    if ! jq 'has("lint-staged")' package.json | grep -q true; then
      jq '. + { "lint-staged": {} }' package.json > package.json.tmp && mv package.json.tmp package.json
    fi
    jq ".[\"lint-staged\"][\"*.{json,md}\"] = \"${VAL}\"" package.json > package.json.tmp && mv package.json.tmp package.json
  fi
fi
EOF
chmod +x "${MOCK_BIN_DIR}/npm"

# Mock npx
cat << 'EOF' > "${MOCK_BIN_DIR}/npx"
#!/bin/bash
set -euo pipefail
if [[ "$1" == "husky" && "$2" == "init" ]]; then
  mkdir -p .husky
fi
EOF
chmod +x "${MOCK_BIN_DIR}/npx"

# Run script
cd "$TEMP_DIR"
bash "${REPO_ROOT}/dot_local/bin/init-agentic-frontend"

# Verification
if [ ! -f "package.json" ]; then echo "Failed: package.json missing"; exit 1; fi
if [ ! -f ".eslintrc.js" ]; then echo "Failed: .eslintrc.js missing"; exit 1; fi
if [ ! -f ".prettierrc" ]; then echo "Failed: .prettierrc missing"; exit 1; fi
if [ ! -f "tsconfig.json" ]; then echo "Failed: tsconfig.json missing"; exit 1; fi
if [ ! -f ".husky/pre-commit" ]; then echo "Failed: .husky/pre-commit missing"; exit 1; fi

# Verify jq modifications
if ! jq -e '.scripts.lint' package.json > /dev/null; then echo "Failed: scripts.lint missing"; exit 1; fi
if ! jq -e '.["lint-staged"]["*.{js,ts,jsx,tsx}"]' package.json > /dev/null; then echo "Failed: lint-staged js/ts missing"; exit 1; fi

echo "init-agentic-frontend test passed!"
