# safari-cli

`safari-cli` is a macOS command-line tool for controlling Safari with AppleScript. It is designed for automation agents that need to open pages, inspect tabs, run JavaScript, and interact with DOM elements from a terminal.

## Requirements

- macOS with Safari installed.
- Automation permission for the terminal running `safari-cli`.
- Safari's **Develop > Allow JavaScript from Apple Events** setting enabled for DOM and `eval` commands.
- Screen Recording permission may be required for screenshots.

## Build

```sh
make build
./bin/safari-cli --help
```

## Global behavior

- Use `--json` for machine-readable output.
- Tab ids are reported by `tabs` and look like `w1t2` for window 1, tab 2.
- State-changing commands require `--tab` so agents do not mutate the wrong page.
- Read-only commands that accept `--tab` may default to Safari's active tab when omitted.

## Commands

```sh
safari-cli status [--json]
safari-cli open --url <url> [--new-tab|--new-window] [--activate] [--json]
safari-cli tabs [--json]
safari-cli active [--json]
safari-cli eval --tab <id> --js <script> [--json]
safari-cli text [--tab <id>] [--selector <css>] [--json]
safari-cli html [--tab <id>] [--selector <css>] [--json]
safari-cli click --tab <id> --selector <css> [--json]
safari-cli type --tab <id> --selector <css> --text <text> [--clear] [--submit] [--json]
safari-cli key --tab <id> --keys <chord> [--json]
safari-cli wait [--tab <id>] (--selector <css>|--url-contains <text>|--title-contains <text>) [--timeout <duration>] [--json]
safari-cli screenshot --output <path> [--tab <id>|--window <index>] [--json]
safari-cli reload --tab <id> [--json]
safari-cli back --tab <id> [--json]
safari-cli forward --tab <id> [--json]
safari-cli close-tab --tab <id> [--json]
```

## Examples

```sh
safari-cli status --json
safari-cli open --url https://example.com --new-tab --json
safari-cli tabs --json
safari-cli text --tab w1t1 --selector h1 --json
safari-cli click --tab w1t1 --selector 'button[type=submit]' --json
safari-cli type --tab w1t1 --selector 'input[name=q]' --text "github copilot" --clear --submit
safari-cli eval --tab w1t1 --js 'document.title' --json
safari-cli wait --tab w1t1 --selector '#results' --timeout 10s --json
safari-cli screenshot --tab w1t1 --output /tmp/safari.png --json
```

## Notes

This tool is not a full Playwright replacement. It does not use a browser protocol, cannot intercept network traffic, and does not provide isolated browser contexts. It controls the real Safari application through Apple Events, JavaScript, and limited System Events keyboard automation.
