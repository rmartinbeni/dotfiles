#!/bin/bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TEMP_DIR=$(mktemp -d)
trap 'rm -rf "$TEMP_DIR"' EXIT

MOCK_BIN="$TEMP_DIR/bin"
mkdir -p "$MOCK_BIN"
export PATH="$MOCK_BIN:$PATH"

cat << 'MOCK_EOF' > "$MOCK_BIN/npm"
#!/bin/bash
if [[ "$1" == "init" && "$2" == "-y" ]]; then
  echo "{}" > package.json
  exit 0
fi
if [[ "$1" == "install" && "$2" == "-D" ]]; then
  exit 0
fi
if [[ "$1" == "pkg" && "$2" == "set" ]]; then
  arg="$3"
  if [[ "$arg" == "scripts.lint="* ]]; then
    val="${arg#"scripts.lint="}"
    tmp=$(jq ".scripts.lint = \"${val}\"" package.json)
    echo "$tmp" > package.json
  elif [[ "$arg" == "scripts.format="* ]]; then
    val="${arg#"scripts.format="}"
    tmp=$(jq ".scripts.format = \"${val}\"" package.json)
    echo "$tmp" > package.json
  elif [[ "$arg" == "lint-staged.*.{js,ts,jsx,tsx}="* ]]; then
    val="${arg#"lint-staged.*.{js,ts,jsx,tsx}="}"
    tmp=$(jq ".[\"lint-staged\"][\"*.{js,ts,jsx,tsx}\"] = \"${val}\"" package.json)
    echo "$tmp" > package.json
  elif [[ "$arg" == "lint-staged.*.{json,md}="* ]]; then
    val="${arg#"lint-staged.*.{json,md}="}"
    tmp=$(jq ".[\"lint-staged\"][\"*.{json,md}\"] = \"${val}\"" package.json)
    echo "$tmp" > package.json
  fi
  exit 0
fi
MOCK_EOF
chmod +x "$MOCK_BIN/npm"

cat << 'MOCK_EOF' > "$MOCK_BIN/npx"
#!/bin/bash
if [[ "$1" == "husky" && "$2" == "init" ]]; then
  mkdir -p .husky
  exit 0
fi
MOCK_EOF
chmod +x "$MOCK_BIN/npx"

cd "$TEMP_DIR"
"$REPO_ROOT/dot_local/bin/init-agentic-frontend"

if [ ! -f "package.json" ]; then
    echo "Test failed: package.json not created."
    exit 1
fi

if ! grep -q "eslint" package.json; then
    echo "Test failed: eslint not in package.json."
    exit 1
fi

if [ ! -f "tsconfig.json" ]; then
    echo "Test failed: tsconfig.json not created."
    exit 1
fi

echo "Test passed!"