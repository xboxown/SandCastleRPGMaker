---
name: build-with-own-events
description: "User's standing permission (2026-12-03) - when the engine/editor already have the building blocks, build a feature as Common Events made of our own event commands and call them where needed, instead of engine code"
metadata:
  node_type: memory
  type: feedback
  originSessionId: c4ae0982-fb62-46c3-9c02-b518cd86d437
  modified: 2026-12-03T18:56:32.177Z
---

When a new feature can be made from building blocks the editor and engine already have, build it as Common Events written in Sand Castle RPG Maker's own event commands (as the Ultima 5 template's Search / Look / Get / Jimmy in Engine/U5Template.cs) and call them where they belong (Command Keys, events, templates) - no need to ask first. Add an engine/editor feature only for the piece the commands can't do (as Ask For Direction was).

**Why:** the user saw the U5 template commands made with the built-in event script and called it "the most beautiful thing I have ever seen" - it shows makers what the commands can do, keeps the engine free of hard-coding, and is a tutorial in itself. "I give you full permission to go this route... my thumbs up."
**How to apply:** for each new feature, first check whether existing commands can do it; if yes, ship it as editable Common Events / templates plus a CommandList.docx write-up. Related: [[commands-first-push]], [[ultima5-decisions]], [[u6-commands-first]].
