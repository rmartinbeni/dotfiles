#!/bin/bash
set -euo pipefail

TEMP_DIR=$(mktemp -d)
trap 'rm -rf "$TEMP_DIR"' EXIT

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SCRIPT_TO_TEST="$REPO_ROOT/dot_local/bin/init-agentic-frontend"

MOCK_BIN="$TEMP_DIR/bin"
mkdir -p "$MOCK_BIN"

cat << 'EOF' > "$MOCK_BIN/npm"
#!/bin/bash
if [[ "$1" == "init" ]]; then
  echo "{}" > package.json
elif [[ "$1" == "install" ]]; then
  exit 0
elif [[ "$1" == "pkg" && "$2" == "set" ]]; then
  KEY_VAL="$3"
  KEY="${KEY_VAL%%=*}"
  VAL="${KEY_VAL#*=}"

  if [[ ! -f package.json ]]; then
    echo "{}" > package.json
  fi

  if [[ "$KEY" == "scripts.lint" ]]; then
    jq ".scripts.lint = \"${VAL}\"" package.json > package.json.tmp && mv package.json.tmp package.json
  elif [[ "$KEY" == "scripts.format" ]]; then
    jq ".scripts.format = \"${VAL}\"" package.json > package.json.tmp && mv package.json.tmp package.json
  elif [[ "$KEY" == "lint-staged.*.{js,ts,jsx,tsx}" ]]; then
    jq ".[\"lint-staged\"][\"*.{js,ts,jsx,tsx}\"] = \"${VAL}\"" package.json > package.json.tmp && mv package.json.tmp package.json
  elif [[ "$KEY" == "lint-staged.*.{json,md}" ]]; then
    jq ".[\"lint-staged\"][\"*.{json,md}\"] = \"${VAL}\"" package.json > package.json.tmp && mv package.json.tmp package.json
  else
    echo "Unknown key: $KEY"
  fi
fi
EOF
chmod +x "$MOCK_BIN/npm"

cat << 'EOF' > "$MOCK_BIN/npx"
#!/bin/bash
if [[ "$1" == "husky" && "$2" == "init" ]]; then
  mkdir -p .husky
fi
EOF
chmod +x "$MOCK_BIN/npx"

export PATH="$MOCK_BIN:$PATH"

cd "$TEMP_DIR"
bash "$SCRIPT_TO_TEST"

# Verifications
if [ ! -f "package.json" ]; then
  echo "Error: package.json was not created"
  exit 1
fi

LINT_SCRIPT=$(jq -r '.scripts.lint' package.json)
if [[ "$LINT_SCRIPT" != "eslint ." ]]; then
  echo "Error: scripts.lint is $LINT_SCRIPT"
  exit 1
fi

LINT_STAGED_JS=$(jq -r '.["lint-staged"]["*.{js,ts,jsx,tsx}"]' package.json)
if [[ "$LINT_STAGED_JS" != "eslint --fix" ]]; then
  echo "Error: lint-staged for js/ts is $LINT_STAGED_JS"
  exit 1
fi

if [ ! -f ".prettierrc" ]; then
  echo "Error: .prettierrc not found"
  exit 1
fi

if [ ! -f ".eslintrc.js" ]; then
  echo "Error: .eslintrc.js not found"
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

echo "All checks passed."
