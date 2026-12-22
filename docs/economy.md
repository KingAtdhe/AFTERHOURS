# Credits and boutique ledger

This standalone server module runs with Python 3.11+ and SQLite 3.37+. The online server (main.py) sells the game catalogue through it and grants one bonus a day; the boutique and creator functions below are not reachable from the network. No real money is accepted.

Run `python -m unittest -v server.test_economy` from the repository root. Tests use temporary databases. Each worker opens its own `Economy(path)` connection to a dedicated local SQLite file and calls `close()` on shutdown. Keep the database and its WAL files outside the project and out of version control.

## Account and purchase flow

1. A trusted identity service calls `open_account(uid)` once per eligible account. Reopening preserves the original 500 Credit grant. Guests are not unique humans; the server limits new guests per address, and online Credits themselves cannot be passed between accounts. Items can, as gifts (below).
2. `catalog()` returns fixed store goods and approved designs. The buyer submits a product ID and a unique request ID. The service derives the buyer from its authenticated session. The service must never forward an arbitrary client account ID.
3. `buy(uid, sku, request_id)` locks writes before checking funds. The receipt persists the debit, seller share and entitlement together. Repeat the same ID and product after disconnect to retrieve the original receipt. Changing products requires a new ID. Every product is permanently owned once. Filter internal IDs from receipts before exposing them externally.
4. `balance(uid)`, `history(uid)`, and `inventory(uid)` derive private account state from grants and receipts. Handle ValueError as a rejected operation. On transient database errors, retry with the same request ID.

## Gifts

`gift(giver, receiver, sku, request_id, day, …)` pays and hands over in one write. Only Credits from daily bonuses can pay for a gift, never the 500 to start, so a new guest account has nothing to pass on. The server allows three gifts given and three received per UTC day, between mutual friends only, of items the friend does not own. A repeated request ID changes nothing. Gifts cannot be sold or returned. What remains possible: a person with a second account that collects its bonus every day can send its items to the first, one bonus' worth a day.

## Creator flow

A boutique permit costs 250 Credits. The transaction creates one named storefront owned by the purchaser. Owners can `rename(uid, title)` and `submit(uid, title, style, swatch, price)`. Only four built-in styles and four swatches are accepted. Titles use restricted text. Each owner can submit a combination once. No files, URLs, resources or scripts are ingested. A privileged operator inspects pending rows in the designs table and calls `review(design_id, approved)` after checking the title and design. Decisions are final in this prototype.

A design costs 5–500 Credits. A creator earns 80% rounded down to whole Credits. The remainder leaves circulation as commission. A 103 Credit sale pays 82 and retires 21. System purchases retire the full price. Sales are the only source of boutique income. `revenue(uid)` reports sale count, gross, commission and net.

## Release gates

Before opening the creator flow to players, implement protected reviewer roles, identity checks, limits on new accounts and purchases, abuse monitoring, user-visible fees, title moderation for renamed shops, takedowns, reversals, entitlement checks during equipment changes, backups and recovery tests. Premium currency, payment verification and payouts are outside this module.
