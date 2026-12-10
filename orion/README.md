# Orion

Our own look for websites, taken from the Orion skin on our Mastodon server:
warm paper on a slightly darker desk, dark ink, one accent colour, and
buttons that are raised keys. Everything is set in Nachtzug Grotesk, code in
Nachtzug Mono. In the dark: night-blue paper, cream ink, the accent as a
warm light.

![Orion in light](preview-light.png)

![Orion in dark](preview-dark.png)

Open `demo.html` to see every piece, to try the colours and to see the same
page in each of the layouts.

## How to use it

Copy the whole folder into the site (the fonts are found next to the
stylesheet) and link it:

```html
<link rel="stylesheet" href="orion/orion.css">
```

Plain HTML elements are styled as they are: headings, paragraphs, links,
lists, tables, code, `kbd`, quotes, forms, `details`. Every `button` is a
key. `hr` is a line with a small lotus in the middle.

Everything else is a piece with a class. **Orion is a set of pieces, not a
layout.** Take the ones the page needs and leave the rest: no page needs
all of them, and none of them needs another. In particular, a page does not
need a menu down its side; most do better without one.

## The pieces

### Keys

| Class or attribute | What |
|---|---|
| `button`, or `orion-key` on a link | a raised key |
| `is-main` | the one main action, in the accent colour |
| `is-small` | a smaller key |
| `is-risk` | a key for something that cannot be undone: accent ink and an accent lip |
| `is-quiet` | a minor action: flat until the pointer is on it |
| `aria-pressed="true"` | a key that is on stays down: no lip, its face sunk. The shape says it, with no mark and no colour |
| `orion-joined` around two to five keys | keys joined into one block, for a choice of one among few; the chosen one has `aria-pressed="true"` |
| `orion-switch` on a tick box | a sliding switch, for a setting that stays |
| `orion-tag` | a small key for a tag or hashtag |

### Things in a list

| Class | What |
|---|---|
| `orion-stack` | a list of cards on a darker backing |
| `orion-card` | one thing in a list: rounded, outlined, with a raised bottom edge |
| `orion-list` | rows to press, one under the other: places to go, things that wait. The row for where you are has `aria-current`. A last child of a row goes to the right, small and in mono (a time, a state) |
| `is-lined` on `orion-list` | the same rows inside one outlined card, with lines between |
| `orion-tabs` with `role="tab"` children | tabs over a page; the open one has `aria-selected="true"` |
| `orion-menu` | a menu that opens from a key: a card of rows; the chosen row has `aria-checked="true"`. Placing it is the page's job |

### Notices and labels

| Class | What |
|---|---|
| `orion-note`, with `is-ok` or `is-bad` | a bar for a notice or something hidden; gold unless told otherwise. A last child (a button) goes to the right |
| `orion-toast`, shown with `is-on` | a short word at the foot of the window after something was done; it slides in and the page takes it away again |
| `orion-pill` with `is-ok`, `is-wait` or `is-bad` | a small label for a state |
| `orion-chip` | a flat label for a thing that was added (a file, a remark); a `button` inside is its × |
| `callout`, with `callout-tldr`, `callout-info`, `callout-tip`, `callout-warn`, `callout-note` | a notice inside the prose, in the same sunken well as a quote; the label at its head takes the type's colour and the tint is faint. `callout-btw` stays a flat aside: left edge, italic, no well — a voice inside the prose, not a quoted block |

### Small helpers

| Class | What |
|---|---|
| `orion-form` | a form as two columns, labels left and fields right; one column on a phone |
| `orion-row` | things side by side with a gap, wrapping |
| `orion-avatar` | a picture of a person, with rounded-square corners |
| `orion-trail`, `orion-quiet`, `orion-foot` | the trail above a heading, quiet text, the line at the foot |
| `orion-brand` | the site's name; a `small` inside is the line under it |

### Code tokens

Inside a `pre`, four classes colour the tokens. The theme does not parse
code: whatever builds the page stamps the spans — Pygments, Rouge, a
highlighter run at build time — and the page itself needs no JavaScript.
The names match sah-web's highlighter, so its output lights up as is.

| Class | What |
|---|---|
| `tok-kw` | a keyword: the accent colour, set |
| `tok-str` | a string: the green |
| `tok-num` | a number: the gold |
| `tok-com` | a comment: quiet ink, italic |

### Ways to lay a page out

These are options, and a page may use none of them: the pieces above work
in any layout of your own. Choose by what the page is, not by habit.

| Class | Good for |
|---|---|
| `orion-sheet` | one sheet in the middle of the window: a small tool, a form, an article |
| `orion-column` holding `orion-top` and `orion-page` | a few pages: the name and the links in a row on top, the page under it |
| `orion-page` alone | the paper itself, in a layout of your own |
| `orion-frame` with `orion-side` and `orion-page` | many pages or a long list that must stay in view (an app with conversations, a manual). Not for a site with three links |

In `orion-top` and `orion-side`, the link to the current page has
`aria-current="page"`.

