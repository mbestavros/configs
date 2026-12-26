---
name: planning-workflow
description: Layout and rules for a project's planning/ directory of Markdown plans, designs, proposals, reviews, and decisions. Use when you set up planning/ in a project, write or change a planning document, start work that a planning document describes, or delegate a planned step to another agent.
---

# Planning workflow

The shared layout and rules for the `planning/` directory of a project. A
project's own `planning/README.md` lists its documents and only the rules
that differ from this file.

Templates are in `templates/` next to this file.

## Principles

1. **Two kinds of document.** *State* documents describe the system as it
   is now; edit them in place. *Change* documents (proposals, reviews)
   describe one unit of work; they have a status and they finish.
2. **One home for each fact.** Link to it; do not copy it.
3. **Read only what you need.** Each document starts with `Read when:`.
   The README routes an agent to the one document for its area. Finished
   documents go to `archive/`, which agents do not read by default.
4. **Mark approves designs; agents build them.** An agent never starts
   work that Mark has not accepted.
5. **Documents change in the same commit as the code.** Git keeps history,
   so do not add "Revised" or "As built" sections.

## Layout

```
planning/
  README.md        Index: each document with "Read when"; open proposals
  overview.md      Purpose, goals, non-goals, constraints
  architecture.md  As built: modules, data stores and owners, jobs, commands
  backlog.md       Open work in order, and what waits for Mark
  later.md         Tasks that wait for a date or an event, with a check
  decisions.md     Decisions in force, by topic; the Not planned table
  design/          One document for each subsystem, as built
  proposals/       NNNN-slug.md: one change each, with a status
  research/        Investigations, test results, sources
  reviews/         YYYY-MM-DD-topic.md: findings with IDs and a status table
  archive/         Finished documents. Do not read by default.
```

### Size of a project

Start small. Add a file or folder when its first document exists. Do not
create empty files or folders.

| Size | Start with | Add when |
|---|---|---|
| Small (one script, a config repo) | `README.md`, `backlog.md`, `decisions.md`, `proposals/` | The repo README cannot describe the structure: add `architecture.md`. |
| Large (an app with data, jobs, or subsystems) | All core files | A subsystem has more than one proposal: add its `design/` document. |

## Header of each document

Each document starts with a title and one status line:

```
# <Title>

Status: <status>. Read when: <the task or the question that needs it>.
```

| Document | Status values |
|---|---|
| State documents (`overview`, `architecture`, `design/*`) | `current`, `built`, `partly built` |
| Proposals | `draft`, `proposed`, `accepted`, `in-progress`, `done`, `deferred`, `dropped` |
| Reviews | `open`, `closed` |
| Research | `current`, `tabled`, `replaced by <link>` |

Write in Simplified Technical English. Use tables and short lists. Keep a
document under about 400 lines; split a large document by area.

## Core documents

### README.md

Template: `templates/planning-readme.md`.

- One row for each current document: a link and "Read when".
- A Proposals table with the open proposals only: ID, title, status.
- One row for `archive/`. Do not list archived files.
- A "Related projects" section if another project reads or writes the same
  data.
- Local rules only. The shared rules are in this skill.

### backlog.md

Three sections, in this order:

1. **Needs Mark.** Each item is a decision, an approval, or a test that
   only Mark can do. Link to the open question (for example
   `proposals/0004-export.md#open-questions`, Q2).
2. **Ready.** Open work in order. Each item is one to three lines and links
   to a proposal step, a review finding, or a design section.
3. **Blocked.** Each item says what it waits for.

Do not keep history in the backlog. Remove an item in the commit that
finishes it. Small items that have no proposal get an ID `B<n>`. Do not
reuse IDs.

### later.md

A task that waits for a date or an event. This includes data, code, or a
branch that you keep "for now".

| ID | Earliest date or event | Task | Check first |
|---|---|---|---|

- IDs are `L<n>`. Do not reuse them.
- The date is the earliest day, not an order. Do a task only when Mark asks.
- Run the check first. If it fails, stop and tell Mark.
- Remove the row in the commit that does the task.

### decisions.md

- Decisions in force, by topic. Each starts with its date. Add "(Mark)"
  when Mark made it, and a link to the reasons.
- When a decision changes, edit the entry and its date. Do not add a
  second entry.
- End with a **Not planned** table: idea, reason, date. Do not propose an
  idea from this table again unless the reason no longer applies.
- Open questions do not go here. They go in the proposal or review that
  needs the answer, with a link from "Needs Mark" in the backlog.

### architecture.md

The modules or packages, the data stores and the module that owns each,
the jobs, the commands, and the ports. Update it in the same commit as a
change to any of these.

## Proposals

A proposal is one change: a feature, a redesign, or a migration. File:
`proposals/NNNN-short-slug.md`, from `templates/proposal.md`. Use the next
unused number, also counting the archive. Do not reuse numbers. Refer to a
proposal as `0007`, and to a step as `0007 step 3`.

