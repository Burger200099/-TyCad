# TyCAD schematic automation recommendations

Start with a three-phase feeder as the acceptance test. Draw L1/L2/L3, drop three fuses in one click, insert one three-pole breaker, connect a motor, then number and export the wiring. Verify the pin pairs after each operation. A convincing drawing can still have missing connections or a wire bypassing a device.

This is a static review of the active Pascal source and test tree. The scenarios below are proposed checks, not observed runtime failures. P0 covers electrical correctness, P1 covers everyday drafting speed, and P2 covers reuse and reporting.

## P0 - Make drawn phases electrically meaningful

**Implement and verify connectivity first.** In [UPhases](src/UPhases.pas), PhaseGroupOf recognizes grouped xBus lines. In [UNetList](src/UNetList.pas), the wire, junction, label and WriteWires paths use xWire. [ChangeSelectedToBus](src/UView.pas) actually changes that kind. Trace a converted wire from source to load through net generation before extending placement.

- Define which buses carry current. Treat each physical conductor as an independent electrical path. Preserve legacy graphical buses and bus names when opening older designs. Use the group for editing only. Keep the phase index separate from the user-facing phase designation.
- Use one conductor rule for endpoint connections, taps, junctions, labels, net highlighting, electrical rule checks (ERC) and export. Preserve the existing crossing rule. A junction on L2 must never join L1 or L3 just because they share a group.
- Add a fixture with three different source pins and three load pins, no labels. Expect exactly three independent pin pairs. Add an L2 tap, an unconnected crossing and a label on L3. Verify membership by pin identity, then save, reopen and repeat. Equal labels could mask a broken path in the initial fixture.
- Convert an already connected wire to a three-conductor bus and back. Verify the original center path survives. Warn before removing connected outer conductors or changing spacing under attached pins. Undo must recover all connections.

### Exercise drawing and editing

[UPhases](src/UPhases.pas) already offsets segments and reconciles groups. [UView](src/UView.pas) expands selections. Test these before replacing the drawing tool.

| Exercise | Expected result |
| --- | --- |
| Draw horizontal, vertical and diagonal runs in both directions, then add two bends | Preview and committed paths agree. Spacing remains perpendicular to each run. Phase identity survives turns. |
| Reverse direction, make a very short inside corner, cancel midway | Reject impossible geometry with feedback. Leave no extra segments or zero-length wires. |
| Extend from either end or from an outer phase | Continue the intended group with consistent order. Offer a distinct single-wire branch action. |
| Move, rotate, mirror, copy to another sheet and paste twice | Pasted groups edit independently. No phase swaps or changes to the original. |
| Change count through 1, 2, 3, 4 and 6, change pitch, undo, redo and reload | Exactly the requested conductors remain. No duplicate offsets, stale selection or drifting endpoints. |

## P0 - Make dropping parts predictable

[PoleSnap](src/UBusSnap.pas) accepts a row of at least two pins and favors more matches, then less movement. The placement path in UView calls PlacePhaseCopies when fewer than two poles snap. PhaseCompanionEnds checks for same-phase continuation at the starting end. That check alone cannot establish that all target ends are available.

1. **Preview the entire result.** Highlight the target phases and show every proposed part, connected pin and unmatched pole. Offer explicit single, repeat across phases and multi-pole modes. Use part pin roles where available. If a three-pole device misses the pitch, suppress automatic cloning and explain the mismatch.
2. **Check every destination.** Require one distinct end per intended phase. Detect existing pins, ordinary wires, overlapping parts and ambiguous neighboring buses. Offer a deliberate partial connection for two poles on three phases. Never silently accept two of three required poles.
3. **Handle mid-run insertion separately.** For a series device, cut each affected conductor between its input and output pins. Preserve both stubs and prevent ReconcilePhases from rebuilding the gap. For a tap, create a connected branch without cutting the through path. Block insertion across a junction until the user resolves the branch.
4. **Commit once.** Allocate references for every independent copy and preserve part data. UView clones companions but calls FOnPlaced with the original. Check downstream annotation, parts counts and cross-references for all copies. One undo must restore the original bus and references. Escape must leave the design untouched.

### Placement acceptance tests

