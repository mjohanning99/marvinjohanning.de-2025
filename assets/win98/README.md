# Win98

A Windows 98 style theme for ordinary websites: the whole page is a window,
with a title bar, a menu of chunky buttons, an address bar, a sunken reading
area and a status bar at the bottom. Light and dark mode are built in.

It is one plain CSS file. There is no build step and it works with any kind
of site: hand-written HTML, Jekyll, Hugo, anything.

Open `demo.html` in a browser to see every part of it.

## Using it on a site

1. Copy this whole `win98` folder into the site (for example to `assets/win98/`).
2. Link the stylesheet in the page's `<head>`:

   ```html
   <link rel="stylesheet" href="/assets/win98/win98.css" />
   ```

3. Use this skeleton for the page (copy it from `demo.html`):

   ```html
   <body class="win98-desktop">
     <div class="win98-window">
       <div class="win98-titlebar">
         <div class="win98-title">
           <img src="/assets/win98/icons/home.png" alt="" />
           <span>Page title</span>
         </div>
         <div class="win98-controls" aria-hidden="true">
           <button tabindex="-1">_</button>
           <button tabindex="-1">&#9723;</button>
           <button tabindex="-1">&#10005;</button>
         </div>
       </div>

       <nav class="win98-toolbar">
         <ul class="win98-menu">
           <li><a href="/" aria-current="page"><img src="/assets/win98/icons/home.png" alt="" /> Home</a></li>
           <li><a href="/about.html"><img src="/assets/win98/icons/notes.png" alt="" /> About</a></li>
         </ul>
       </nav>

       <main class="win98-content">
         <h1>Hello</h1>
         <p>Your content goes here.</p>
       </main>

       <footer class="win98-statusbar">
         <p>© 2026 example.com</p>
       </footer>
     </div>
   </body>
   ```

   The address bar (`win98-addressbar`) and the line between toolbars
   (`win98-separator`) are optional.

The menu button for the page you're on gets `aria-current="page"`, which
makes it look pressed in.

## Changing colours and fonts

Every colour and font is a setting at the top of `win98.css`. Don't edit
that file; override the ones you want in your own stylesheet, loaded after
it:

```css
:root {
  --win98-accent: #000080;   /* title bar, left end */
  --win98-accent-2: #1084d0; /* title bar, right end; heading lines */
}
```

Those two lines give the classic blue Windows 98 title bar. The most useful
settings:

| Setting | What it is |
| --- | --- |
| `--win98-accent`, `--win98-accent-2` | Title bar gradient, links, heading lines |
| `--win98-desktop`, `--win98-desktop-image` | Page background behind the window |
| `--win98-face` | Grey of buttons, bars and the window frame |
| `--win98-paper` | Background of the reading area |
| `--win98-font-body`, `--win98-font-heading`, `--win98-font-ui` | Text, headings, and the "system" font on buttons and bars |
| `--win98-max-width` | How wide the window gets |

A setting changed in `:root` applies in both light and dark mode. To give
dark mode its own value, set it again inside a dark-mode block. Do this for
background and text colours, or dark mode ends up with light surfaces:

```css
@media (prefers-color-scheme: dark) {
  :root {
    --win98-paper: #202020;
  }
}
```

Dark mode follows the visitor's system setting. To force one, put
`data-theme="dark"` or `data-theme="light"` on the `<html>` tag.

## Extra pieces

- **Small windows inside the page:** a `win98-window` with `is-small`
  (full width) or `is-float` (floats right; add `is-left` to float left),
  holding a `win98-titlebar` and a `win98-window-body`. Add
  `is-inactive` to the title bar for the grey look. A `win98-caption` under the
  body works as a status line.
- **Buttons:** `class="win98-button"` on a link or `<button>`. Put several in
  a `win98-button-row` for big, evenly spread buttons.
- **Decorative first letters:** wrap text in `win98-dropcaps`; the first
  paragraph after each `h1` and `h2` gets a fancy initial.
- **Book-style paragraphs:** wrap text in `win98-indent` for indented
  paragraphs with no gap between them.
- **Framed picture:** an `<img>` inside `win98-picture` gets a sunken frame.

## What's in the folder

- `win98.css` — the theme
- `fonts/` — Crimson Pro (body), Cinzel (headings), Courier Prime (code),
  Rediviva (decorative initials) and a Windows 98 style system font
- `icons/` — a few 32×32 Windows 98 style icons and the Windows logo
- `background.png` — the faint speckled desktop texture
- `demo.html` — every part of the theme on one page
