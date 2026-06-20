#!/bin/bash
set -euo pipefail

# Resolve the repository root and script path
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SCRIPT_TO_TEST="$REPO_ROOT/dot_local/bin/init-agentic-frontend"

# Setup temporary directory for the test
TEMP_DIR=$(mktemp -d)
trap 'rm -rf "$TEMP_DIR"' EXIT

cd "$TEMP_DIR"

# Create a mock bin directory to override npm and npx
mkdir -p "$TEMP_DIR/bin"
export PATH="$TEMP_DIR/bin:$PATH"

# Mock npm
cat << 'EOF' > "$TEMP_DIR/bin/npm"
#!/bin/bash
if [[ "$1" == "init" && "$2" == "-y" ]]; then
  echo "{}" > package.json
  exit 0
elif [[ "$1" == "install" ]]; then
  exit 0
elif [[ "$1" == "pkg" && "$2" == "set" ]]; then
  # Parse key=value
  KEY_VAL="${3}"
  KEY="${KEY_VAL%%=*}"
  VAL="${KEY_VAL#*=}"

  if [[ "$KEY" == scripts.* ]]; then
    SCRIPT_NAME="${KEY#scripts.}"
    jq ".scripts[\"$SCRIPT_NAME\"] = \"$VAL\"" package.json > package.json.tmp && mv package.json.tmp package.json
  elif [[ "$KEY" == lint-staged.* ]]; then
    # Unquoted pattern because bash strips quotes
    PATTERN="${KEY#lint-staged.}"
    if [ ! -f package.json ]; then echo "{}" > package.json; fi
    # Create lint-staged object if not exists, then set the key
    jq ".[\"lint-staged\"] //= {} | .[\"lint-staged\"][\"$PATTERN\"] = \"$VAL\"" package.json > package.json.tmp && mv package.json.tmp package.json
  fi
  exit 0
fi
echo "npm mock received: $*"
exit 0
EOF
chmod +x "$TEMP_DIR/bin/npm"

# Mock npx
cat << 'EOF' > "$TEMP_DIR/bin/npx"
#!/bin/bash
if [[ "$1" == "husky" && "$2" == "init" ]]; then
  mkdir -p .husky
  exit 0
fi
echo "npx mock received: $*"
exit 0
EOF
chmod +x "$TEMP_DIR/bin/npx"

# Ensure jq is available for our mocks
if ! command -v jq &> /dev/null; then
  echo "Error: jq is required for tests"
  exit 1
fi

echo "Running script..."
bash "$SCRIPT_TO_TEST"

echo "Verifying outputs..."

if [ ! -f "package.json" ]; then
  echo "Error: package.json not created"
  exit 1
fi

if [ ! -f ".prettierrc" ]; then
  echo "Error: .prettierrc not created"
  exit 1
fi

if [ ! -f ".eslintrc.js" ]; then
  echo "Error: .eslintrc.js not created"
  exit 1
fi

if [ ! -f "tsconfig.json" ]; then
  echo "Error: tsconfig.json not created"
  exit 1
fi

if [ ! -f ".husky/pre-commit" ]; then
  echo "Error: .husky/pre-commit not created"
  exit 1
fi

# Verify package.json contents
LINT_SCRIPT=$(jq -r '.scripts.lint' package.json)
if [[ "$LINT_SCRIPT" != "eslint ." ]]; then
  echo "Error: scripts.lint is '$LINT_SCRIPT', expected 'eslint .'"
  exit 1
fi

FORMAT_SCRIPT=$(jq -r '.scripts.format' package.json)
if [[ "$FORMAT_SCRIPT" != "prettier --write ." ]]; then
  echo "Error: scripts.format is '$FORMAT_SCRIPT', expected 'prettier --write .'"
  exit 1
fi

LINT_STAGED_JS=$(jq -r '.["lint-staged"]["*.{js,ts,jsx,tsx}"]' package.json)
if [[ "$LINT_STAGED_JS" != "eslint --fix" ]]; then
  echo "Error: lint-staged for js/ts is '$LINT_STAGED_JS', expected 'eslint --fix'"
  exit 1
fi

LINT_STAGED_JSON=$(jq -r '.["lint-staged"]["*.{json,md}"]' package.json)
if [[ "$LINT_STAGED_JSON" != "prettier --write" ]]; then
  echo "Error: lint-staged for json/md is '$LINT_STAGED_JSON', expected 'prettier --write'"
  exit 1
fi

echo "Test passed."
exit 0
