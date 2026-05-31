#!/bin/bash
set -euo pipefail

# Setup testing directory and mocks
TEST_DIR=$(mktemp -d)
trap 'rm -rf "$TEST_DIR"' EXIT

MOCK_BIN="$TEST_DIR/bin"
mkdir -p "$MOCK_BIN"
export PATH="$MOCK_BIN:$PATH"
export REPO_ROOT="$(pwd)"

# Mock npm
cat << 'EOF' > "$MOCK_BIN/npm"
#!/bin/bash
if [ "$1" = "init" ] && [ "$2" = "-y" ]; then
  echo '{}' > package.json
elif [ "$1" = "pkg" ] && [ "$2" = "set" ]; then
  # Parse the key=value pair
  # $3 looks like scripts.lint="eslint ." or lint-staged."*.{js,ts,jsx,tsx}"="eslint --fix"
  PAIR="$3"

  # Special case for lint-staged keys with brackets to avoid syntax error in jq
  if [[ "$PAIR" == lint-staged* ]]; then
    # e.g. lint-staged."*.{js,ts,jsx,tsx}"="eslint --fix"
    KEY=$(echo "$PAIR" | cut -d= -f1)
    VAL=$(echo "$PAIR" | cut -d= -f2-)

    # Remove surrounding quotes from value
    VAL="${VAL%\"}"
    VAL="${VAL#\"}"

    # Extract the pattern part (e.g., "*.{js,ts,jsx,tsx}")
    PATTERN=$(echo "$KEY" | sed -E 's/lint-staged\.(.*)/\1/')

    # Create lint-staged object if it doesn't exist
    if ! jq 'has("lint-staged")' package.json | grep -q true; then
      jq '. + {"lint-staged": {}}' package.json > package.json.tmp && mv package.json.tmp package.json
    fi

    # Set the value using bracket notation
    jq --arg val "$VAL" --arg pat "$PATTERN" '.["lint-staged"][$pat] = $val' package.json > package.json.tmp && mv package.json.tmp package.json
  else
    # e.g. scripts.lint="eslint ."
    KEY=$(echo "$PAIR" | cut -d= -f1)
    VAL=$(echo "$PAIR" | cut -d= -f2-)

    # Remove surrounding quotes from value
    VAL="${VAL%\"}"
    VAL="${VAL#\"}"

    TOP_KEY=$(echo "$KEY" | cut -d. -f1)
    SUB_KEY=$(echo "$KEY" | cut -d. -f2)

    # Create top level object if it doesn't exist
    if ! jq "has(\"$TOP_KEY\")" package.json | grep -q true; then
      jq ". + {\"$TOP_KEY\": {}}" package.json > package.json.tmp && mv package.json.tmp package.json
    fi

    jq --arg val "$VAL" --arg top "$TOP_KEY" --arg sub "$SUB_KEY" '.[$top][$sub] = $val' package.json > package.json.tmp && mv package.json.tmp package.json
  fi
elif [ "$1" = "install" ]; then
  echo "Mocking npm install..."
else
  echo "Mock npm called with: $@"
fi
EOF
chmod +x "$MOCK_BIN/npm"

# Mock npx
cat << 'EOF' > "$MOCK_BIN/npx"
#!/bin/bash
if [ "$1" = "husky" ] && [ "$2" = "init" ]; then
  mkdir -p .husky
else
  echo "Mock npx called with: $@"
fi
EOF
chmod +x "$MOCK_BIN/npx"


# Test environment preparation
PROJECT_DIR="$TEST_DIR/project"
mkdir -p "$PROJECT_DIR"
cd "$PROJECT_DIR"

echo "Running init-agentic-frontend..."
bash "$REPO_ROOT/dot_local/bin/init-agentic-frontend"

echo "Verifying files created..."
if [ ! -f "package.json" ]; then
  echo "Error: package.json not created."
  exit 1
fi
if [ ! -f ".prettierrc" ]; then
  echo "Error: .prettierrc not created."
  exit 1
fi
if [ ! -f ".eslintrc.js" ]; then
  echo "Error: .eslintrc.js not created."
  exit 1
fi
if [ ! -f ".husky/pre-commit" ]; then
  echo "Error: .husky/pre-commit not created."
  exit 1
fi
if [ ! -f "tsconfig.json" ]; then
  echo "Error: tsconfig.json not created."
  exit 1
fi

echo "Verifying package.json modifications..."
if ! jq -e '.scripts.lint' package.json >/dev/null; then
  echo "Error: scripts.lint not found in package.json"
  exit 1
fi

if ! jq -e '.["lint-staged"]["*.{js,ts,jsx,tsx}"]' package.json >/dev/null; then
  echo "Error: lint-staged config not found in package.json"
  exit 1
fi

echo "Verifying .husky/pre-commit contents..."
if ! grep -q "npx lint-staged" .husky/pre-commit; then
  echo "Error: .husky/pre-commit doesn't contain 'npx lint-staged'"
  exit 1
fi

echo "✅ Test passed successfully!"