- Drop one single-pole fuse at each possible starting phase in separate trials. Expect three independent references, three BOM units and one input per phase. Occupy one companion end and retry. No hidden duplicate should appear.
- Drop one three-pole breaker inline. Expect one device and six distinct nets for this isolated fixture, three upstream and three downstream. No input shares a net with its output. Repeat after changing spacing, reopening and undoing.
- Test rotated and mirrored parts, auxiliary contacts, two nearby buses and ladder rails. Check just inside, at and outside PoleTol and PoleReach. Compare the ghost, final click and right-click Snap poles to bus. Verify actual pin coordinates and net membership even when pitch differs slightly.

## P1 - Set and automatically assign wire numbers

**Recommended default:** one number per electrically continuous net, shared by branches and repeated at visible endpoints. Start a new number across a fuse, breaker or other device with distinct input and output nets. Keep physical point-to-point wire IDs separate if shop practice requires unique ferrules for each run.

- **Set Wire Number** on a selected conductor. Highlight the complete net across sheets, accept text such as 001A, allow lock, clear and return to automatic. Let a click identify one phase even when the whole bus is selected for geometry edits.
- **Number Wires** for selection, sheet or project. Default to filling blanks. Support prefix, starting value, increment, padding, sheet or rung format and reserved ranges. Traverse in stable sheet and reading order with explicit L1/L2/L3 order. Preview old and new values, skipped locks and conflicts. Apply as one undo step.
- **Keep numbers independent of connectivity.** UNetList joins identical electrical labels. Never implement numbering by adding those labels. [UNetAttrs](src/UNetAttrs.pas) stores attributes by name, including generated names such as _N_12. Persist number and lock state against stable design identities and reconcile them after topology changes. Avoid relying on transient net indices.
- **Resolve edits predictably.** On split, retain the number on the original anchored side and flag the other for assignment. On merge, report conflicting locked numbers before committing. Pasted independent circuits should receive fresh automatic values. Repeated numbering without edits must produce no changes.
- **Reduce label work.** Place readable markers near both ends, after long breaks and at sheet transitions. Avoid pins and reference text. Allow moving or hiding a marker without changing its number. Provide Find by Number and jump between occurrences.

**Release checks.** Compare the full pin partition before and after numbering. It must be identical. Test leading zeros, duplicate manual entries on unrelated nets, locked values, disconnected stubs, cross-sheet labels, insertion of an earlier sheet, save/reload, undo/redo and old files with no numbers. An unrelated edit must never transfer a number to a different circuit.

## P2 - Shorten repeated drafting tasks

| Feature | Reuse | Acceptance check |
| --- | --- | --- |
| Repeat a complete motor feeder or ladder rung at a chosen pitch | [URepeat](src/URepeat.pas), [UAnnotate](src/UAnnotate.pas), clipboard and group handling | Make five copies. Preserve part choices and internal links, generate unique references and wire numbers, and share only explicitly common supplies. |
| Continue wiring from a placed device | Existing active pin and bus snap geometry | Offer parallel outgoing wires from unused load pins at the same pitch. Stop at the next compatible row. Cancel without leaving stubs. |
| Generate terminal and wiring schedules | [UTermStrip](src/UTermStrip.pas), [UWireExport](src/UWireExport.pas) | Keep the current label and bus-name export. Add number, phase, sheet, from/to reference and pin. Report branched nets as endpoint sets until physical routing is known. |
| Run a preflight with clickable results | [UNetCheck](src/UNetCheck.pas) and ERC | Jump to open poles, unexpected phase joins, bypassed devices, duplicate numbers and missing assignments. Exclude intentional no-connects. |

## Suggested test sequence

1. Follow the Pascal driver and Python checker pattern in [run_ladder.py](tests/run_ladder.py) for offset geometry, companion ends and pole matching. I found no direct references to UPhases or UBusSnap in the tests tree.
2. Extend [netlist](tests/run_netlist.py) and [ERC](tests/run_erc.py) coverage with explicit expected pin sets for the feeder. Include a legacy graphical bus as a negative control.
3. Exercise the complete workflow in the [GUI harness](tests/run_gui.py). Compare the saved design, BOM, wiring schedule and undo history with the expected result. Record clicks, manual corrections and elapsed time for the first feeder and five repeats to measure the actual drafting savings.
