# Planning

This directory tracks planned features, their designs, and decisions about them. Each item is one Markdown file. Git history shows how each plan changed.

## Items

| ID | Title | Status |
|---|---|---|
| [0001](0001-install-status.md) | Show install status | proposed |
| [0002](0002-ci.md) | Run tests in CI | proposed |
| [0003](0003-brewfile.md) | Install packages from a Brewfile | proposed |

## Not planned

These ideas were considered and rejected. Do not propose them again unless the reason changes.

| Idea | Reason | Date |
|---|---|---|
| True color in the tmux module | It broke font rendering in the iPad SSH client. Keep `screen-256color`. | 2026-12-26 |
| Start tmux on SSH login | The iPad SSH client config already does this. | 2026-12-26 |

## Add an item

1. Copy `TEMPLATE.md` to `NNNN-short-slug.md`. Use the next unused ID. Do not reuse IDs.
2. Fill in the front matter and the sections. Write "None" or remove a section that does not apply.
3. Add a row to the Items table.

## Statuses

| Status | Meaning |
|---|---|
| `proposed` | Idea and problem are written down. The design is not agreed. |
| `accepted` | The design is agreed. Work can start. |
| `in-progress` | Work has started. The Plan section shows what is done. |
| `done` | The work is merged. The file stays as a record. |
| `dropped` | The work will not happen. The Decisions section says why. |

When the status changes, update the front matter, the `updated` date, and the Items table in the same commit.

Small ideas that did not get an item go in the Not planned table when they are rejected.
