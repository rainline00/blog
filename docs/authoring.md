# 執筆・運用ガイド（Denote × ox-hugo × Hugo）

## 1. 日常の執筆ワークフロー

1. `org/` 配下に Denote 形式で新規 `.org` ファイルを作成（デフォルトは `#+hugo_draft: true` 推奨）。
2. ローカルでプレビュー確認:
   ```sh
   nix develop --command blog-serve
   ```
3. 公開準備ができたら `#+hugo_draft: false` に変更。
4. 秘密情報チェック & 本番ビルド検証:
   ```sh
   nix develop --command npm run lint:secret
   nix build .#site
   ```
5. `git add org/ static/` → `git commit` → `git push`（GitHub Actions が自動で Cloudflare Pages へデプロイ）。

---

## 2. ローカル Emacs 用の任意設定スニペット

### Denote Silo として切り替える設定（`denote-silo` 利用時）
`org/.dir-locals.el` に Silo 設定が書かれているため、`org/` 配下のファイルを開くと自動的に `denote-directory` がこのリポジトリの `org/` に向きます。明示的にサイロ一覧から新規作成したい場合は `init.el` に以下を追加します。

```elisp
(with-eval-after-load 'denote-silo
  (add-to-list 'denote-silo-directories
               (expand-file-name "~/workspace/blog/org")))
```

### YASnippet: 新規記事フロントマター（`blog-fm`）
```snippet
# -*- mode: snippet -*-
# name: blog-frontmatter
# key: blog-fm
# --
#+author: Kanju
#+hugo_section: posts
#+hugo_draft: true
#+hugo_custom_front_matter: :summary "${1:記事の要約}"
$0
```

### YASnippet: 日付フォルダ付き画像挿入（`blog-img`）
画像は `static/images/YYYY/MM/DD/<filename>` に配置します。

```snippet
# -*- mode: snippet -*-
# name: blog-image
# key: blog-img
# --
#+ATTR_HTML: :alt ${2:画像の説明}
[[file:`(format-time-string "/images/%Y/%m/%d/")`${1:image.png}]]
$0
```

---

## 3. Denote リンクの挙動（`scripts/export.el`）

- 記事内の `[[denote:YYYYMMDDTHHMMSS][リンクテキスト]]` は、エクスポート時に自動で Hugo の `{{< relref "..." >}}` へ変換されます。
- リンク先が下書き（`#+hugo_draft: true`）または Silo 内に存在しない場合は、本番サイトでのリンク切れを防ぐためプレーンテキストにフォールバックされます。

---

## 4. Cloudflare Registrar / Workers（Static Assets）セットアップ手順

1. **ドメイン取得**: Cloudflare Dashboard → **Domain Registration** → **Register Domains** で希望ドメインを取得（原価・DNS 自動管理）。
2. **Cloudflare Workers 作成**:
   - **Workers & Pages** → **Create** → **Workers** でプロジェクトを作成（`wrangler.jsonc` の `name` と一致させる。現在 `blog`）。
3. **独自ドメイン紐づけ**:
   - 作成した Worker → **Settings** → **Domains & Routes** → **Add** → **Custom Domain** に取得ドメイン（例: `blog.kanju.dev`）を入力（DNS レコードと SSL 証明書が自動設定）。
   - `wrangler.jsonc` には `routes` を書かないことで、Dashboard 側の Custom Domain 設定を維持する。
4. **GitHub Secrets 登録**:
   - Cloudflare Dashboard → **My Profile** → **API Tokens** → **Create Custom Token** で `Account / Workers Scripts: Edit` 権限のトークンを作成（またはテンプレート「Edit Cloudflare Workers」を使用）。
   - GitHub リポジトリ → **Settings** → **Secrets and variables** → **Actions** に以下を登録:
     - Secrets: `CLOUDFLARE_API_TOKEN`, `CLOUDFLARE_ACCOUNT_ID`
5. **`hugo.toml` 更新**: `baseURL = "https://<取得ドメイン>/"` に書き換えて `main` に push。
