# safari-cli

`safari-cli` is a macOS command-line tool for controlling Safari with AppleScript. It is designed for automation agents that need to open pages, inspect tabs, extract structured page state, and interact with web pages without writing fragile JavaScript.

## Requirements

- macOS with Safari installed.
- Automation permission for the terminal running `safari-cli`.
- Safari's **Develop > Allow JavaScript from Apple Events** setting enabled for DOM, snapshot, extract, wait, and `eval` commands.
- Screen Recording permission may be required for screenshots.

## Build

```sh
make build
./bin/safari-cli --help
```

## Agent workflow

Prefer handles and extraction helpers over raw selectors:

```sh
./bin/safari-cli open --url https://example.com --new-tab --activate --json
./bin/safari-cli tabs --json
./bin/safari-cli wait-loaded --tab w1t1 --json
./bin/safari-cli snapshot --tab w1t1 --type interactive --json
./bin/safari-cli click --tab w1t1 --element e3 --json
./bin/safari-cli type --tab w1t1 --element e7 --text "hello" --clear --submit --json
```

For result pages, use `extract`:

```sh
./bin/safari-cli extract --tab w1t1 --type cards --json
./bin/safari-cli extract --tab w1t1 --type prices --json
./bin/safari-cli open-link --tab w1t1 --text "Columbus Inn" --match exact --json
```

## Output conventions

- Use `--json` for compact machine-readable output.
- Add `--pretty` for human-readable JSON.
- Tab ids come from `tabs` and look like `w1t2`. They are positional, so agent workflows should prefer `open --new-window`, keep the returned tab id, and use `focus --tab <id>` after user focus changes.
- Page commands accept `--expect-url-contains` and `--expect-title-contains` to fail safely before acting on a tab that no longer matches the expected page.
- Element handles come from `snapshot`, `extract`, or `find-text` and look like `e17`.
- State-changing commands require `--tab`.
- `snapshot` stores namespaced page metadata so handles can be reused until the page changes or reloads.
- If text matching is ambiguous, retry with `--index <n>` using the candidate list.

## Commands

```sh
safari-cli status [--json] [--pretty]
safari-cli open --url <url> [--new-tab|--new-window] [--activate] [--json] [--pretty]
safari-cli tabs [--json] [--pretty]
safari-cli active [--json] [--pretty]
safari-cli focus --tab <id> [--expect-url-contains <text>] [--expect-title-contains <text>] [--json] [--pretty]
safari-cli eval --tab <id> --js <script> [--json]

safari-cli snapshot --tab <id> [--type all|interactive|links|forms|cards|prices|headings] [--max-elements <n>] [--max-text <n>] [--json] [--pretty]
safari-cli extract --tab <id> --type links|forms|cards|controls|customizations|cart|prices|tables [--max-items <n>] [--max-text <n>] [--json] [--pretty]

safari-cli find-text --tab <id> --text <text> [--match exact|contains|prefix|regex] [--links-only] [--json] [--pretty]
safari-cli click-text --tab <id> --text <text> [--match exact|contains|prefix|regex] [--index <n>] [--json] [--pretty]
safari-cli open-link --tab <id> (--text <text>|--element <handle>) [--match exact|contains|prefix|regex] [--index <n>] [--json] [--pretty]

safari-cli text [--tab <id>] [--selector <css>|--element <handle>] [--json] [--pretty]
safari-cli html [--tab <id>] [--selector <css>|--element <handle>] [--json] [--pretty]
safari-cli click --tab <id> (--selector <css>|--element <handle>) [--json] [--pretty]
safari-cli type --tab <id> (--selector <css>|--element <handle>) --text <text> [--clear] [--submit] [--json] [--pretty]
safari-cli key --tab <id> --keys <chord> [--json] [--pretty]

safari-cli wait [--tab <id>] (--selector <css>|--element <handle>|--url-contains <text>|--title-contains <text>|--text <text>|--loaded|--since-snapshot <id>|--network-idle <duration>) [--timeout <duration>] [--json] [--pretty]
safari-cli wait-loaded --tab <id> [--timeout <duration>] [--json] [--pretty]
safari-cli wait-text --tab <id> --text <text> [--timeout <duration>] [--json] [--pretty]
safari-cli wait-results-changed --tab <id> --since-snapshot <id> [--timeout <duration>] [--json] [--pretty]
safari-cli wait-network-idle --tab <id> [--idle <duration>] [--timeout <duration>] [--json] [--pretty]
safari-cli wait-dom-changed --tab <id> --since-signature <text> [--timeout <duration>] [--json] [--pretty]
safari-cli wait-modal-open --tab <id> [--timeout <duration>] [--json] [--pretty]
safari-cli wait-modal-closed --tab <id> [--timeout <duration>] [--json] [--pretty]
safari-cli wait-cart-count-changed --tab <id> --from <text> [--timeout <duration>] [--json] [--pretty]

safari-cli screenshot --output <path> [--tab <id>|--window <index>] [--json] [--pretty]
safari-cli reload --tab <id> [--json] [--pretty]
safari-cli back --tab <id> [--json] [--pretty]
safari-cli forward --tab <id> [--json] [--pretty]
safari-cli close-tab --tab <id> [--json] [--pretty]
```

