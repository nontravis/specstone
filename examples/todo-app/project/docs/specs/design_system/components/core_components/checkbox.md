---
approved: "16128e1a61d1"
lifecycle: beta
feature: today_tasks
---

# Checkbox

## Purpose

Checkbox shows and toggles one on-or-off state, such as a task's done state.

## When to use

- Use Checkbox for a task's done state, inside Task row.
- Use Button, not Checkbox, to start an action.

## States

- **Checked** (`checked: true`) — the box fills with the accent color and shows a check mark.
- **Disabled** (`disabled: true`) — the box answers no tap or key.

## Props

| Prop | Type | Notes |
|---|---|---|
| checked | boolean | True when the state is on, such as a done task |
| label | text | The accessible name; it may be visually hidden |
| disabled | boolean | True stops the box from toggling |
| onChange | on-tap | Runs when the box toggles |

## Examples

| Scenario | Props |
|---|---|
| Not-done task | checked false, label "Buy milk", disabled false |
| Done task | checked true, label "Buy milk", disabled false |

## Keyboard

- Space toggles the focused box.

## Accessibility

- The label stays the accessible name even when it is visually hidden.
- Every other rule is the library's [accessibility bar](../../ACCESSIBILITY.md#accessibility-bar).
