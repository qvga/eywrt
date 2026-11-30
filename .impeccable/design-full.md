# Design: ANSI Board

The look of eywrt, as built. Source of truth for values: `web/style.css`.

## World

A BBS ANSI screen: the 16-colour VGA text palette on true black, a dithered shade-ramp band and double-line frames. The world contributes type, palette, density and one signature (the band and the titled frame). Controls stay standard HTML buttons, inputs and tables. Labels are plain English. Dark only.

## Palette

| Token | Value | Used for |
|---|---|---|
| `--black` | `#000000` | page ground |
| `--blue` | `#0000aa` | band, input fields |
| `--cyan` | `#00aaaa` | frames, table header, buttons, MAC addresses, labels on narrow screens |
| `--hi-cyan` | `#55ffff` | summary line, form labels, button hover, saving status |
| `--yellow` | `#ffff55` | frame titles, focus ring, "applies at next renewal" |
| `--green` | `#55ff55` | reservation in effect |
| `--magenta` | `#ff55ff` | not connected |
| `--dark-red` | `#aa0000` | error bar (white text) |
| `--red` | `#ff5555` | blocked |
| `--grey` / `--white` | `#aaaaaa` / `#ffffff` | values / names |
| `--rule`, `--hover`, `--off` | `#004848`, `#001c1c`, `#003c3c` | cyan at low strength: row rules, row hover, disabled buttons |

Text on black is at least 7:1; black on cyan is 7.2:1.

## Type

One system monospace stack, 15px/1.6, tabular numerals. No webfont: the router serves everything and may be offline. The wordmark is `web/wordmark.svg`, block letters drawn from 6px cells with a cyan drop.

## Components

- **Band** (`.band`): 96px; solid blue to 40% of the width, then three 2px-dither steps (3/4, 1/2, 1/4 blue). Holds the wordmark, router facts and Log out. Draws in from the left in 18 steps once.
- **Frame** (`.frame`): 4px double cyan border, yellow `h2` set into the top border. One frame per job; new sections (VLANs, WireGuard) are further frames in `main`.
- **Buttons**: black bold text on cyan, square. Hover bright cyan, pressed yellow, disabled dark cyan. `.quiet` is grey (Log out).
- **Inputs**: white on blue, yellow caret, no border.
- **Table**: inverse-video header (black on cyan), hairline row rules, hover tint. Below 760px each row becomes a block of labelled values with a full-width action button; labels come from the same list as the column heads (`columns` in `src/app/view.mbt`).
- **State cells** (`td.state`): mark, state text, then the button that changes it. Reservation: solid green = reserved; yellow dither = reserved, applies at next renewal; hollow grey = not reserved; dotted magenta = reserved, not connected. Access: hollow grey = allowed; red cross = blocked. The text beside the mark always says the same. Buttons that undo or restrict (Remove, Block) are `.quiet` grey; the one that restores (Allow) is cyan.
- **Status**: "Saving…" with a blinking block; errors as a dark-red bar.

## Browser surfaces

Selection is inverse video (black on grey). Focus ring 2px yellow, offset 2px. Thin cyan scrollbar. Autofilled inputs stay blue.

## Motion

Two things move: the band's stepped draw-in and the saving block's blink. Both stop under `prefers-reduced-motion`.

## Known deviation

The design detector flags the dither as "repeating-gradient stripes". It is the world's shade ramp and is kept on purpose.
