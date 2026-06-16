#!/bin/bash
set -euo pipefail

TEMP_DIR=$(mktemp -d)
trap 'rm -rf "$TEMP_DIR"' EXIT

# Create mock bin directory
MOCK_BIN="$TEMP_DIR/bin"
mkdir -p "$MOCK_BIN"

# Mock npm
cat << 'EOF' > "$MOCK_BIN/npm"
#!/bin/bash
set -euo pipefail
if [[ "$1" == "init" ]]; then
  echo "{}" > package.json
  exit 0
elif [[ "$1" == "install" ]]; then
  exit 0
elif [[ "$1" == "pkg" && "$2" == "set" ]]; then
  shift 2
  for arg in "$@"; do
    key="${arg%%=*}"
    val="${arg#*=}"
    if [[ "$key" == scripts.* ]]; then
      sub_key="${key#scripts.}"
      tmp=$(mktemp)
      jq ".scripts //= {} | .scripts[\"$sub_key\"] = \"$val\"" package.json > "$tmp" && mv "$tmp" package.json
    elif [[ "$key" == lint-staged.* ]]; then
      sub_key="${key#lint-staged.}"
      tmp=$(mktemp)
      jq ".[\"lint-staged\"] //= {} | .[\"lint-staged\"][\"$sub_key\"] = \"$val\"" package.json > "$tmp" && mv "$tmp" package.json
    fi
  done
  exit 0
fi
EOF
chmod +x "$MOCK_BIN/npm"

# Mock npx
cat << 'EOF' > "$MOCK_BIN/npx"
#!/bin/bash
set -euo pipefail
if [[ "$1" == "husky" && "$2" == "init" ]]; then
  mkdir -p .husky
  exit 0
fi
EOF
chmod +x "$MOCK_BIN/npx"

export PATH="$MOCK_BIN:$PATH"

# Determine path to the script being tested
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SCRIPT_PATH="$REPO_ROOT/dot_local/bin/init-agentic-frontend"

if [[ ! -f "$SCRIPT_PATH" ]]; then
  echo "Failed to find init-agentic-frontend script at $SCRIPT_PATH"
  exit 1
fi

# Setup test project
TEST_PROJ="$TEMP_DIR/test-proj"
mkdir -p "$TEST_PROJ"
cd "$TEST_PROJ"


echo "Testing init-agentic-frontend..."
bash "$SCRIPT_PATH"

echo "Verifying generated files..."

# Check files exist
for file in package.json .prettierrc .eslintrc.js .husky/pre-commit tsconfig.json; do
  if [[ ! -f "$file" ]]; then
    echo "ERROR: Expected file '$file' was not created."
    exit 1
  fi
done

# Check package.json contents
echo "Verifying package.json contents..."
LINT_SCRIPT=$(jq -r '.scripts.lint' package.json)
if [[ "$LINT_SCRIPT" != "eslint ." ]]; then
  echo "ERROR: scripts.lint is '$LINT_SCRIPT', expected 'eslint .'"
  exit 1
fi

FORMAT_SCRIPT=$(jq -r '.scripts.format' package.json)
if [[ "$FORMAT_SCRIPT" != "prettier --write ." ]]; then
  echo "ERROR: scripts.format is '$FORMAT_SCRIPT', expected 'prettier --write .'"
  exit 1
fi

LINT_STAGED_JS=$(jq -r '.["lint-staged"]["*.{js,ts,jsx,tsx}"]' package.json)
if [[ "$LINT_STAGED_JS" != "eslint --fix" ]]; then
  echo "ERROR: lint-staged config for js/ts is '$LINT_STAGED_JS', expected 'eslint --fix'"
  exit 1
fi

LINT_STAGED_JSON=$(jq -r '.["lint-staged"]["*.{json,md}"]' package.json)
if [[ "$LINT_STAGED_JSON" != "prettier --write" ]]; then
  echo "ERROR: lint-staged config for json/md is '$LINT_STAGED_JSON', expected 'prettier --write'"
  exit 1
fi

echo "All tests passed successfully!"
