#!/bin/bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TOOL_PATH="$REPO_ROOT/dot_local/bin/init-agentic-frontend"

TEMP_DIR=$(mktemp -d)
trap 'rm -rf "$TEMP_DIR"' EXIT

mkdir -p "$TEMP_DIR/bin"
cat << 'EOF' > "$TEMP_DIR/bin/npm"
#!/bin/bash
if [[ "$1" == "init" && "$2" == "-y" ]]; then
  echo "{}" > package.json
elif [[ "$1" == "install" || "$1" == "i" ]]; then
  exit 0
elif [[ "$1" == "pkg" && "$2" == "set" ]]; then
  arg="$3"
  key="${arg%%=*}"
  val="${arg#*=}"
  if [[ "$key" == "scripts.lint" ]]; then
    jq ".scripts[\"lint\"] = \"${val}\"" package.json > package.json.tmp && mv package.json.tmp package.json
  elif [[ "$key" == "scripts.format" ]]; then
    jq ".scripts[\"format\"] = \"${val}\"" package.json > package.json.tmp && mv package.json.tmp package.json
  elif [[ "$key" == "lint-staged.*.{js,ts,jsx,tsx}" ]]; then
    jq ".[\"lint-staged\"][\"*.{js,ts,jsx,tsx}\"] = \"${val}\"" package.json > package.json.tmp && mv package.json.tmp package.json
  elif [[ "$key" == "lint-staged.*.{json,md}" ]]; then
    jq ".[\"lint-staged\"][\"*.{json,md}\"] = \"${val}\"" package.json > package.json.tmp && mv package.json.tmp package.json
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

cd "$TEMP_DIR"

bash "$TOOL_PATH"

if [ ! -f ".prettierrc" ]; then echo "Error: .prettierrc not found"; exit 1; fi
if [ ! -f ".eslintrc.js" ]; then echo "Error: .eslintrc.js not found"; exit 1; fi
if [ ! -f "tsconfig.json" ]; then echo "Error: tsconfig.json not found"; exit 1; fi
if [ ! -f ".husky/pre-commit" ]; then echo "Error: .husky/pre-commit not found"; exit 1; fi

if ! grep -q '"lint": "eslint ."' package.json; then echo "Error: lint script not set"; exit 1; fi
if ! grep -q '"*.{js,ts,jsx,tsx}": "eslint --fix"' package.json; then echo "Error: lint-staged config not set"; exit 1; fi

echo "All tests passed!"
