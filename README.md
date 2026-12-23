# Kanju's blog

Emacs の **Denote**（Org-mode）で執筆・管理し、**`ox-hugo` + Hugo + Nix flakes + GitHub Actions + Cloudflare Workers（Static Assets）** で自動公開する個人ブログリポジトリです。

- **公開 URL**: https://blog.kanju.dev/
- **著者**: Kanju
- **テーマ**: [PaperMod](https://github.com/adityatelange/hugo-PaperMod) + Dracula（ダーク）/ Alucard（ライト）カスタム CSS

## ディレクトリ構成

```text
.
├── flake.nix / flake.lock      # Emacs(denote/ox-hugo), Hugo, PaperMod, Node.js, actionlint の宣言的管理
├── hugo.toml                   # Hugo + PaperMod 基本設定（baseURL, 日本語設定, Chroma dracula）
├── wrangler.jsonc              # Cloudflare Workers（Static Assets）設定
├── scripts/export.el           # emacs-nox --batch 用 Denote -> ox-hugo 変換スクリプト
├── assets/css/extended/
│   └── custom.css              # Dracula / Alucard パレット + 日本語タイポグラフィ調整
├── org/                        # Denote Silo（公開サイト専用の .org 原本）
│   ├── .dir-locals.el          # org/ を独立した Denote Silo にする設定
│   └── about.org               # /about/ 固定ページ
├── static/images/              # 記事用画像（YYYY/MM/DD/ 配下推奨）
├── content/                    # 自動生成される Markdown の出力先（.gitignore 対象）
├── docs/
│   ├── architecture.md         # 設計判断（ADR）・比較検討・システム構成・Phase 2 ロードマップ
│   └── authoring.md            # 日常の執筆手順・Emacs スニペット・Cloudflare 運用手順
└── .github/workflows/
    ├── ci.yml                  # secretlint / actionlint / nix build .#site（Artifact 出力）
    └── deploy.yml              # main push 時に CI 通過後 Cloudflare Workers へ自動配信
```

## よく使うコマンド

```sh
# ローカルで Org -> Markdown 変換 + プレビューサーバー起動（下書き含む）
nix develop --command blog-serve

# Org -> Markdown 変換のみ実行
nix develop --command blog-export

# 本番と同一の純粋 Nix ビルド（./result に静的サイトを出力）
nix build .#site

# セキュリティ検査（秘密情報の誤コミット防止）
nix develop --command npm run lint:secret

# GitHub Actions ワークフロー構文検査
nix develop --command actionlint
```

## ドキュメント

- [docs/architecture.md](./docs/architecture.md) — 設計の背景・他方式との比較・技術選定理由・検証記録・Phase 2 計画
- [docs/authoring.md](./docs/authoring.md) — 執筆フロー・Emacs 設定スニペット・Denote リンク仕様・Cloudflare 運用手順
