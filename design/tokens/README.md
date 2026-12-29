# Moment Cut design tokens (Figma ⇄ code)

> For the React website in `app/` only. The new app for iPhone, iPad and Mac reads `design/tokens.json`.

`tokens.json` in this folder is the **one source** of the app's colours, type, spacing, radii and shadows.
`app/src/styles/tokens.css` is generated from it (`app/tools/tokens-to-css.mjs`), and every React component reads those
`--mc-*` CSS variables. The site deploy (`.github/workflows/pages.yml`) regenerates `tokens.css` before every build, so a
change to `tokens.json` on `main` — typed in GitHub, or pushed from Figma with Tokens Studio — restyles
https://shrlak.github.io/momentcut/ a few minutes later. Nothing else has to change.

The photo strip itself (frames, stickers, text on the 4-cut) is drawn on canvas by the engine and is **not** a token.

## What is in tokens.json

Tokens Studio "single file" format with W3C DTCG keys (`$value`, `$type`, `$description`). Sets:

| Set | Becomes | Holds |
|---|---|---|
| `core` | `:root { … }` | every token, Christmas accents as the default |
| `edition/ny`, `edition/val`, `edition/grad`, `edition/bday`, `edition/basic` | `body.ed-<id> { … }` | the tokens an edition overrides (accents, glows, paper tint) — same paths as in `core` |

Themes (`$themes`) pair `core` with each edition set, so in Figma you can switch the whole file between 설날, 생일, 일반 …

Groups in `core` (each one is a commented line block in tokens.css):

| Group | Tokens (CSS name = `--mc-` + the token's own key) | Tokens Studio type |
|---|---|---|
| `paper` | ink, ink-2, paper, plum, noir, noir-2, on-noir, claret, claret-deep, champagne, rule | color |
| `gold` | gold, gold-hi, gold-lo, on-gold | color |
| `accent` | accent, accent-hi, accent-deep, on-accent, accent-2…, glow-a/b/c | color |
| `surface` | surface, surface-2, surface-hover, sunken, elevated, scrim, field, border, border-strong, sel-bg | color |
| `text` | text, muted, faint, danger | color |
| `type` | font-ui, font-display, font-brand · fs-xs … fs-2xl · fw-regular, fw-medium, fw-semibold | fontFamilies · fontSizes · fontWeights |
| `shape` | r-xs … r-xl, r-pill, r-btn · shadow-1/2/3, shadow-photo · focus · arrow | borderRadius · boxShadow · color · other |
| `grain` | grain (the paper noise, an inline SVG) | other |
| `spacing` | s1 … s7 · ease | spacing · other |
| `legacy` | bg1, bg2, red, green, gold, text, muted, panel, line → references like `{paper.ink}` (plain `--bg1` names, read by older modules) | color |

Rules the generator follows: the CSS name is `--mc-<key>` (so renaming a **key** renames the CSS variable — components
would lose it; rename only the group or the description). New tokens are fine (they become new variables).
`{group.key}` references become `var(--mc-key)`. Shadows are Tokens Studio shadow objects (`x`, `y`, `blur`, `spread`,
`color`, `type`). Colours may be hex or `rgba(…)`.

## Connect Tokens Studio for Figma to this repo (once, by the designer)

1. In Figma: **Plugins → Tokens Studio for Figma** (free plan is enough for GitHub sync).
2. **Settings → Sync providers → Add new → GitHub**, and fill in:
   - **Name**: Moment Cut
   - **Personal Access Token**: a *fine-grained* token (GitHub → Settings → Developer settings → Personal access tokens →
     Fine-grained tokens → Generate new token): *Repository access* → **Only select repositories** → `shrlak/momentcut`;
     *Permissions* → **Contents: Read and write** (Metadata: read-only is added automatically). Nothing else. Give it an
     expiry date and keep it only in the plugin.
   - **Repository**: `shrlak/momentcut`
   - **Branch**: `main` (or a branch such as `design` if changes should be reviewed in a pull request first; the site only
     deploys from `main`)
   - **File path**: `design/tokens/tokens.json`
   - **Base URL**: leave empty
3. **Save** → Tokens Studio pulls the file; the sets and themes above appear.
4. Token format: keep **W3C DTCG** (`$value`) — Settings → Token format. (The generator also reads the older `value`
   format, but stay with one.)
5. Edit tokens, then **Push to GitHub** (arrow-up icon) with a short commit message. On `main` the Pages workflow runs and
   the live site updates; watch it under the repo's **Actions** tab.

If the workflow fails at "Design tokens", the message says why: an unknown reference (`{group.key}` that doesn't exist),
an edition token whose path isn't in `core`, or `tokens.css` edited by hand.

## Figma native variables

Tokens Studio can also write these tokens into **Figma variables** (Tokens Studio → Styles & Variables → *Export to Figma*:
pick the themes; each theme becomes a mode, e.g. collection "Moment Cut", modes Christmas / 설날 / 생일 / 일반).
Use those variables in the Figma designs so frames switch with the edition, exactly like `body.ed-*` does in the app.
The direction of truth is **tokens.json → Figma variables**: if you change a variable directly in Figma, also change the
token in Tokens Studio (or re-import variables into Tokens Studio) and push, otherwise the site won't see the change —
GitHub only ever reads `tokens.json`.

## For developers

```sh
cd app
npm run tokens         # tokens.json → src/styles/tokens.css
npm run tokens:check   # fails if tokens.css is out of date (build:root and build:app run this)
```
`tokens.css` carries a hash of its own text: if it was edited by hand, `npm run tokens` stops instead of dropping the
edit — move the change into `tokens.json` (or run `node tools/tokens-to-css.mjs --force` to throw it away).
The same JSON always produces byte-identical CSS (round trip checked when the file was created, 2026-12-29: all 133
existing values identical, plus 3 new font-weight tokens).
