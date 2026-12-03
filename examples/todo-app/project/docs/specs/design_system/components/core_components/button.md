---
approved: "2591b445c32e"
lifecycle: beta
feature: today_tasks
---

# Button

## Purpose

Button starts one action on the current screen, such as adding a task or undoing a delete.

## When to use

- Use Button for an action on the current screen, such as "Add", "Show more", or "Undo".
- Use a native link, styled with tokens, to open another screen, such as the All tasks list.
- Use Checkbox, not Button, to toggle an on-or-off state such as done.

## Variants

- **Primary** (`variant: primary`) — accent fill with on-accent text, for the one main action of a form or list. For example, "Add", "Sign up", "Sign in", "Send reset link", or "Set password".
- **Secondary** (`variant: secondary`) — for every other action, such as "Sign out", "Show more", "Undo", or "Cancel".
- **Danger** (`variant: danger`) — danger color, for the delete action of a Task row.

## States

- **Disabled** (`disabled: true`) — the button answers no tap or key.

## Props

| Prop | Type | Notes |
|---|---|---|
| label | text | The visible text and the accessible name, worded per the [writing rules](../../CONTENT.md#writing-rules) |
| variant | choice | primary, secondary, or danger |
| icon | choice | none, plus, or trash; default none; plus shows `icon-plus` and trash shows `icon-trash`, per [Icons](../../ICON.md#icon-set) |
| disabled | boolean | True stops the button from acting |
| onTap | on-tap | Runs the action |

## Examples

| Scenario | Props |
|---|---|
| Add a task | label "Add", variant primary, icon plus, disabled false |
| Load more tasks | label "Show more", variant secondary, icon none, disabled false |
| Delete a task | label "Delete", variant danger, icon trash, disabled false |

## Keyboard

- Enter and Space activate the focused button.

## Accessibility

- Button adds nothing to the [accessibility bar](../../ACCESSIBILITY.md#accessibility-bar); its label is its accessible name.