## Snapshot and handles

`snapshot` returns a compact page observation with page metadata, visible elements, handles, roles, text, links, form hints, warnings, and next-action hints. Snapshot and extraction responses enforce a response-size budget; when dense pages exceed it, JSON output includes `omittedCount`, `responseBudgetChars`, and a warning so agents can narrow with `--type`, `find-text`, or `text`.

```sh
./bin/safari-cli snapshot --tab w1t1 --type interactive --json --pretty
```

Use handles for follow-up actions:

```sh
./bin/safari-cli text --tab w1t1 --element e12 --json
./bin/safari-cli click --tab w1t1 --element e12 --json
```

If a handle becomes stale after navigation or a page re-render, run `snapshot` again and use the fresh handle.

## Extraction helpers

`extract` provides site-agnostic summaries for common page structures:

- `links`: visible links with text, href, handles, and action hints.
- `forms`: visible forms and fields, labels, placeholders, required state, and input handles.
- `cards`: repeated result/listing-like containers with titles, text snippets, links, prices, ratings, and handles.
- `controls`: visible controls with labels, groups, input types, checked state, and action hints.
- `customizations`: modal-scoped choice groups for product options and order modifiers. Automatically scrolls through virtualized/lazy-rendered modals so a single call returns every group and option. Every group is always represented (selected options are never dropped under the response budget); each group reports `selectionState`, `optional`, `selected`, and per-option `state` ("selected"/"not_selected"). An optional add-on left `not_selected` means it is absent.
- `cart`: generic cart/bag/order-summary regions with item text, controls, action roles, and dangerous-action flags.
- `prices`: currency-looking snippets with nearby context.
- `tables`: visible table rows with header-derived keys.

Example:

```sh
./bin/safari-cli extract --tab w1t1 --type cards --max-items 40 --json
```

## Text actions

Use text actions when an agent can identify visible text but not a selector:

```sh
./bin/safari-cli find-text --tab w1t1 --text "Search" --match exact --json
./bin/safari-cli click-text --tab w1t1 --text "Search" --match exact --json
./bin/safari-cli open-link --tab w1t1 --text "Columbus Inn" --match exact --json
```

Matching modes:

- `exact` is the default and safest.
- `contains` is useful for long visible labels.
- `prefix` matches the start of visible text.
- `regex` supports case-insensitive JavaScript regular expressions.

Ambiguous matches return candidate handles; retry with `--index`.

## Wait helpers

Avoid arbitrary sleeps:

```sh
./bin/safari-cli wait-loaded --tab w1t1 --timeout 15s --json
./bin/safari-cli wait-text --tab w1t1 --text "Results" --timeout 15s --json
./bin/safari-cli wait-results-changed --tab w1t1 --since-snapshot sabc123 --timeout 15s --json
./bin/safari-cli wait-network-idle --tab w1t1 --idle 750ms --timeout 15s --json
```

`wait-network-idle` is best-effort because Safari AppleScript does not expose browser-protocol network events.

## Notes

This tool is not a full Playwright replacement. It does not use a browser protocol, cannot intercept network traffic, and does not provide isolated browser contexts. It controls the real Safari application through Apple Events, JavaScript, and limited System Events keyboard automation.
