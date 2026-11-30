---
version: 1
slug: "web-index-html"
primary_target: "web/index.html"
related_targets: ["src/app/view.mbt"]
---

# Surface: eywrt app (login and device screen)

Scope: the whole app shell, the login form and the Devices section. Visitor mode: Operate.

Audience and job: the router's owner at a desktop, in short admin sessions: find a device, read its exact addresses, reserve or release an address. A phone must work.

Constraints: dark only; plain English labels; standard controls; no external fonts or assets (static files on the router); CSS in `web/`, markup in `src/app/view.mbt`.

Unresolved: VLAN and WireGuard sections do not exist yet; the shell must take them as further framed sections.

## Direction contract

THESIS: A router admin screen in the colours and frames of a BBS ANSI screen, while every control stays a normal button, input or table. It refuses the grey-card dashboard with one accent colour.

OWN-WORLD: The 16-colour VGA text palette on true black: blue band, cyan frames and header rows, yellow titles, green, yellow and magenta states. Two-pixel dither for the shade ramp. Double-line frames with the title set into the top border. Square corners, inverse-video selection, a block-letter wordmark drawn from cells.

STORY: The owner sees which router they are on, reads the device table at a glance, knows each device's reservation state from its mark, and changes it with one button.

FIRST VIEWPORT: A 96px band across the top: solid blue dissolving right through three dither steps to black; the block-letter wordmark at left, hostname, release and model beside it, Log out at right. Below, one double-line frame titled Devices holds a summary line with Refresh at its right, then the table: inverse-video header, one row per device, reservation mark and text, action button at the row's right end.

Signature move: the dithered shade-ramp band and the titled double-line frame. Motion: the band draws in from the left in steps once, when the screen appears.

FORM: ANSI Board, position 1 on the ordered list. seed:4785fa3986b4a475

FINISH: unreviewed and undocumented is unfinished; this build ends with the finish review, the verdict, DESIGN.md, and every shipping raster carrying its provenance
