# Ada development tasks for tui-du (Alire + GPRbuild).

# Build release binary bin/tui_du.
build:
    alr build --release

# Build the validation profile (GNAT style checks, warnings clean).
validate:
    alr build --validation

# Headless AUnit tests plus the pty integration harness.
test:
    alr test

# Run against the given arguments.
run *args:
    alr run -- {{args}}

# Run dust 1.2.7 vs bin/tui_du across the comparison matrix.
compare:
    python3 tools/compare_dust.py --tui-du bin/tui_du

# Remove build artifacts.
clean:
    alr clean
    alr -C tests clean
    alr -C tests/interactive clean

# Prove the Du_Calc SPARK core (x86_64-linux / plex; CI runs it).
prove:
    nix shell nixpkgs#gnat15Packages.gnatprove nixpkgs#gnat15Packages.gnat nixpkgs#gnat15Packages.gprbuild nixpkgs#z3 nixpkgs#cvc5 -c gnatprove -P prove.gpr --level=2

# Build the Nix flake package (tui_du plus tui-du and tdu aliases).
nix-build:
    nix build . --print-out-paths

# Build deb, rpm, Slackware tgz and tarball from the built binary.
packages version arch="amd64":
    #!/bin/sh
    set -eu
    for fmt in deb rpm slackware tarball; do
        sh packaging/package.sh "{{version}}" "{{arch}}" "$fmt"
    done

# Lint and format-check Markdown (rumdl + prettier, same as nixos-config).
lint-md:
    nix shell nixpkgs#prettier nixpkgs#rumdl -c sh -c 'prettier --check "**/*.md" && rumdl check .'

# Auto-fix Markdown formatting and lint issues.
fmt-md:
    nix shell nixpkgs#prettier nixpkgs#rumdl -c sh -c 'prettier --write "**/*.md" && rumdl check -f .'
