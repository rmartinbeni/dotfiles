#!/bin/bash
set -euo pipefail

echo "Running tests for init-agentic-frontend..."

# Create a temporary directory
TEMP_DIR=$(mktemp -d)
trap 'rm -rf "$TEMP_DIR"' EXIT

# Create a mock bin directory to mock network-dependent tools like npm, npx
MOCK_BIN="$TEMP_DIR/mock_bin"
mkdir -p "$MOCK_BIN"
export PATH="$MOCK_BIN:$PATH"

# Provide mock for npm
cat << 'MOCK' > "$MOCK_BIN/npm"
#!/bin/bash
if [[ "$1" == "init" && "$2" == "-y" ]]; then
  echo "{}" > package.json
  exit 0
fi

if [[ "$1" == "install" ]]; then
  echo "Mock installing..."
  exit 0
fi

if [[ "$1" == "pkg" && "$2" == "set" ]]; then
  if [[ "$3" == scripts.lint=* ]]; then
    val="${3#*=}"
    jq ".scripts.lint = \"${val}\"" package.json > package.json.tmp && mv package.json.tmp package.json
  elif [[ "$3" == scripts.format=* ]]; then
    val="${3#*=}"
    jq ".scripts.format = \"${val}\"" package.json > package.json.tmp && mv package.json.tmp package.json
  elif [[ "$3" == "lint-staged.*.{js,ts,jsx,tsx}="* ]]; then
    val="${3#*=}"
    jq ".[\"lint-staged\"][\"*.{js,ts,jsx,tsx}\"] = \"${val}\"" package.json > package.json.tmp && mv package.json.tmp package.json
  elif [[ "$3" == "lint-staged.*.{json,md}="* ]]; then
    val="${3#*=}"
    jq ".[\"lint-staged\"][\"*.{json,md}\"] = \"${val}\"" package.json > package.json.tmp && mv package.json.tmp package.json
  fi
  exit 0
fi
MOCK
chmod +x "$MOCK_BIN/npm"

# Provide mock for npx
cat << 'MOCK' > "$MOCK_BIN/npx"
#!/bin/bash
if [[ "$1" == "husky" && "$2" == "init" ]]; then
  mkdir -p .husky
  exit 0
fi
MOCK
chmod +x "$MOCK_BIN/npx"

# Resolve repo root
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

# Run the test
cd "$TEMP_DIR"

# Run the target tool
bash "$REPO_ROOT/dot_local/bin/init-agentic-frontend"

# Verify that package.json exists
if [ ! -f "package.json" ]; then
  echo "Error: package.json was not created"
  exit 1
fi

# Verify .eslintrc.js
if [ ! -f ".eslintrc.js" ]; then
  echo "Error: .eslintrc.js was not created"
  exit 1
fi

# Verify .prettierrc
if [ ! -f ".prettierrc" ]; then
  echo "Error: .prettierrc was not created"
  exit 1
fi

# Verify tsconfig.json
if [ ! -f "tsconfig.json" ]; then
  echo "Error: tsconfig.json was not created"
  exit 1
fi

# Verify husky hook
if [ ! -f ".husky/pre-commit" ]; then
  echo "Error: .husky/pre-commit was not created"
  exit 1
fi

# Verify jq modifications
if ! grep -q "eslint ." package.json; then
  echo "Error: package.json lint script not found"
  exit 1
fi

echo "All tests passed for init-agentic-frontend!"
