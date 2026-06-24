#!/bin/bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SCRIPT_TO_TEST="${REPO_ROOT}/dot_local/bin/init-agentic-frontend"

TEMP_DIR=$(mktemp -d)
trap 'rm -rf "$TEMP_DIR"' EXIT

mkdir -p "$TEMP_DIR/bin"
cat << 'MOCK' > "$TEMP_DIR/bin/npm"
#!/bin/bash
if [[ "$1" == "init" && "$2" == "-y" ]]; then
  echo '{"name": "test-project"}' > package.json
  exit 0
elif [[ "$1" == "install" || "$1" == "i" ]]; then
  exit 0
elif [[ "$1" == "pkg" && "$2" == "set" ]]; then
  arg="$3"
  if [[ "$arg" == "scripts.lint=eslint ." ]]; then
    jq '.scripts.lint = "eslint ."' package.json > package.json.tmp && mv package.json.tmp package.json
  elif [[ "$arg" == "scripts.format=prettier --write ." ]]; then
    jq '.scripts.format = "prettier --write ."' package.json > package.json.tmp && mv package.json.tmp package.json
  elif [[ "$arg" == "lint-staged.*.{js,ts,jsx,tsx}=eslint --fix" ]]; then
    jq '.["lint-staged"]["*.{js,ts,jsx,tsx}"] = "eslint --fix"' package.json > package.json.tmp && mv package.json.tmp package.json
  elif [[ "$arg" == "lint-staged.*.{json,md}=prettier --write" ]]; then
    jq '.["lint-staged"]["*.{json,md}"] = "prettier --write"' package.json > package.json.tmp && mv package.json.tmp package.json
  else
    echo "Unknown npm pkg set argument: $arg"
    exit 1
  fi
  exit 0
fi
echo "Unknown npm command: $@"
exit 1
MOCK
chmod +x "$TEMP_DIR/bin/npm"

cat << 'MOCK' > "$TEMP_DIR/bin/npx"
#!/bin/bash
if [[ "$1" == "husky" && "$2" == "init" ]]; then
  mkdir -p .husky
  exit 0
fi
echo "Unknown npx command: $@"
exit 1
MOCK
chmod +x "$TEMP_DIR/bin/npx"

export PATH="$TEMP_DIR/bin:$PATH"

cd "$TEMP_DIR"
bash "$SCRIPT_TO_TEST"

if [[ ! -f "package.json" ]]; then
  echo "Error: package.json not found"
  exit 1
fi

if [[ ! -f ".prettierrc" ]]; then
  echo "Error: .prettierrc not found"
  exit 1
fi

if [[ ! -f ".eslintrc.js" ]]; then
  echo "Error: .eslintrc.js not found"
  exit 1
fi

if [[ ! -d ".husky" ]]; then
  echo "Error: .husky not found"
  exit 1
fi

if [[ ! -f "tsconfig.json" ]]; then
  echo "Error: tsconfig.json not found"
  exit 1
fi

if ! jq -e '.scripts.lint == "eslint ."' package.json >/dev/null; then
  echo "Error: scripts.lint not set correctly in package.json"
  exit 1
fi

if ! jq -e '.["lint-staged"]["*.{js,ts,jsx,tsx}"] == "eslint --fix"' package.json >/dev/null; then
  echo "Error: lint-staged for js/ts not set correctly in package.json"
  exit 1
fi

echo "✅ All tests passed successfully!"
