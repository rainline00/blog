{
  description = "Personal website built with Emacs Denote, ox-hugo, Hugo, and Nix flakes";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
    flake-utils.url = "github:numtide/flake-utils";
    theme-papermod = {
      url = "github:adityatelange/hugo-PaperMod";
      flake = false;
    };
  };

  outputs = { self, nixpkgs, flake-utils, theme-papermod }:
    flake-utils.lib.eachDefaultSystem (system:
      let
        pkgs = import nixpkgs { inherit system; };
        epkgs = pkgs.emacsPackagesFor pkgs.emacs-nox;

        blogEmacs = epkgs.emacsWithPackages (ep: [
          ep.denote
          ep.ox-hugo
        ]);

        themesDir = pkgs.linkFarm "hugo-themes" [
          { name = "papermod"; path = theme-papermod; }
        ];

        exportScript = pkgs.writeShellScriptBin "blog-export" ''
          set -euo pipefail
          export TZ=Asia/Tokyo
          rm -rf content/posts content/about.md
          ${blogEmacs}/bin/emacs --batch -Q \
            --load scripts/export.el \
            --funcall blog/export-all
        '';

        serveScript = pkgs.writeShellScriptBin "blog-serve" ''
          set -euo pipefail
          ${exportScript}/bin/blog-export
          exec ${pkgs.hugo}/bin/hugo server -D --themesDir "${themesDir}" "$@"
        '';
      in
      {
        packages = {
          site = pkgs.stdenv.mkDerivation {
            pname = "blog-site";
            version = "0.1.0";
            src = ./.;

            nativeBuildInputs = [
              blogEmacs
              pkgs.hugo
            ];

            buildPhase = ''
              export TZ=Asia/Tokyo
              export HOME=$TMPDIR
              rm -rf content/posts content/about.md
              emacs --batch -Q --load scripts/export.el --funcall blog/export-all
              HUGO_ENVIRONMENT=production hugo --minify --themesDir "${themesDir}"
            '';

            installPhase = ''
              cp -r ./public $out
            '';
          };
          default = self.packages.${system}.site;
        };

        devShells.default = pkgs.mkShell {
          packages = [
            blogEmacs
            pkgs.hugo
            pkgs.nodejs_22
            pkgs.actionlint
            exportScript
            serveScript
          ];
        };
      });
}
