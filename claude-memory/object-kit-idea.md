---
name: object-kit-idea
description: "Object Kit spec (user, 2026-12-20): parent object glues child objects into one body; U6-U8; children keep own events; combined weight; never separated"
metadata:
  node_type: memory
  type: project
  originSessionId: 100c09a3-21f5-491d-bcdc-0362975c4c5c
  modified: 2026-12-20T19:28:08.020Z
---

Object Kit: the user's design. The earlier conversation about it was lost to disconnects and nothing was built. Spec as restated on 2026-12-20:
- Like Tile Kit / Mountain Kit / Wall Kit (Editor/TileKitWindow.cs, MountainKitWindow.cs, WallKitWindow.cs). Engines: Ultima 6, 7 and 8.
- A PARENT object glues CHILD objects into one larger object. The parent has its own properties and its own events.
- Each child stays its own object type with its own events (Events tab). Interacting with a child, it identifies itself as that object.
- The children become the parent's body: they can NEVER be separated or destroyed on their own. Picking up or moving acts on the whole, as one object.
- Weight = the parent's weight + all the children's weights. The parent's Too Heavy setting overrides the children's.
- CANNOT SEPARATE (user stressed this): no option, command or action ever splits a child from its parent.

**Why:** the user's own design for their RPG maker.
**How to apply:** build it for U6-U8, Windows plus the C player (see [[all-platforms-parity-rule]]), when the user schedules it.
