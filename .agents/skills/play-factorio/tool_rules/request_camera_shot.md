# `request_camera_shot` Rules

Take a consented remote screenshot through a human player's
engineer camera. This only _generates_ a shot; retrieving it
needs the `automatron_camera` symlink setup below.

## Setup (user must do this first)

Before calling the tool, the user must:

1. Open the Automatron Camera GUI.
2. Turn on **"Allow remote shots"**. Confirm the button now
   says **"Stop allowing remote shots"** — if it still says
   "Allow remote shots", remote shots are off.

If the user has not done this, STOP and ask them to. Do not
call the tool and assume it worked.

## Use

Params: `preset` (`"detail"` | `"work"` | `"overview"` |
`"survey"`, optional), `resolution` (optional),
`show_entity_info` (optional).

Returns `status` + `tick`:

- `queued` — shot queued (remote shots on).
- `cooldown` — a shot is already queued; wait and retry.
- `no-viewer` — no viewer / remote shots off. Re-check the
  GUI setup above.

Tested with remote shots off: every preset returned
`no-viewer`. Tested with remote shots on: first call
`queued`, an immediate second call `cooldown`.

## Getting the images (symlink setup)

Shots land in `script-output/automatron_camera` inside the
user's Factorio game data directory. To read them from the
working directory, there must be an `automatron_camera`
symlink folder in the working directory pointing at it.

If it is not there, STOP and ask the user's permission to
create it. Do not create it silently.

Target, by OS (Factorio user data directory):

- Linux: `~/.factorio/script-output/automatron_camera`
- Windows: `%APPDATA%\Factorio\script-output\automatron_camera`
  (i.e. `C:\Users\[user]\AppData\Roaming\Factorio\script-output\automatron_camera`)
- macOS: `~/Library/Application Support/factorio/script-output/automatron_camera`

If the agent has no shell access to create or verify the
symlink, give the user a command to run instead — do not
guess it is in place:

Linux / macOS, in the working directory:

```sh
# verify
ls -ld automatron_camera && readlink automatron_camera
# create (only with the user's permission)
ln -s "~/.factorio/script-output/automatron_camera" ./automatron_camera
# macOS target instead:
ln -s ~/Library/Application\ Support/factorio/script-output/automatron_camera ./automatron_camera
```

Windows PowerShell, in the working directory:

```powershell
# verify
Get-Item automatron_camera | Format-List LinkType, Target
# create (only with the user's permission)
New-Item -ItemType SymbolicLink -Name automatron_camera -Target "$env:APPDATA\Factorio\script-output\automatron_camera"
```

After the symlink is in place, request a shot, wait for the
`cooldown` to clear, then read `automatron_camera/latest.png`
(if it exists). That is always the image path — do not look
for other filenames. Every successful `request_camera_shot`
overrides the previous `latest.png`, so read it before
requesting the next shot, or the previous image is lost.
Do not claim an image was retrieved until `latest.png` has
actually been seen there.
