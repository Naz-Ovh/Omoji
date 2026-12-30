# Skin Tones

`omoji` maintains one global skin tone for the entire popup, indexed `0` (default yellow) through `5` (dark):

| Index | Tone | Preview color |
| --- | --- | --- |
| `0` | Default | `#ffcf33` |
| `1` | Light | `#f8dfc9` |
| `2` | Medium-light | `#efc9a0` |
| `3` | Medium | `#cf9f78` |
| `4` | Medium-dark | `#a87450` |
| `5` | Dark | `#6d4735` |

The selected tone applies to every emoji in the grid that supports skin-tone modifiers. Collected emoji in the bottom tray keep the tone they were collected with, and config `favorites` written with an explicit tone modifier keep that tone.

## Opening and Using the Tone Row

A `22 px` dot showing the current tone sits on the right side of the search bar, whichever emoji is selected.

- Press **`Shift+Enter`** on any selected emoji (or click the tone dot) to expand six dots in place of the emoji name and single dot, spaced `9 px` apart with a `2 px` ring around the current tone.
- While the row is open:
  - **`Left` / `Right`**: step through tones `0`–`5` with wrap-around, updating the grid immediately without moving selection or scroll position.
  - **`Enter`**: keep the tone, close the row, and insert the selected emoji in that tone (if emoji are already collected, the selected emoji is appended to the tray first).
  - **`Ctrl+Enter`**: collect the selected emoji in that tone into the tray and close the row.
  - **`Shift+Enter`**: close the row and keep the tone.
  - **`Esc`**: close the row and restore the previous tone without saving.
  - **Any other key**: keep the tone, close the row, and run that key normally.
  - **Click a tone dot**: select that tone and close the row.
  - **Click anywhere else**: keep the tone, close the row, and handle the click normally.

## Persistence & Usage Merging

- The tone is saved in `$XDG_STATE_HOME/omoji/tone` (fallback `~/.local/state/omoji/tone`) as a single digit `0`–`5` followed by a newline (`\n`), written atomically only when changed.
- It is saved when the tone row closes with a change, or if the popup closes while the row is open with an unsaved change. Pressing `Esc` inside the tone row restores the previous tone and writes nothing.
- Missing or invalid tone files are ignored. When no valid tone file exists, `skin_tone` in `~/.config/omoji/config` provides the starting value.
- Usage history records every pick under its **base** emoji index rather than the toned variant. On load, any legacy toned usage entries are merged into their base entry by summing counts and keeping the newest timestamp so changing skin tones never creates duplicates in the Recent group.

See [../ARCHITECTURE.md](../ARCHITECTURE.md) for implementation details.
