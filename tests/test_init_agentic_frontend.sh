#!/bin/bash
set -euo pipefail

# Setup temporary directory and mock environment
TEMP_DIR=$(mktemp -d)
trap 'rm -rf "$TEMP_DIR"' EXIT
cd "$TEMP_DIR"

# Ensure jq is installed
if ! command -v jq &> /dev/null; then
    echo "jq could not be found. Please install jq to run this test."
    exit 1
fi

MOCK_BIN="$TEMP_DIR/mock_bin"
mkdir -p "$MOCK_BIN"
export PATH="$MOCK_BIN:$PATH"

# Create package.json so jq doesn't fail on "npm pkg set"
cat << 'EOF' > package.json
{}
EOF

# Mock npm command
cat << 'MOCK_EOF' > "$MOCK_BIN/npm"
#!/bin/bash
set -e

if [ "$1" = "init" ]; then
    echo "Mocked npm init"
    exit 0
elif [ "$1" = "install" ]; then
    echo "Mocked npm install $@"
    exit 0
elif [ "$1" = "pkg" ] && [ "$2" = "set" ]; then
    echo "Mocked npm pkg set $3"
    KEY=$(echo "$3" | cut -d= -f1)
    VAL=$(echo "$3" | cut -d= -f2-)

    # Use jq to update package.json. We explicitly handle the keys that the script updates.
    if [[ "$KEY" == "scripts.lint" ]]; then
      jq --arg val "$VAL" '.scripts.lint = $val' package.json > package.json.tmp && mv package.json.tmp package.json
    elif [[ "$KEY" == "scripts.format" ]]; then
      jq --arg val "$VAL" '.scripts.format = $val' package.json > package.json.tmp && mv package.json.tmp package.json
    elif [[ "$KEY" == "lint-staged.*.{js,ts,jsx,tsx}" ]]; then
      jq --arg val "$VAL" '.["lint-staged"]["*.{js,ts,jsx,tsx}"] = $val' package.json > package.json.tmp && mv package.json.tmp package.json
    elif [[ "$KEY" == "lint-staged.*.{json,md}" ]]; then
      jq --arg val "$VAL" '.["lint-staged"]["*.{json,md}"] = $val' package.json > package.json.tmp && mv package.json.tmp package.json
    else
        echo "Unhandled npm pkg set: $3"
        exit 1
    fi
    exit 0
else
    echo "Mocked npm $@"
    exit 0
fi
MOCK_EOF
chmod +x "$MOCK_BIN/npm"

# Mock npx command
cat << 'MOCK_EOF' > "$MOCK_BIN/npx"
#!/bin/bash
if [ "$1" = "husky" ] && [ "$2" = "init" ]; then
    mkdir -p .husky
    echo "Mocked npx husky init"
    exit 0
fi
echo "Mocked npx $@"
exit 0
MOCK_EOF
chmod +x "$MOCK_BIN/npx"

# Locate init-agentic-frontend script
SCRIPT_PATH="$OLDPWD/dot_local/bin/init-agentic-frontend"
if [ ! -f "$SCRIPT_PATH" ]; then
    echo "Error: init-agentic-frontend script not found at $SCRIPT_PATH"
    exit 1
fi

echo "Running init-agentic-frontend..."
bash "$SCRIPT_PATH"

echo "Verifying files created..."
FILES_TO_CHECK=(
    ".prettierrc"
    ".eslintrc.js"
    ".husky/pre-commit"
    "tsconfig.json"
    "package.json"
)

for file in "${FILES_TO_CHECK[@]}"; do
    if [ ! -f "$file" ]; then
        echo "Error: $file was not created."
        exit 1
    fi
done

echo "Verifying package.json modifications..."
# Verify scripts.lint
if [ "$(jq -r '.scripts.lint' package.json)" != "eslint ." ]; then
    echo "Error: scripts.lint is not set correctly."
    exit 1
fi

# Verify scripts.format
if [ "$(jq -r '.scripts.format' package.json)" != "prettier --write ." ]; then
    echo "Error: scripts.format is not set correctly."
    exit 1
fi

# Verify lint-staged config
if [ "$(jq -r '.["lint-staged"]["*.{js,ts,jsx,tsx}"]' package.json)" != "eslint --fix" ]; then
    echo "Error: lint-staged config for JS/TS is not set correctly."
    exit 1
fi

if [ "$(jq -r '.["lint-staged"]["*.{json,md}"]' package.json)" != "prettier --write" ]; then
    echo "Error: lint-staged config for JSON/MD is not set correctly."
    exit 1
fi

echo "All tests passed for init-agentic-frontend."
exit 0
