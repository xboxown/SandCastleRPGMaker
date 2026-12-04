---
name: restore-template
description: Tools > Restore Template (b797) rules agreed with the user - only missing pieces added, nothing replaced, Reset one piece on request; user wants a bigger template discussion later
metadata:
  type: project
---

Tools > Restore Template (b797, Engine/ProjectTemplates.cs + Editor/RestoreTemplateWindow.cs). Rules the user agreed 2026-12-03 (they named it "Restore Template", not "Add Template"):
- Only what is missing is added (matched by name); a piece the project has, even changed, is never touched.
- A renamed piece comes back beside it under the template's name; keys already used stay the maker's; party size / active leveling and spell systems unchanged.
- "Reset to template" = one piece back to the template's own, after a warning (objects keep their sprite).
- Templates for Ultima 5 and Ultima 6 (+IIgs); Ultima 7/8 have none yet - add their templates to ProjectTemplates.For as they are made.
Every new template a mode gets must also be listed there so old projects can restore it.

**Why:** the user's demo (I:\Ultima5demo) predated most U5 templates; they see templates as a big direction ("you are actually close to where I want to take you") and want to DISCUSS TEMPLATES further later - ask/raise it when appropriate.
**How to apply:** when adding any template piece, add a Piece in ProjectTemplates; never write an apply that overwrites existing data. See [[ultima5-decisions]], [[build-with-own-events]].