### Lifecycle

| Status | Meaning | Who sets it |
|---|---|---|
| `draft` | Being written. Questions are open. | The author |
| `proposed` | Ready for Mark's review. | The author |
| `accepted` | Mark agrees to the design. Work can start. | Mark, or an agent on Mark's direct words |
| `in-progress` | Work started. The Plan shows what is done. | The agent that starts |
| `done` | All accepted phases are built. | The agent that finishes |
| `deferred` | Good idea; not now. The status line says when to look again. | Mark |
| `dropped` | Will not happen. Decisions says why. Add it to Not planned. | Mark |

A proposal with phases can have a status for each phase. Put it in the
phase heading, for example `### Phase 2: search (accepted)`. Work only on
accepted phases.

When Mark answers a question, write the answer under Decisions with the
question number, and remove the question.

## Reviews

A review checks code, design, or operations against goals. File:
`reviews/YYYY-MM-DD-topic.md`, from `templates/review.md`.

- Give the scope and the commit that you reviewed.
- Label each piece of evidence: **Tested** (reproduced), **Measured** (live
  data or logs, read only), or **Read** (found by reading only).
- Give each finding an ID with a letter prefix that no other review of the
  project uses (`W1`, `W2`). List the prefix in the README.
- Severity: **High** can lose data, stop a main function, or break a
  safety rule. **Medium** gives a wrong result in a likely case. **Low** is
  small or rare.
- Give a proposed order of the fixes. Mark chooses; then put the chosen
  items in the backlog.
- Update the status table in the commit that fixes or closes a finding.

## Research

An investigation that gives the reasons for a design: an API, a library, a
limit, a test.

- Mark each claim that is not tested as "not tested".
- Give the source and the date of each external fact.
- Record test results with the date, the command, and the result.

## Archive

`archive/` keeps finished documents for their history and reasons. It must
not cost context in normal work.

### Move a document to the archive

| Document | When |
|---|---|
| Proposal | Status `done` or `dropped` |
| Review | Status `closed` |
| Research | Status `replaced by`, or the design that it supported is archived |

In the commit that finishes the work:

1. Merge the lasting facts into the `design/` document of the area and into
   `architecture.md`.
2. Move lasting decisions to `decisions.md`.
3. Set the final status. Put this line at the top of the file, above the
   title:

   ```
   > Archived YYYY-MM-DD. Not current. Current design: [design/<area>.md](../../design/<area>.md).
   ```

4. Move the file to the same subfolder under `archive/`, for example
   `archive/proposals/0007-search.md`.
5. Remove it from the README tables.
6. In current documents, link to it only from a `History:` line.

### Keep the archive out of context

- Do not open, list, or search `archive/` unless the task needs history or
  the reason for a decision.
- Exclude it when you search `planning/`, for example
  `grep -r --exclude-dir=archive` or `rg -g '!archive'`.
- Do not follow `History:` links unless the task needs them.
- If you open an archived file, trust current documents over it.

## Agent procedures

### Start a session

1. Read the project's `CLAUDE.md` or `AGENTS.md`.
2. Read `planning/README.md`.
3. Read `architecture.md` and `backlog.md`.
4. Read only the documents whose "Read when" matches your task.

### Choose work

- Work only on an item in "Ready", or on a step of an accepted phase.
- If Mark asks for work that has no item, do it. If it is larger than one
  commit or changes a design, write a proposal first and stop.
- Do not start a `draft` or `proposed` proposal.

### Do a step

1. If the proposal is `accepted`, set it to `in-progress`.
2. Follow the Design section. If the work must differ from the design,
   stop and ask Mark. Do not change the design to match the code.
3. In the same commit as the code:
   - Check off the step.
   - Update the state documents that the step names.
   - Update `architecture.md` for a change to a module, store, job, or
     command.
   - Remove the backlog item.
   - Record new decisions.
   - If the proposal is now done, archive it (see Archive).
4. If the session ends before the step is done, add a `Next:` line under
   the step: what is done, what is left, and what you found. The next
   agent deletes it when the step is done.

### Write a proposal

1. Copy `templates/proposal.md` to `proposals/NNNN-slug.md`.
2. Read the design documents of each area that the change touches.
3. Write each question for Mark as Q1, Q2, with options and your
   recommendation.
4. Set `proposed`. Add the proposal to the README table.
5. Add one line to "Needs Mark" in the backlog.

### Delegate a step to another agent

Give the agent the path of the proposal and the step number. The step
must be complete without the conversation. If it is not, improve the step
first. A complete step names:

- The goal and the "Done when" check.
- The files or modules to change, and those not to change.
- The test command.
- The documents to update.

## Connect a project to this workflow

1. Create `planning/` with the files for the size of the project.
2. Write `planning/README.md` from `templates/planning-readme.md`.
3. Add the section in `templates/agents-section.md` to the project's
   `CLAUDE.md` or `AGENTS.md`.
