#!/bin/bash
set -euo pipefail

echo "Starting test_init_agentic_frontend.sh"

# Create a temporary directory for the test
TMP_DIR=$(mktemp -d)

# Mock npm and npx
MOCK_BIN=$(mktemp -d)
trap 'rm -rf "$TMP_DIR" "$MOCK_BIN"' EXIT

# Copy the script to the temp dir so it can be run
cp dot_local/bin/init-agentic-frontend "$TMP_DIR/"

cd "$TMP_DIR"

cat << 'EOF' > "$MOCK_BIN/npm"
#!/bin/bash
# Mock npm
if [ "$1" = "init" ]; then
  echo "{}" > package.json
  exit 0
elif [ "$1" = "install" ]; then
  exit 0
elif [ "$1" = "pkg" ] && [ "$2" = "set" ]; then
  # Use jq to update package.json for testing pkg set
  if [ -f "package.json" ]; then
    # We only care that it doesn't fail, but let's do a basic update if jq is present
    key=$(echo "$3" | cut -d= -f1)
    val=$(echo "$3" | cut -d= -f2 | sed 's/^"//;s/"$//')
    if command -v jq > /dev/null; then
       # For complex keys like scripts.lint, just skip full jq simulation for now to avoid errors,
       # unless we strictly need it. The script expects it to succeed.
       :
    fi
  fi
  exit 0
fi
exit 0
EOF

cat << 'EOF' > "$MOCK_BIN/npx"
#!/bin/bash
# Mock npx
if [ "$1" = "husky" ] && [ "$2" = "init" ]; then
  mkdir -p .husky
  exit 0
fi
exit 0
EOF

chmod +x "$MOCK_BIN/npm"
chmod +x "$MOCK_BIN/npx"

# Prepend mock bin to PATH
export PATH="$MOCK_BIN:$PATH"

# Run the script
./init-agentic-frontend

# Verify files are created
if [ ! -f "package.json" ]; then
  echo "Error: package.json not found"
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

if [ ! -f ".husky/pre-commit" ]; then
  echo "Error: .husky/pre-commit not found"
  exit 1
fi

if [ ! -f "tsconfig.json" ]; then
  echo "Error: tsconfig.json not found"
  exit 1
fi

echo "All files created successfully."
exit 0
