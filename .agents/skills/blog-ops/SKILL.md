---
name: blog-ops
description: >-
  Operational and verification runbook for the personal blog at https://blog.kanju.dev/ (Denote Silo, ox-hugo,
  Hugo PaperMod, Nix flakes, secretlint, GitHub Actions, Cloudflare Workers).
  Use when modifying scripts/export.el, flake.nix, hugo.toml, custom.css, or
  CI/CD deployment workflows, or when troubleshooting build/deploy failures.
---

# Blog Operations & Verification Runbook

## 1. Isolated Export Test (Without Touching `org/`)

Never create temporary test articles inside `org/`. To verify `scripts/export.el`
(`denote:` -> Hugo `relref`, draft/missing fallback, `+0900` -> `+09:00` date
normalization, default `user-full-name`):

1. Create a temporary directory under `/tmp` (`mktemp -d`) and copy `scripts/export.el` and `hugo.toml`.
2. Create synthetic Denote notes (published + draft + cross-link) inside `$TMP/org/`.
3. Run:
   ```sh
   (cd "$TMP" && nix develop /Users/kanjyuhayashi/workspace/blog --command emacs --batch -Q --load scripts/export.el --funcall blog/export-all)
   ```
4. Assert exported Markdown lands in `$TMP/content/posts/` (not `$TMP/org/content/`), dates preserve `+09:00`, published `denote:` links emit `{{< relref "..." >}}`, and draft/missing links degrade to plain text.
5. Clean up `$TMP` via `trap 'rm -rf "$TMP"' EXIT`.

## 2. Pure Nix Build & Output Assertions

Remember Nix flakes ignores untracked Git files (`git add` new files first):

```sh
OUT=$(nix build --no-link --print-out-paths .#site)
```

Verify key artifacts in `$OUT`:
- `index.html`, `about/index.html`, `index.xml`, `sitemap.xml`, `404.html` exist.
- `sitemap.xml` / `index.xml` reference `https://blog.kanju.dev/`.
- `about/index.html` contains no unparsed literal `=code=` markers or en-dash `--` corruption.
- Bundled CSS (`$OUT/assets/css/stylesheet*.css`) contains custom Dracula/Alucard tokens (`#ff79c6`, `#fffbeb`, `#a3144d`) when editing `assets/css/extended/custom.css`.

## 3. Linters & Secret Detection

```sh
nix develop --command npm run lint:secret
nix develop --command actionlint
```

- `secretlint` v14+ bundles `@secretlint/secretlint-rule-preset-recommend` natively (do not re-add the deprecated standalone preset package).

## 4. CI/CD & Cloudflare Workers Deployment

- **Architecture**: `ci.yml` runs on `pull_request` and `workflow_call`, uploading the built site as artifact `site-dist`. `deploy.yml` invokes `ci.yml`, downloads `site-dist` into `public/`, and deploys via `cloudflare/wrangler-action@v4` (`command: deploy`).
- **Avoid `DeterminateSystems/magic-nix-cache-action`**: requires FlakeHub registration and causes failure annotations/hangs in Post steps.
- **Preserve Dashboard Custom Domain**: keep `routes` omitted from `wrangler.jsonc`.
- **Live check after deploy**: verify HTTP `200` on `/`, `/about/`, `/index.xml`, `/sitemap.xml` and HTTP `404` on a nonexistent path at `https://blog.kanju.dev/`.
