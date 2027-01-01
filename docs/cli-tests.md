# tui-du CLI scenarios

Black box CLI checks run by [bbt](https://github.com/LionelDraghi/bbt). Run them from the repository
root with `just bbt`.

## CLI checks

### Scenario: version flag

- When I run `bin/tui_du --version`
- Then the output matches `tui-du [0-9]+\.[0-9]+\.[0-9]+`
- And the exit code is `0`

### Scenario: help text

- When I run `bin/tui_du --help`
- Then the output contains `Usage: tui-du [OPTIONS] [PATH]...`
- And the output contains `-d, --depth`
- And the output contains `-c, --no-colors`
- And the output contains `-b, --no-percent-bars`
- And the output contains `-w, --terminal-width`
- And the exit code is `0`

### Scenario: unknown option

- When I run `bin/tui_du --bogus`
- Then the exit code is `2`
- And the error output contains `unknown option: --bogus`
- And the error output contains `Try 'tui-du --help' for more information.`

### Scenario: missing path

- When I run `bin/tui_du tests/fixtures/missing`
- Then the exit code is `1`
- And the error output contains `No such file or directory`

### Scenario: invalid terminal width

- When I run `bin/tui_du -w 0 tests/fixtures/tree`
- Then the exit code is `2`
- And the error output contains `invalid terminal width: 0`
- And the error output contains `Try 'tui-du --help' for more information.`

### Scenario: fixture tree rendering

- When I run `bin/tui_du -c -s -w 80 tests/fixtures/tree`
- Then the output contains `alpha.txt`
- And the output contains `.hidden`
- And the output contains `beta.bin`
- And the output contains `tree`
- And the output contains `┌`
- And the output contains `█`
- And the output contains `100%`
- And the exit code is `0`

### Scenario: depth limit

- When I run `bin/tui_du -c -s -w 80 -d 1 tests/fixtures/tree`
- Then the output contains `alpha.txt`
- And the output contains `sub`
- And the output does not contain `delta.dat`
- And the output does not contain `gamma.log`
- And the exit code is `0`

### Scenario: no percent bars

- When I run `bin/tui_du -c -s -w 80 -b tests/fixtures/tree`
- Then the output contains `.hidden`
- And the output contains `tree`
- And the output does not contain `%`
- And the exit code is `0`

### Scenario: ignore hidden files

- When I run `bin/tui_du -c -s -w 80 -i tests/fixtures/tree`
- Then the output contains `alpha.txt`
- And the output does not contain `.hidden`
- And the exit code is `0`

### Scenario: custom terminal width

- When I run `bin/tui_du -c -s -w 60 tests/fixtures/tree`
- Then the output contains `tree`
- And the output contains `.hidden`
- And the output contains `100%`
- And the exit code is `0`
