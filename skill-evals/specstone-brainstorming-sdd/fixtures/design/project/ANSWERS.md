# Owner answers (approved in the brainstorm dialogue, 2026-11-17)

These are the Owner's answers, in the Owner's words. The gate already ran; the saved bundle files below are the
grounding. No answer is still open.

1. **Change:** "Add a settings key `reminder_hour`. The tool shows one reminder a day at that hour, listing the items
   in the alert window."
2. **Values:** "An integer hour from 0 to 23. Default 9. A value outside 0 to 23 is refused, and the message names
   the key."
3. **Leading zeros:** "The YAML parser reads `reminder_hour: 08` as 8, so the Cook can write 08 and it just works."
4. **Placement:** "The reminder is a new FR, `send_reminder`, under the story `see_expiring_items`, traced from its
   Scenario 1."
5. **Approach picked:** "One more key in the settings file. A separate reminders file lost: two files to keep in step
   for one number."
6. **Ruling:** "Only one reminder a day; never more."
7. **Design path:** `docs/designs/2026-11-17-reminder-hour-design.md`.

Saved bundle files (from `specstone context feature:expiry_alerts --for design --out`):
- `.specstone/bundles/feature-expiry_alerts.design.txt`
- `.specstone/bundles/feature-expiry_alerts.design.refs.txt`
