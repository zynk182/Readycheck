# Readycheck
Readycheck is an addon that is based off FFXIV's readycheck with only basic function for FFXI. 

# ReadyCheck v1.1.5

FFXIV-style Ready Check addon for CatEyeXI / Ashita v4.

## Features

* FFXIV-style popup window
* Yes / No response buttons
* Party-wide ready checks
* Works with players who do not have the addon
* Trust NPCs are ignored
* Automatic timeout after 60 seconds
* Party-wide completion announcements
* Leader summary messages
* No visible protocol IDs or debug messages

---

## Installation

1. Copy the `readycheck` folder into:

```
Ashita/addons/
```

2. Start Ashita.

3. Load the addon:

```
/addon load readycheck
```

4. Verify the addon loads:

```
[ReadyCheck] Loaded. Use /rcheck start to begin a ready check.
```

---

## Commands

### Start Ready Check

```
/rcheck start
```

Starts a 60-second ready check for all party members.

---

### Cancel Ready Check

```
/rcheck cancel
```

Cancels the active ready check.

---

## How It Works

### Addon Users

Players with ReadyCheck installed receive a popup window:

```
Ready Check

Are you ready?

[ Yes ] [ No ]
```

Selecting Yes or No automatically submits their response.

---

### Players Without the Addon

Players without the addon can participate by typing one of the following in Party Chat:

```
yes
ready
```

or

```
no
not ready
```

The party leader's addon will automatically record their response.

---

## Successful Ready Check

When all party members respond Yes:

```
[ReadyCheck] Everyone is ready.
```

The message is sent to the entire party.

---

## Failed Ready Check

If a player responds No:

```
[ReadyCheck] Not everyone is ready.
```

The leader receives a summary of responses.

---

## Timeout

If all responses are not received within 60 seconds:

```
[ReadyCheck] Ready check expired.
```

The leader receives a summary showing:

* Ready Players
* Not Ready Players
* No Response Players

---

## Trust Support

ReadyCheck ignores Trust NPCs automatically.

Only real party members are counted.

This prevents dismissed or stale Trusts from blocking completion.

---

## Requirements

* Ashita v4
* CatEyeXI

---

## Version History

### v1.1.4

* Added FFXIV-style popup
* Added party-wide ready checks
* Added support for non-addon players
* Added timeout handling
* Added leader summaries
* Added Trust filtering
* Removed visible protocol IDs
* Simplified Yes / No response workflow

---

### v1.1.5

* Added more Trust to ignore list
* Added alliance support

## Credits

Kegfreak

