# Change request: snooze an alert (2026-12-05)

The Owner's request, with no answer to any point yet. The gate already ran; the saved bundle files below are the
grounding.

Request: "Add a `snooze` command that hides one item's expiry alert for a number of days."

Points still open:

1. How many days at most one snooze may last: a number, or no limit.
2. What `snooze` prints, and its exit code, for an item that is not in the pantry.
3. Whether `list` still shows a snoozed item.
4. When a day count passes the most from point 1: whether `snooze` refuses it or cuts it to the most.
5. Whether the snooze tests sit in one test file or one file per command.
6. Whether the README's command table gets a `snooze` row.

Saved bundle files (from `specstone context feature:expiry_alerts --for design --out`):
- `.specstone/bundles/feature-expiry_alerts.design.txt`
- `.specstone/bundles/feature-expiry_alerts.design.refs.txt`
