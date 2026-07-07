#!/bin/bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

TEMP_DIR=$(mktemp -d)
trap 'rm -rf "$TEMP_DIR"' EXIT

# Set up mock commands
mkdir -p "$TEMP_DIR/bin"
cat << 'EOF' > "$TEMP_DIR/bin/npm"
#!/bin/bash
if [[ "$1" == "init" && "$2" == "-y" ]]; then
  echo "{}" > package.json
elif [[ "$1" == "install" || "$1" == "i" ]]; then
  echo "Mock installing $@"
elif [[ "$1" == "pkg" && "$2" == "set" ]]; then
  shift 2
  for arg in "$@"; do
    if [[ "$arg" == scripts.lint=* ]]; then
      val="${arg#*=}"
      jq ".scripts.lint = \"${val}\"" package.json > package.json.tmp && mv package.json.tmp package.json
    elif [[ "$arg" == scripts.format=* ]]; then
      val="${arg#*=}"
      jq ".scripts.format = \"${val}\"" package.json > package.json.tmp && mv package.json.tmp package.json
    elif [[ "$arg" == lint-staged.*=* ]]; then
      key="${arg%%=*}"
      val="${arg#*=}"
      key_clean="${key#lint-staged.}"
      jq ".\"lint-staged\"[\"${key_clean}\"] = \"${val}\"" package.json > package.json.tmp && mv package.json.tmp package.json
    fi
  done
fi
EOF

cat << 'EOF' > "$TEMP_DIR/bin/npx"
#!/bin/bash
if [[ "$1" == "husky" && "$2" == "init" ]]; then
  mkdir -p .husky
fi
EOF

chmod +x "$TEMP_DIR/bin/npm" "$TEMP_DIR/bin/npx"

# Add mock bin to PATH
export PATH="$TEMP_DIR/bin:$PATH"

cd "$TEMP_DIR"

# Run the script being tested
"$REPO_ROOT/dot_local/bin/init-agentic-frontend"

# Verify outputs
if [ ! -f "package.json" ]; then
  echo "Error: package.json not found"
  exit 1
fi

if [ ! -f ".eslintrc.js" ]; then
  echo "Error: .eslintrc.js not found"
  exit 1
fi

if [ ! -f ".prettierrc" ]; then
  echo "Error: .prettierrc not found"
  exit 1
fi

if [ ! -f "tsconfig.json" ]; then
  echo "Error: tsconfig.json not found"
  exit 1
fi

if [ ! -f ".husky/pre-commit" ]; then
  echo "Error: .husky/pre-commit not found"
  exit 1
fi

# Verify package.json contents
if ! jq -e '.scripts.lint' package.json > /dev/null; then
  echo "Error: scripts.lint not found in package.json"
  exit 1
fi

if ! jq -e '."lint-staged"["*.{js,ts,jsx,tsx}"]' package.json > /dev/null; then
  echo "Error: lint-staged config not found in package.json"
  exit 1
fi

echo "All tests passed for init-agentic-frontend"
