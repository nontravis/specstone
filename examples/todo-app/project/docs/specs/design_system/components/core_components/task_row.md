---
approved: "15f7969724a6"
lifecycle: beta
feature: today_tasks
---

# Task row

## Purpose

Task row shows one task in a list, with its done state, title, due date label, and delete action.

## When to use

- Use Task row for each task on the Today list and the All tasks list.
- Use no Task row for content other than a task.

## Anatomy

- **Checkbox** — the task's done state, per [Checkbox](checkbox.md).
- **Title** — the task's title.
- **Due date label** — the label the list gives the task's due date.
- **Delete button** — a danger [Button](button.md) that deletes the task.

## States

- **Editing** (`state: editing`) — the title is an editable field, with the due date control beside it.
- **Deleted** (`state: deleted`) — the row shows "Task deleted" and an "Undo" Button in place of the task.
- **Done** (`done: true`) — the title shows struck through, in muted text, and the due date label never reads "Overdue".
- **Overdue** (`overdue: true`) — the due date label shows "Overdue" in the danger color.

## Props

| Prop | Type | Notes |
|---|---|---|
| title | text | The task's title |
| dueLabel | text | The due date label; empty for a task with no due date |
| overdue | boolean | True for an overdue task |
| done | boolean | True for a done task |
| state | choice | default, editing, or deleted |
| onToggleDone | on-tap | Runs when the Checkbox toggles |
| onEdit | on-tap | Runs when the User activates the title |
| onSave | on-tap | Runs on Enter in the editing state, carrying the edited title and due date |
| onCancel | on-tap | Runs on Escape in the editing state, leaving the task unchanged |
| onDelete | on-tap | Runs when the delete Button is picked |
| onUndo | on-tap | Runs when "Undo" is picked |

## Examples

| Scenario | Props |
|---|---|
| Task due today | title "Buy milk", dueLabel "Today", overdue false, done false, state default |
| Overdue task | title "Pay rent", dueLabel "Overdue · 10 Jan", overdue true, done false, state default |
| Done task | title "Buy milk", dueLabel "Today", overdue false, done true, state default |
| Task being edited | title "Buy milk", dueLabel "Today", overdue false, done false, state editing |
| Task just deleted | title "Buy milk", dueLabel "Today", overdue false, done false, state deleted |

## Keyboard

- In the editing state, Enter saves and Escape cancels, per [Inline task edit](../../../../prds/features/f02_today_tasks/us05_edit_task/fr01_inline_edit.md).
- Its Checkbox and Buttons take their own keys.

## Accessibility

- An overdue row carries the word "Overdue", so color never carries the meaning alone.
- A done row pairs the struck-through title with a checked Checkbox, so color never carries the meaning alone.
- Every other rule is the library's [accessibility bar](../../ACCESSIBILITY.md#accessibility-bar).
