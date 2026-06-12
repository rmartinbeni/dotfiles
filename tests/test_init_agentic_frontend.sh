#!/bin/bash
set -euo pipefail

TEMP_DIR=$(mktemp -d)
trap 'rm -rf "$TEMP_DIR"' EXIT

mkdir -p "$TEMP_DIR/bin"
export PATH="$TEMP_DIR/bin:$PATH"

# Mock npm
cat << 'MOCKEOF' > "$TEMP_DIR/bin/npm"
#!/bin/bash
if [[ "$1" == "init" ]]; then
  echo "{}" > package.json
elif [[ "$1" == "install" ]]; then
  exit 0
elif [[ "$1" == "pkg" && "$2" == "set" ]]; then
  arg="$3"
  if [[ "$arg" == scripts.lint=* ]]; then
    val="${arg#*=}"
    tmp=$(jq ".scripts.lint = \"${val}\"" package.json)
    echo "$tmp" > package.json
  elif [[ "$arg" == scripts.format=* ]]; then
    val="${arg#*=}"
    tmp=$(jq ".scripts.format = \"${val}\"" package.json)
    echo "$tmp" > package.json
  elif [[ "$arg" == "lint-staged.*.{js,ts,jsx,tsx}="* ]]; then
    val="${arg#*=}"
    tmp=$(jq ".[\"lint-staged\"] = (.[\"lint-staged\"] // {}) | .[\"lint-staged\"][\"*.{js,ts,jsx,tsx}\"] = \"${val}\"" package.json)
    echo "$tmp" > package.json
  elif [[ "$arg" == "lint-staged.*.{json,md}="* ]]; then
    val="${arg#*=}"
    tmp=$(jq ".[\"lint-staged\"] = (.[\"lint-staged\"] // {}) | .[\"lint-staged\"][\"*.{json,md}\"] = \"${val}\"" package.json)
    echo "$tmp" > package.json
  fi
fi
MOCKEOF
chmod +x "$TEMP_DIR/bin/npm"

# Mock npx
cat << 'MOCKEOF' > "$TEMP_DIR/bin/npx"
#!/bin/bash
if [[ "$1" == "husky" && "$2" == "init" ]]; then
  mkdir -p .husky
fi
MOCKEOF
chmod +x "$TEMP_DIR/bin/npx"

# Find path to the script being tested
# Using $0 to find the repo root
REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SCRIPT_TO_TEST="$REPO_ROOT/dot_local/bin/init-agentic-frontend"

if [[ ! -f "$SCRIPT_TO_TEST" ]]; then
    echo "Error: Could not find script to test at $SCRIPT_TO_TEST"
    exit 1
fi

cd "$TEMP_DIR"

# simulate execution
bash "$SCRIPT_TO_TEST"

echo "Verifying outputs..."

# Verify package.json
if [[ ! -f "package.json" ]]; then
    echo "FAIL: package.json was not created"
    exit 1
fi

if ! jq -e '.scripts.lint' package.json >/dev/null; then
    echo "FAIL: lint script not set in package.json"
    exit 1
fi

if ! jq -e '.["lint-staged"]["*.{js,ts,jsx,tsx}"]' package.json >/dev/null; then
    echo "FAIL: lint-staged for js/ts not set in package.json"
    exit 1
fi

# Verify config files
for file in .prettierrc .eslintrc.js tsconfig.json; do
    if [[ ! -f "$file" ]]; then
        echo "FAIL: $file was not created"
        exit 1
    fi
done

# Verify husky
if [[ ! -d ".husky" ]]; then
    echo "FAIL: .husky directory was not created"
    exit 1
fi

if [[ ! -f ".husky/pre-commit" ]]; then
    echo "FAIL: .husky/pre-commit was not created"
    exit 1
fi

echo "All tests passed successfully!"
