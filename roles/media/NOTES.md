# Media Role Notes

## Unwired assets saved from first-draft

- `files/mpd/`
- `files/ncmpcpp/`
- `files/mpv/`
- `files/jellyfin-mpv-shim/reference/mpv-ext/`

These are intentionally stored in the repo now but are not yet wired into the
role tasks.

## Future work

- Evaluate whether MPD/NCMPCPP should become a real optional media stack.
- Review whether `mpv-gif.lua`, `autocrop.lua`, and `autosub.lua` should be
  kept as in-repo references or replaced by fresher upstream versions when the
  MPV workflow is revisited.
- as well as the auto resume one if it's not build in
- Compare the shipped classic release-format role support against `mpv-ext`
  before deciding whether the public role needs a second variant.
- Classic-mode `script=/usr/lib/mpv-mpris/mpris.so` was tested on Arch with
  Jellyfin MPV Shim `2.10.0-2`, `mpv 0.41.0`, and `mpv-mpris 1.2-2`; it failed
  to load in the libmpv backend with `undefined symbol: mpv_get_property_string`.
  This is a limitation of the tested embedded libmpv setup, not evidence that
  MPRIS always requires `mpv_ext`. Evaluate external mpv via `mpv_ext` as a
  follow-up; installing `mpv-mpris` alone does not resolve the embedded-backend
  loading failure.
- Track the unreleased `users.json` credential model once Jellyfin MPV Shim
  ships a release beyond `v2.10.0`. The current latest release still expects
  `cred.json`, so that is what the public role manages today.
- Consider optional media packages such as `glava` and `miniplayer` later,
  but do not wire them until the playback/UI story is clearer.
