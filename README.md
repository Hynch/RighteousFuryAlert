# Righteous Fury Alert

A simple World of Warcraft addon for Paladins that shows a flashing icon with the text **"Missing RF!"** whenever Righteous Fury (spell ID 25780) is not active.

## Features

- Flashing icon and "Missing RF!" text when Righteous Fury is missing
- Paladin only: does nothing on other classes
- Four alert statuses, selectable in the options panel:
  - **Disabled**: the addon is off
  - **Party / Raid**: active while you are in a party or raid group
  - **Tank role**: active while your assigned group role is Tank
  - **Always**: always active
- Options panel (`/rfa`)
- Minimap button (can be hidden in the options)
- Addon compartment entry (on clients that support it)
- Movable alert icon; the position is saved

## Installation

1. Download the latest release, or clone this repository.
2. Copy the addon folder into your AddOns directory so you end up with:
   `World of Warcraft/<client>/Interface/AddOns/RighteousFuryAlert/`
   containing `RighteousFuryAlert.toc` and `RighteousFuryAlert.lua`.
3. Restart the game or type `/reload`.

If you cloned the repository, make sure the folder is named `RighteousFuryAlert`, not the repository name.

## Usage

| Command | Action |
| --- | --- |
| `/rfa` | Open the options panel |
| `/rfa move` | Show the icon and unlock it for dragging; run again to lock it |

Minimap button: left-click opens the options, right-click shows/moves the icon, and dragging the button repositions it around the minimap.

## Compatibility

The `.toc` is set to interface version `16001`. If the addon shows as out of date on your client, update the `## Interface:` line. You can find your client's number with:

```
/dump (select(4, GetBuildInfo()))
```

The addon compartment entry only appears on clients that support it; everything else works without it.

## License

MIT. See [LICENSE](LICENSE).
