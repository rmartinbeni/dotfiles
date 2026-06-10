#!/bin/bash
set -euo pipefail

SCRIPT_PATH="$(pwd)/dot_local/bin/init-agentic-frontend"

TEMP_DIR=$(mktemp -d)
trap 'rm -rf "$TEMP_DIR"' EXIT

mkdir -p "$TEMP_DIR/bin"
export PATH="$TEMP_DIR/bin:$PATH"

cat << 'EOF' > "$TEMP_DIR/bin/npm"
#!/bin/bash
if [ "$1" = "init" ]; then
    echo "{}" > package.json
elif [ "$1" = "install" ]; then
    echo "Mock npm install"
elif [ "$1" = "pkg" ] && [ "$2" = "set" ]; then
    for arg in "${@:3}"; do
        key="${arg%%=*}"
        val="${arg#*=}"
        if [ ! -f package.json ]; then echo "{}" > package.json; fi

        if [[ "$key" == scripts.* ]]; then
            script_name="${key#scripts.}"
            if ! jq -e '.scripts' package.json >/dev/null 2>&1; then
                jq '.scripts = {}' package.json > package.json.tmp && mv package.json.tmp package.json
            fi
            jq ".scripts[\"$script_name\"] = \"${val}\"" package.json > package.json.tmp && mv package.json.tmp package.json
        elif [[ "$key" == lint-staged.* ]]; then
            # The shell strips the inner quotes before passing to the script!
            pattern="${key#lint-staged.}"
            if ! jq -e '.["lint-staged"]' package.json >/dev/null 2>&1; then
                jq '.["lint-staged"] = {}' package.json > package.json.tmp && mv package.json.tmp package.json
            fi
            jq ".[\"lint-staged\"][\"${pattern}\"] = \"${val}\"" package.json > package.json.tmp && mv package.json.tmp package.json
        else
            jq ".[\"${key}\"] = \"${val}\"" package.json > package.json.tmp && mv package.json.tmp package.json
        fi
    done
fi
EOF
chmod +x "$TEMP_DIR/bin/npm"

cat << 'EOF' > "$TEMP_DIR/bin/npx"
#!/bin/bash
if [ "$1" = "husky" ] && [ "$2" = "init" ]; then
    mkdir -p .husky
fi
EOF
chmod +x "$TEMP_DIR/bin/npx"

TEST_PROJECT_DIR="$TEMP_DIR/project"
mkdir -p "$TEST_PROJECT_DIR"
cd "$TEST_PROJECT_DIR"

bash "$SCRIPT_PATH"

for file in package.json .prettierrc .eslintrc.js .husky/pre-commit tsconfig.json; do
    if [ ! -f "$file" ]; then
        echo "Error: Expected file $file was not created."
        exit 1
    fi
done

if ! jq -e '.scripts.lint == "eslint ."' package.json >/dev/null; then
    echo "Error: package.json does not contain expected lint script."
    exit 1
fi

if ! jq -e '.["lint-staged"]["*.{js,ts,jsx,tsx}"] == "eslint --fix"' package.json >/dev/null; then
    echo "Error: package.json does not contain expected lint-staged config for js/ts."
    exit 1
fi

if ! jq -e '.["lint-staged"]["*.{json,md}"] == "prettier --write"' package.json >/dev/null; then
    echo "Error: package.json does not contain expected lint-staged config for json/md."
    exit 1
fi

echo "All tests passed successfully!"
