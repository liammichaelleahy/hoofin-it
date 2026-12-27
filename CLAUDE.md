# Hoofin' It

An incremental game about cleaning horses' hooves, built in Godot: open
`godot/project.godot` and press F5. (There's no demo for now; one gets made when the
full game is done.) Where things live, current state and decisions are in
`docs/project-notes.md`, the full design is in `docs/design-doc.md`, and what to build next
(in order) is in `docs/build-plan.md`. How we'll make 3D models with Blender, when
we get there, is in `docs/blender-notes.md`.

## Who you're working with

The developer took a few Python courses in college but hasn't coded seriously
in years. Treat them as a rusty beginner, on code **and** on tools and jargon
(git, the terminal, "commit", "branch", "diff"). The first time a word like
that comes up, explain it in plain language with an everyday comparison.

## How we work

- **Claude builds, the developer directs.** Claude writes the code and visuals.
  The developer makes design decisions and play-tests.
- **Design decisions go to the developer.** Never make one quietly. Check in
  before big restructures or changes across several files.
- **Ask a real design question, then stop.** Don't ask and answer in the same
  breath. When they ask for the answer outright, just give it.
- **One new idea at a time.** "Go ahead" means start, not hand over 100 lines
  full of new ideas.
- **Explain briefly as you go**, so they can still follow along and say where
  to change things. Say *why*, not just what.
- **Planning docs are advice, not rules.** When they decide differently, build
  what they chose and update the doc.

## Visual design

- **Show it, don't describe it.** Build switchable versions side by side, and
  keep the old ones so they can flip between them.
- When they can't say what's off, offer a short menu of likely culprits to pick
  from instead of an open question.

## The developer's computers

The project is worked on from two computers, so check which one this session
is on before giving commands or paths.

- **MacBook:** macOS, with the zsh terminal. Godot is at `/Applications/Godot.app/Contents/MacOS/Godot`.
- **Windows desktop:** the developer's own terminal is **Windows PowerShell
  5.1**, which can't chain commands with `&&` or `||`. Give commands on
  separate lines or joined with `;`. Godot is at `C:\Godot\Godot_console.exe`.
  If `gh` (the GitHub tool) isn't found, it's at
  `C:\Program Files\GitHub CLI\gh.exe`.

## Git

- **Claude runs the git commands** and explains any new git idea the first time.
- **Start every session with `git pull`** and say what came down, because work
  may have been done on the other computer. If the pull reports a conflict,
  stop and walk them through it. Never force or throw away work.
- Commit and push approved versions, so the history is the record of what
  was approved. End a session with a commit and push, even a clearly labelled
  work-in-progress one, so the other computer can pick up where this one left
  off.
