# AGENTS.md

Personal blog (`https://blog.kanju.dev/`) built with Emacs Denote Silo (`org/`), `ox-hugo`, Hugo (PaperMod + Dracula/Alucard CSS), Nix flakes, and Cloudflare Workers (Static Assets).

## Guardrails

- **Do not author blog posts under `org/`** unless explicitly requested; the user writes posts themselves.
- **Single source of truth**: keep `.org` sources in `org/` only. Never commit generated files under `content/` or `public/`.
- **Nix flakes workflow**: run `hugo`, `emacs`, `npm`, and `actionlint` via `nix develop --command ...` (not global PATH), and `git add` new files before running `nix build .#site`.
- **Japanese Org emphasis**: add spaces around `=code=`, `*bold*`, and `/italic/` when adjacent to Japanese punctuation or fullwidth parentheses (otherwise Org leaves markers literal).
- **Theme customization**: do not fork or patch PaperMod; put CSS overrides in `assets/css/extended/custom.css` and config in `hugo.toml`.
- **Cloudflare Workers**: never add `routes` to `wrangler.jsonc` — `blog.kanju.dev` is managed in the Cloudflare Dashboard and omitting `routes` preserves it with minimal `Workers Scripts: Edit` token permissions.

## Verification

Run after changes:

```sh
nix build .#site
nix develop --command npm run lint:secret
nix develop --command actionlint
```

Local preview (includes drafts): `nix develop --command blog-serve`

## References

- Architecture & ADRs: `docs/architecture.md`
- Authoring & Cloudflare ops: `docs/authoring.md`
