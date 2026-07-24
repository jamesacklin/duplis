#!/usr/bin/env sh
# Deploy the static marketing site (site/) to Cloudflare Pages.
#
# Requires a Wrangler login, or these in the environment:
#   CLOUDFLARE_API_TOKEN   - Account · Cloudflare Pages · Edit
#   CLOUDFLARE_ACCOUNT_ID  - Cloudflare account id
#
# The custom domain is https://duplis.ackl.in.
set -e
DIR="$(cd "$(dirname "$0")/site" && pwd)"
exec npx --yes wrangler@latest pages deploy "$DIR" \
  --project-name duplis --branch main
