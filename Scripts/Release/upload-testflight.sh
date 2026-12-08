#!/bin/bash
# Upload with a Team API key; no Apple ID password is required.
set +x
set -euo pipefail
: "${ASC_PRIVATE_KEY:?Set ASC_PRIVATE_KEY}" "${ASC_KEY_ID:?Set ASC_KEY_ID}" "${ASC_ISSUER_ID:?Set ASC_ISSUER_ID}"
[[ "$ASC_KEY_ID" =~ ^[A-Z0-9]{10}$ ]] || exit 1

umask 077
upload_dir="$(mktemp -d "$RUNNER_TEMP/testflight-upload.XXXXXX")"
trap 'rm -rf "$upload_dir"' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
key_path="$upload_dir/AuthKey_$ASC_KEY_ID.p8"
# Rebuild the PEM so a key pasted with spaces or lost line breaks still loads.
key_body="$(printf '%s' "$ASC_PRIVATE_KEY" | sed -e 's/-----BEGIN PRIVATE KEY-----//' -e 's/-----END PRIVATE KEY-----//' | tr -d ' \t\r\n')"
[[ "$key_body" =~ ^[A-Za-z0-9+/]+=*$ ]] || { echo "::error::ASC_PRIVATE_KEY is not a valid .p8 key. Paste the whole file again."; exit 1; }
{
  printf -- '-----BEGIN PRIVATE KEY-----\n'
  printf '%s\n' "$key_body" | fold -w 64
  printf -- '-----END PRIVATE KEY-----\n'
} > "$key_path"
unset key_body
unset ASC_PRIVATE_KEY

# altool signs a Team-key JWT with the configured issuer and no user subject.
xcrun altool --upload-package "$RUNNER_TEMP/testflight-export/CloudNow.ipa" \
  --api-key "$ASC_KEY_ID" --api-issuer "$ASC_ISSUER_ID" \
  --p8-file-path "$key_path"
printf 'Uploaded to App Store Connect. Apple processing and tester distribution follow separately.\n' >> "$GITHUB_STEP_SUMMARY"
