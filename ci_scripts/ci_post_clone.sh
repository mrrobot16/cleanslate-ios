#!/bin/sh
set -e

if [ -z "${BACKEND_BASE_URL:-}" ] || [ -z "${WATCH_API_TOKEN:-}" ]; then
  echo "error: BACKEND_BASE_URL and WATCH_API_TOKEN must be set in Xcode Cloud environment variables." >&2
  exit 1
fi

# Escape `://` for .xcconfig (where `//` starts a comment) if not already escaped.
ESCAPED_BACKEND_BASE_URL=$(printf '%s' "$BACKEND_BASE_URL" | sed 's|://|:/$()/|g')

mkdir -p "$CI_PRIMARY_REPOSITORY_PATH/Config"
cat <<EOF > "$CI_PRIMARY_REPOSITORY_PATH/Config/Secrets.xcconfig"
BACKEND_BASE_URL = ${ESCAPED_BACKEND_BASE_URL}
WATCH_API_TOKEN = ${WATCH_API_TOKEN}
EOF

echo "Generated Config/Secrets.xcconfig for Xcode Cloud."
