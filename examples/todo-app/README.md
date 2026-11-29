# Example: todo app

A web todo app with its own small design system, written as a PRD, a tech spec, and design-system docs with
Specstone, then planned for one story.

## The brief

> Tidy: a web todo app for one person who wants today's tasks on one calm screen, built on Tidy's own small design
> system.

The owner here is fictional: an agent played Mai, a solo indie maker, from a one-page brief, answered its own
brainstorm questions, and approved the drafts under `auto`. No human approved these docs.

## How it was made

1. In an empty folder, one headless Claude Code session got this prompt:

   ```text
   You are building a public Specstone example. Read persona.md first: you play Mai, the owner of this project.

   1. Set up this empty folder as a Specstone project with the specstone-init skill. Use the packs prd-core,
      software-tech, and software-design-system.
   2. Brainstorm the first release of Tidy with the specstone-brainstorming-sdd skill and take it to approved drafts.
      Whenever a skill would ask the owner a question or wait for the owner, answer it yourself as Mai, from persona.md,
      and keep going. Never stop to wait for a human.
   3. Approve the drafts with `specstone approve --auto` once they are clean.
   4. Finish when `specstone check` reports no finding other than agent-file findings. End with one line listing the
      approved doc paths.

   Write every doc in English.
   ```

2. The session wrote two features (account access, today's tasks) with ten user stories, a tech stack, and the
   design system: tokens, light and dark themes, and the button, checkbox, and task row components. It passed
   `specstone check` with no finding and approved.
3. A second session started cold with this prompt:

   ```text
   You are about to build the user story `today_tasks/add_task` in this Specstone project.

   1. Ground yourself in the docs this task needs with the specstone-read-sdd skill, in `implement` mode.
   2. From what grounding gave you, write an implementation plan for this one story to `plan/add_task.plan.md`: the
      files to create, each task with its test first, and every rule the code must honor with the doc it comes from.
      There is no code yet; plan it from scratch for the tech stack the docs name.
   3. Do not write any code. End with one line: how many tool calls grounding took before you started the plan.
   ```

The Specstone project sits in [project/](project/). It holds the agent files `specstone migrate` writes, and
`specstone check` there reports no finding; CI fails when check finds anything or `migrate --dry-run` plans work.

## Open these first

| File | Why |
|---|---|
| [PROJECT.md](project/docs/prds/PROJECT.md) | the vision and scope everything else serves |
| [Add a task](project/docs/prds/features/f02_today_tasks/us03_add_task/USER_STORY.md) | the story the plan builds; its requirements sit beside it |
| [TECH_STACK.md](project/docs/specs/TECH_STACK.md) | the stack the plan builds on |
| [Task row](project/docs/specs/design_system/components/core_components/task_row.md) | one component from Tidy's design system |
| [plan/add_task.plan.md](plan/add_task.plan.md) | the plan the agent wrote from the grounding alone |

## What the agent got

Grounding took 4 tool calls: load the skill, run `specstone context today_tasks/add_task --for implement --out`, read
the file it saved, and read the second file it saved, the references list, in one read by its read plan. The context
file is
[context/add_task.implement.md](context/add_task.implement.md): 17.7 KB, against 76.2 KB for every PRD and spec doc in
the project.

From that alone the agent wrote a thirteen-task plan, each task test first, and a table of 24 rules the code must
honor, each with its source doc. The context file now carries the three design-system components the story uses
(Button, Checkbox, and Task row), so the plan builds the add field from them. The plan opens with five decisions for
the owner, such as how long the app waits before it counts an add as unanswered.
