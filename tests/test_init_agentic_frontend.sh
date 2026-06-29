#!/bin/bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TEMP_DIR=$(mktemp -d)
trap 'rm -rf "$TEMP_DIR"' EXIT

# Mock npm and npx
mkdir -p "$TEMP_DIR/bin"
cat << 'EOF' > "$TEMP_DIR/bin/npm"
#!/bin/bash
if [[ "$1" == "init" ]]; then
  echo "{}" > package.json
elif [[ "$1" == "install" ]]; then
  # mock install
  exit 0
elif [[ "$1" == "pkg" && "$2" == "set" ]]; then
  arg="$3"
  if [[ "$arg" == scripts.lint=* ]]; then
    val="${arg#*=}"
    jq ".scripts.lint = \"${val}\"" package.json > package.json.tmp && mv package.json.tmp package.json
  elif [[ "$arg" == scripts.format=* ]]; then
    val="${arg#*=}"
    jq ".scripts.format = \"${val}\"" package.json > package.json.tmp && mv package.json.tmp package.json
  elif [[ "$arg" == lint-staged.*."{js,ts,jsx,tsx}"=* ]]; then
    val="${arg#*=}"
    jq '.["lint-staged"]["*.{js,ts,jsx,tsx}"] = "'"${val}"'"' package.json > package.json.tmp && mv package.json.tmp package.json
  elif [[ "$arg" == lint-staged.*."{json,md}"=* ]]; then
    val="${arg#*=}"
    jq '.["lint-staged"]["*.{json,md}"] = "'"${val}"'"' package.json > package.json.tmp && mv package.json.tmp package.json
  fi
fi
EOF
chmod +x "$TEMP_DIR/bin/npm"

cat << 'EOF' > "$TEMP_DIR/bin/npx"
#!/bin/bash
if [[ "$1" == "husky" && "$2" == "init" ]]; then
  mkdir -p .husky
fi
EOF
chmod +x "$TEMP_DIR/bin/npx"

export PATH="$TEMP_DIR/bin:$PATH"

# Run test
cd "$TEMP_DIR"
"$REPO_ROOT/dot_local/bin/init-agentic-frontend"

# Verify files created
if [[ ! -f package.json ]]; then echo "package.json missing"; exit 1; fi
if [[ ! -f .prettierrc ]]; then echo ".prettierrc missing"; exit 1; fi
if [[ ! -f .eslintrc.js ]]; then echo ".eslintrc.js missing"; exit 1; fi
if [[ ! -f tsconfig.json ]]; then echo "tsconfig.json missing"; exit 1; fi
if [[ ! -f .husky/pre-commit ]]; then echo ".husky/pre-commit missing"; exit 1; fi

# Verify jq parsing worked for npm pkg set
if ! grep -q "eslint --fix" package.json; then echo "lint-staged js not set"; exit 1; fi
if ! grep -q "prettier --write" package.json; then echo "lint-staged json not set"; exit 1; fi

echo "init-agentic-frontend test passed!"