## Motion

- A key sinks 2px in 50ms under a press and springs back in 260ms, a little
  past its place and back. A key that is on stays down.
- A switch slides in 140ms. A toast slides up and fades in 150ms.
- Nothing else moves. Motion only answers a press; nothing moves to get
  attention, and nothing loops.
- People who ask their computer for less motion get none. A page can offer
  the same as a setting of its own: `data-orion-still` on `<html>` switches
  all motion off.

## Light, dark and the accent colour

The page follows the computer's light or dark setting, via
`prefers-color-scheme`. There is no manual override: one way to be, one way
to see.

The accent is Betelgeuse, an ember red, unless `<html>` carries
`data-orion-color` with one of these:

| Value | Colour |
|---|---|
| (none) | Betelgeuse, ember red |
| `ink` | dark ink keys, violet links |
| `nebula` | violet |
| `sah` | gold |
| `rigel` | blue |
| `nile` | green |

## Settings

Every colour and size is a variable at the top of `orion.css`, all starting
with `--orion-`. Colours are written as `light-dark(light, dark)`, so one
line holds both. To change one for a site, set it again after the link, for
example `:root { --orion-max-width: 900px; }`.

`--orion-font-size` (17px), `--orion-max-width` (760px) and
`--orion-side-width` (250px) are the ones most often changed.

Three settings were added in December 2026 for the worlds in
`orion-worlds/`. Without them set, Orion looks exactly as before:

| Setting | What | When not set |
|---|---|---|
| `--orion-ornament` | the drawing in the middle of `hr`, an SVG used as a mask | the lotus |
| `--orion-ornament-color` | its colour | quiet ink |
| `--orion-heading-font`, `--orion-heading-features` | the typeface of `h1` to `h4`, and its font features (for example ligatures) | the text's own |

## Rules for a new page

For whoever builds a site with this, a person or an agent:

- Start from what the page is for, then pick pieces. Do not start from the
  demo's layout and fill it in. A side menu, tabs, cards and a toast are
  each there for when they are needed, not to be used because they exist.
- Use the variables. Do not write a colour, a font or a corner radius of
  your own into the site; if something is missing, add a variable here.
- One accent colour for a page. It is for links and the one main action.
  A page has at most one `is-main` key in view.
- Things you can press look raised: a lighter top, a darker lip under them,
  and they sink when pressed. Things you cannot press are flat. (`is-quiet`
  is the one exception, for minor actions next to raised ones.)
- A choice of one among two to five is joined keys, not a drop-down. A
  setting that is on or off is a switch, not a tick box. A state is never
  told by colour alone: the shape or a word says it too.
- Words and symbols together: a key with only a symbol needs a name for
  screen readers and a `title`.
- A list of separate things (posts, entries, results) is an `orion-stack`
  of `orion-card`s. Rows to press (places, things that wait) are an
  `orion-list`.
- Paper on desk: content sits on `--orion-paper`, the page behind it is
  `--orion-desk`. No pure white and no pure black.
- Code blocks and quotes sit in a sunken well: `--orion-sunk`, the lip
  colour pressed into the page, with a shadow along the top edge, the way a
  key is pressed onto its lip. A quote's mark is gold at its corner.
- A callout sits in the same well, round at all four corners; the type's
  colour lives in its label and its faint tint, never in an edge. Only the
  `btw` aside keeps a left edge, because it is a voice inside the prose.
  It works as a div or as a blockquote (the markdown `>` plus `{: .callout }`
  form); the gold quote mark stays on plain quotes only.
- No drop shadows that blur, no gradients other than the faint one on keys,
  no glass or glow.
- Corners are 7px for keys and fields, 9px for cards, 14px for the page.
- Egypt and the night sky may show in small things: the lotus on `hr`, gold
  for what is precious (a favourite, a note). Do not replace an icon people
  must recognise with a decorative one.
- Motion is as in "Motion" above and no more.
- No mascot, character or picture in a corner. The raptor belongs to the
  Mastodon skin (`mastodon/`) only; Orion pages and Orion worlds have none.
- Check a new page in light and in dark, and at the width of a phone.

The stylesheet has no comments, on purpose; what a reader must know is here.

## Fonts

Both our own, under the SIL Open Font License 1.1, with their licence files
in `fonts/`: Nachtzug Grotesk (400, 500 and 600) and Nachtzug Mono 1.7
(variable, 400 to 700, upright and italic).

## Where it comes from

The colours, keys and cards are those of `mastodon/orion/theme-orion.css`.
The keys that stay down, the joined keys, the switch, the tabs, the lists,
the chips, the menu and the toast come from sah-web's page (December 2026).
This folder is the general form; the Mastodon skin and the Forgejo theme
are the same look fitted to those programs. A change to the look belongs in
all three, or the README of the one left behind should say that it differs. The new pieces
of December 2026 are only here: the Mastodon skin and the Forgejo theme
style those programs' own parts and have no use for them.
