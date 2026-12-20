# gcloud — Google Cloud CLI installed by mise (`gcloud` in ~/.config/mise/conf.d/50-workstation.toml).
# gcloud/bq/gsutil come from the mise shims; this drop-in adds the SDK's own bin (needed for
# `gcloud components install <x>`) plus bash completion. Auth/config live in ~/.config/gcloud
# (independent of the install). Update with `mise upgrade gcloud` (or `maintain`), not `gcloud components update`.
if [[ -x ~/.local/bin/mise ]]; then
    _gcloud_sdk="$(~/.local/bin/mise where gcloud 2>/dev/null)"
    [ -f "$_gcloud_sdk/path.bash.inc" ] && . "$_gcloud_sdk/path.bash.inc"
    [ -f "$_gcloud_sdk/completion.bash.inc" ] && . "$_gcloud_sdk/completion.bash.inc"
    unset _gcloud_sdk
fi
