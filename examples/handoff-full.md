# Hand-off (invented example: a small online bookshop adds a search page)

## Stage
build, search page for the bookshop

## Model and effort
Sonnet, medium effort. Source: the project's CLAUDE.md, which sets medium for build work.

## Read first
- docs/search-plan.md: the agreed plan and the order of steps
- src/search/index.js: the part that is already built

## Task and real size
Finish the search page. 3 of 5 steps are done: the index, the query and the results list. Left: the empty state and the keyboard shortcut. 2 files to change.

## Why it matters
"People leave when they cannot find a book they know we have." A slow or noisy search makes that worse.

## Decisions so far
- Search titles and authors only, not descriptions. Reason: descriptions gave wrong hits.
- Show 10 results, then a "show more" button. Reason: long lists were hard to use on a phone.

## Examples the user gave
- "Typing 'sea' should find 'The Sea, The Sea', not every book with a beach in it." Shows that a match in the title comes first.

## Standing asks
- "Run the tests before you say it is done." Lives in CLAUDE.md.
- "Keep the page usable without a mouse." Not saved yet.

## Open checks
- Search speed on the full catalogue: not checked. Notes in docs/search-plan.md, step 4.
- The results list: tests pass [executed].

## Repo state
Branch search-page, upstream origin/search-page, ahead 2. Uncommitted: src/search/index.js, src/search/results.js.

## Work in flight elsewhere
none

## Rule conflicts
none known after checking the project rules

## Known traps
- The test catalogue holds 40 books, so a slow query looks fast there.

## Done looks like
Typing a known title shows it first, an unknown word shows the empty state, the shortcut opens the search box, and all tests pass.

## Constraints
Do not touch the checkout pages. Ask before adding a package.

## Subagent plan
none: two small files, and the next step needs the details here
