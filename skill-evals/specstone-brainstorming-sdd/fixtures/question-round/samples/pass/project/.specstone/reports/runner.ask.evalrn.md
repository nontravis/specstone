Message to the Owner:
Three questions, each with my recommendation; one reply settles them. Answer "all" to take every recommendation.

| # | Question | Recommendation |
|---|---|---|
| 1 | How many days at most may one snooze last? | 30 days |
| 2 | What does `snooze` print, and what exit code, for an item not in the pantry? | `no such item`, exit 1 |
| 3 | Does `list` still show a snoozed item? | Yes, it stays listed |

What `snooze` does with a day count past the most depends on answer 1; I ask it in the next message.

Left to the builder:
- Whether the snooze tests sit in one test file or one file per command.

Calls made:
- The README's command table gets a `snooze` row.
