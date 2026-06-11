#!/usr/bin/env bash
# Generates public/config.js from environment variables at deploy time.
# Set SUPABASE_URL and SUPABASE_ANON_KEY in Netlify: Site settings > Environment variables.
set -euo pipefail

: "${SUPABASE_URL:?Set SUPABASE_URL in Netlify environment variables}"
: "${SUPABASE_ANON_KEY:?Set SUPABASE_ANON_KEY in Netlify environment variables}"

cat > public/config.js <<EOF
// Auto-generated at build time from Netlify environment variables. Do not edit.
window.RETENTION_CONFIG = {
  SUPABASE_URL: "${SUPABASE_URL}",
  SUPABASE_ANON_KEY: "${SUPABASE_ANON_KEY}",
};
EOF

echo "Wrote public/config.js for ${SUPABASE_URL}"
