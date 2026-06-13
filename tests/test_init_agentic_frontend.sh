#!/bin/bash
set -euo pipefail

TEMP_DIR=$(mktemp -d)
trap 'rm -rf "$TEMP_DIR"' EXIT

MOCK_BIN="$TEMP_DIR/bin"
mkdir -p "$MOCK_BIN"

cat << 'MOCKEOF' > "$MOCK_BIN/npm"
#!/bin/bash
if [[ "$1" == "init" && "$2" == "-y" ]]; then
  echo "{}" > package.json
  exit 0
fi

if [[ "$1" == "install" ]]; then
  exit 0
fi

if [[ "$1" == "pkg" && "$2" == "set" ]]; then
  arg="$3"
  key="${arg%%=*}"
  val="${arg#*=}"

  if [[ "$key" == scripts.* ]]; then
    sub="${key#scripts.}"
    if ! jq -e '.scripts' package.json >/dev/null 2>&1 || [[ "$(jq '.scripts' package.json)" == "null" ]]; then
      jq '.scripts = {}' package.json > tmp.json && mv tmp.json package.json
    fi
    jq ".scripts[\"${sub}\"] = \"${val}\"" package.json > tmp.json && mv tmp.json package.json
  elif [[ "$key" == lint-staged.* ]]; then
    sub="${key#lint-staged.}"
    if ! jq -e '.["lint-staged"]' package.json >/dev/null 2>&1 || [[ "$(jq '.["lint-staged"]' package.json)" == "null" ]]; then
      jq '.["lint-staged"] = {}' package.json > tmp.json && mv tmp.json package.json
    fi
    jq ".[\"lint-staged\"][\"${sub}\"] = \"${val}\"" package.json > tmp.json && mv tmp.json package.json
  fi
  exit 0
fi
MOCKEOF
chmod +x "$MOCK_BIN/npm"

cat << 'MOCKEOF' > "$MOCK_BIN/npx"
#!/bin/bash
if [[ "$1" == "husky" && "$2" == "init" ]]; then
  mkdir -p .husky
  exit 0
fi
MOCKEOF
chmod +x "$MOCK_BIN/npx"

export PATH="$MOCK_BIN:$PATH"

cd "$TEMP_DIR"
# The script we are testing
bash "$OLDPWD/dot_local/bin/init-agentic-frontend"

cat package.json

# Check the files created
if [[ ! -f "package.json" ]]; then
  echo "Error: package.json not found"
  exit 1
fi
if [[ ! -f ".eslintrc.js" ]]; then
  echo "Error: .eslintrc.js not found"
  exit 1
fi
if [[ ! -f "tsconfig.json" ]]; then
  echo "Error: tsconfig.json not found"
  exit 1
fi
if [[ ! -f ".husky/pre-commit" ]]; then
  echo "Error: .husky/pre-commit not found"
  exit 1
fi

echo "Test passed!"
