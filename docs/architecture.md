# Architecture & Design Decision Record (ADR)

このドキュメントは、本ブログ（https://blog.kanju.dev/）を構築した際の参考事例の精読結果、設計パターンの比較検討、採用した構成とその理由、初期構築の検証記録、および今後の拡張計画をまとめたものです。

---

## 1. 参考にした事例と得られた知見

1. **masukomi「Using Org Mode With Hugo」** (https://weblog.masukomi.org/2024/07/19/using-org-mode-with-hugo/)
   - Hugo 標準の `go-org` は非 Emacs パーサ特有の構文未対応・差異が長期的にストレスになるため非推奨。Emacs 本体のパーサを使う **`ox-hugo`** を推奨。
   - `.org` 原本は Hugo の `content/` 外に分離し、`.dir-locals.el` 等で出力先を紐づける。
   - `summary` 等の非標準フロントマターは `#+hugo_custom_front_matter:` で補い、画像は `#+ATTR_HTML: :alt` + 日付別フォルダ運用が快適。
   - 原本を Org で持っておけば、将来 SSG を乗り換える際にも資産を守れる。

2. **takeokunn 記事 & リポジトリ**
   - 記事: https://www.takeokunn.org/posts/permanent/20231219122351-how_to_manage_blog_by_org_roam/
   - リポジトリ: https://github.com/takeokunn/blog / https://github.com/takeokunn/hugo-take-theme
   - **コンテンツ管理（Org）と公開先（SSG / 外部媒体）の完全分離**という設計思想。
   - CI 上で `emacs --batch` を回して `.org` 原本のみを Git 管理する運用、`secretlint` / `actionlint` によるガード、**Nix flakes** によるローカル・CI の完全再現ビルド。
   - `ox-hugo` 実運用上の注意点（`+0900` 日時オフセットの `:00` 正規化）。
   - 自作テーマでの Dracula（ダーク）/ Alucard（ライト）WCAG AA トークン設計。

---

## 2. システム全体構成

```mermaid
flowchart LR
    A["Emacs + Denote Silo (org/*.org)"] -->|git push| B["GitHub Repository (rainline00/blog)"]
    B -->|PR / workflow_call| C["GitHub Actions: CI"]
    subgraph CI["CI Jobs"]
        C1["secretlint (v14)"]
        C2["actionlint"]
        C3["nix build .#site (emacs-nox + denote + ox-hugo + hugo)"]
    end
    C --> CI
    C3 -->|Artifact: site-dist| D["GitHub Actions: Deploy (wrangler-action v4)"]
    D -->|wrangler deploy| E["Cloudflare Workers (Static Assets: blog)"]
    F["Cloudflare Registrar (kanju.dev -> blog.kanju.dev)"] --> E
```

---

## 3. 主要な設計判断（ADR）

### ADR-01: Org → Web 変換方式に `Emacs (ox-hugo) + Hugo` を採用
- **検討した選択肢**:
  1. **Emacs (`ox-hugo`) + Hugo（採用）**: Org 構文の再現度が最高で、Hugo の高速ビルド・テーマ資産・RSS・タグ機能を活用可能。
  2. Pure Emacs（`org-publish` / `weblorg`）: 外部 SSG 不要だが、テーマ・タグ・RSS・レイアウトを自前実装するコストが高い。
  3. `ox-hugo` + Quartz: デジタルガーデン機能は魅力だが、Hugo 向けフロントマターの互換調整が必要。
  4. Astro / Next.js + `uniorg`（または Hugo 標準 `go-org`）: CI に Emacs 不要だが、Org 構文の互換性に限界がある。

### ADR-02: コンテンツ管理に独立した `Denote Silo`（`org/`）を採用
- **背景**: 個人メモをすでに Emacs Denote で管理しているため、Org-roam へ二重化せず Denote を活かす方針とした。
- **検討した選択肢**:
  1. **公開サイト専用 Denote Silo（採用）**: `org/.dir-locals.el` で `denote-directory` を独立させ、個人用（非公開）ノートと物理的に完全分離。誤公開リスクが構造上ゼロで、Git に `.org` 原本を安全に置ける。SQLite DB 不要なため CI バッチとも相性が良い。
  2. 単一 `denote-directory` + 選択エクスポート: 昇格は楽だが、非公開ノートと混在するため CI で直接 `.org` を扱いにくい。
  3. 単一ディレクトリ（Private Repo）+ CI 抽出: フィルタ設定ミス時の漏洩リスク管理が重い。
- **技術的工夫（`scripts/export.el`）**:
  - バッチ実行時は `.dir-locals.el` が無視されるため、`project-root` と `denote-directory` / `org-hugo-base-dir` を明示束縛。
  - `denote-link-ol-export` に advice を当て、公開記事への `[[denote:ID][ラベル]]` を Hugo の `{{< relref "..." >}}` へ自動変換。下書き（`#+hugo_draft: true`）や未解決リンクは壊れたリンクを出さずプレーンテキストへ安全にフォールバック。
  - `+0900` → `+09:00` の日時オフセット補正フックと、`#+author:` 省略時に OS ユーザー本名が露出しないよう `user-full-name` 既定値（`"Kanju"`）を設定。

### ADR-03: ビルド・CI/CD に `Nix flakes + GitHub Actions` を採用
- **検討した選択肢**:
  1. **Nix flakes + GitHub Actions（採用）**: ローカル環境にすでに Nix が導入済みであり、`flake.lock` により `emacs-nox`（`denote` + `ox-hugo`）・`hugo`・PaperMod テーマ・`nodejs`・`actionlint` を完全固定できる。Git には `.org` 原本のみを管理（Single Source of Truth）。
  2. ローカル変換 + 生成 `.md` コミット: CI は軽量だが、生成物で Git 履歴が汚れ、ファイル名変更時のゴミ残りや変換忘れリスクがある。
  3. GitHub Actions（Nix なし）: 毎回 MELPA/ELPA に依存して脆く、ローカル環境との差異も出やすい。
- **テーマ管理**: Git submodule ではなく `flake.nix` の `flake = false` input として固定し、`--themesDir` で渡すことで Nix sandbox ビルドと完全両立。
- **CI 最適化**:
  - `ci.yml` は `pull_request` / `workflow_call` のみに限定し、`main` push 時の重複 CI 実行を防止。
  - `ci.yml` の `build` ジョブで生成した静的ファイルを Artifact（`site-dist`）として `deploy.yml` へ引き渡し、Nix ビルドの二重実行を排除。
  - FlakeHub 登録を要求する `magic-nix-cache-action` は不採用とし、安定した `DeterminateSystems/nix-installer-action` のみ使用。

### ADR-04: テーマ & デザインに `PaperMod + Dracula / Alucard カスタム CSS` を採用
- 候補 3 テーマ（PaperMod / Hugo Bear Blog / Blowfish）をローカル実機比較し、レイアウト・機能バランスから **PaperMod** を採用。
- モノクロによる味気なさを解消するため、PaperMod 本体を改変せず `assets/css/extended/custom.css` で **Dracula（ダーク）× Alucard（ライト）** トークンと日本語タイポグラフィ調整を適用し、`hugo.toml` のコードハイライトも `style = "dracula"` に統一。

### ADR-05: ドメイン & ホスティングに `Cloudflare Registrar + Cloudflare Workers（Static Assets）` を採用
- `kanju.dev` を Cloudflare Registrar で取得し、`https://blog.kanju.dev/` に配信。
- Cloudflare の現行推奨構成である **Workers（Static Assets）** を採用し、`wrangler.jsonc` で `assets.directory = "./public"`, `not_found_handling = "404-page"`, `html_handling = "auto-trailing-slash"` を定義。
- `wrangler.jsonc` に `routes` を書かないことで、Dashboard 側で設定済みのカスタムドメイン `blog.kanju.dev` を上書きせず維持しつつ、API Token も最小権限（`Account / Workers Scripts: Edit`）で運用。

---

## 4. MVP 構築・検証記録（2026-12-23）

| 検証項目 | 結果 | 確認内容 |
| :--- | :---: | :--- |
| **Nix 純粋ビルド** (`nix build .#site`) | PASS | `emacs-nox 31.1` / `denote 4.2.3` / `ox-hugo` / `hugo 0.172.3` で警告ゼロビルド。Dracula/Alucard CSS バンドルおよび `https://blog.kanju.dev/` の `sitemap.xml` / `index.xml` 反映を確認 |
| **Denote リンク・下書き検証**（`/tmp` 隔離テスト） | PASS | 公開記事間 `denote:` → Hugo `relref` 解決、下書き・未解決リンクのプレーンテキストフォールバック、`+0900` 日時補正、本番ビルドでの下書き除外を確認 |
| **Secretlint (v14.1.0)** | PASS | リポジトリ正常通過 + 合成 GitHub トークンに対する `[GITHUB_TOKEN]` 実検知を確認 |
| **Actionlint** | PASS | `ci.yml` / `deploy.yml` 構文エラー・警告ゼロ |
| **GitHub Actions 自動デプロイ** (Run `#51288429805`) | PASS | `ci / Nix Build Site`, `ci / Actionlint`, `ci / Secretlint`, `Deploy to Cloudflare Workers` 全 4 ジョブ成功 |
| **本番疎通確認** (`https://blog.kanju.dev/`) | PASS | `/` (`200`), `/about/` (`200`), `/index.xml` (`200`), `/sitemap.xml` (`200`), 存在しないパスでカスタム `404.html` (`404`) を確認 |

---

## 5. 今後の拡張ロードマップ（Phase 2 以降）

MVP の基盤（`org/` 原本分離 + Nix flakes + CI/CD）はそのまま維持しつつ、必要に応じて段階的に追加できる項目：

1. **デザインの微調整**: `assets/css/extended/custom.css` の余白・見出し・タグ配色・プロフィール表示の調整、ファビコン追加
2. **文章校正（`textlint`）**: `textlint-plugin-org` + 日本語プリセット + `prh` を `flake.nix` の `devShell` と `ci.yml` に追加
3. **Denote バックリンク自動挿入**: `scripts/export.el` にエクスポート前フックを追加し、記事末尾へ相互参照一覧を自動出力
4. **OGP 画像自動生成**: ビルドパイプラインに記事ごとの OGP 生成ステップを追加
5. **マルチ公開・テーマ自作**: Zenn 等への `ox-zenn` 出力追加、または独自 Hugo テーマへの差し替え
