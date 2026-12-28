# TyCAD Electrical

TyCAD is a desktop editor for electrical schematics and ladder diagrams. You can draw a circuit across multiple sheets, build a library of reusable symbols, and turn the finished drawing into a parts list, wire report or netlist.

TyCAD is based on TinyCAD and works with TinyCAD `.dsn` designs and `.TCLib` symbol libraries. This guide covers the Windows version.

[Install on Windows](#install-on-windows) · [Draw your first schematic](#draw-your-first-schematic) · [Features](#features) · [Troubleshooting](#troubleshooting)

## Install on Windows

### 1. Get TyCAD

Look for **Releases** on this repository’s GitHub page. If a Windows build is available, download the application ZIP under **Assets** and extract the entire folder. Keep the files together. GitHub’s **Source code** archives are for building the application.

If you already have a compiled copy, find the folder containing `TyCad64.exe` or `tycad.exe`. If only source is available, open [tycad.lpi](tycad.lpi) in Lazarus, select the **x64** build mode and choose **Run → Build**. The executable will be in the `bin` folder.

### 2. Get sqlite3.dll

TyCAD uses SQLite to read and write libraries. If your application folder already contains a working `sqlite3.dll`, skip to step 3.

1. Open the [official SQLite download page](https://www.sqlite.org/download.html).
2. Scroll to **Precompiled Binaries for Windows**.
3. For **TyCad64.exe**, download **`sqlite-dll-win-x64-<version>.zip`**. The digits at the end change with each SQLite release. For a 32-bit TyCAD build, choose `sqlite-dll-win-x86-<version>.zip` instead. Match the DLL to the application’s architecture.
4. Open the ZIP and extract **`sqlite3.dll`** into the folder containing the TyCAD executable. You can leave `sqlite3.def` in the ZIP.

The `sqlite-tools` archive contains command-line utilities. You only need the DLL package. No database server, Windows system folder changes or DLL registration are required.

Your folder should look like this, alongside any other files supplied with TyCAD.

```text
TyCAD/
├── TyCad64.exe
└── sqlite3.dll
```

### 3. Start TyCAD

Double-click the executable. Choose **File → Open** to open an existing `.dsn` drawing or **File → New** to start a design. When trying an older drawing for the first time, use **File → Save As** to keep the original intact.

## Draw your first schematic

Try connecting two symbols on a single sheet. You’ll need a `.TCLib` symbol library for this exercise. If you already use TinyCAD, you can open one of your existing libraries.

1. **Create a sheet.** Choose **File → New**, select a page size and save the drawing as `First circuit.dsn`.
2. **Load symbols.** Choose **Symbols → Open Symbol Libraries** and select a `.TCLib` file. Expand the library in the side panel. Click a symbol to preview it.
3. **Place two symbols.** Double-click a symbol, move the pointer onto the sheet and click to place it. While placing, press **R** to rotate or **X** to mirror. Press **Esc** to leave placement mode. Repeat for the second symbol.
4. **Connect the pins.** Choose **Insert → Wires → Wire**. Click a pin on the first symbol, click where you want the wire to bend, then click a pin on the second symbol. Return to **Select** when finished. Use the electrical wire tool for connections and ordinary lines for illustrations.
5. **Edit the drawing.** Select a symbol or wire and open **Properties**. Select several objects to change a property they share. Use **Edit → Undo** to reverse a change.
6. **Check the design.** Choose **Special → Generate Symbol References** to assign identifiers such as R1 and R2. Run **Special → Check Design Rules** and review the messages. A two-symbol practice drawing may still have unused pins.
7. **Save and share.** Save the editable `.dsn` file. Use **File → Export Image** for a picture or **File → Print Preview** to check the page before printing.

## Features

| What you want to do | Where to start |
| --- | --- |
| Organize a multi-sheet drawing | Use **Sheet** to add, rename or remove sheets. Open **File → Design Details** to edit drawing information. |
| Draw wiring and control circuits | Use **Draw** for wires, buses, junctions, labels and power symbols. Use grid snap to line up pins and connections. |
| Draw a ladder diagram | Choose **Insert → Ladder → Ladder Rails**, drag out the rails, then add contacts and links from the same menu. |
| Reuse your own symbols | Use **Symbols** to create, edit, duplicate, import and export symbols. Store them in a library for your next design. |
| Manage parts | Use **Parts** to create or open a parts library, make a part from a selected symbol and check parts against the library. |
| Lay out an enclosure | Use **Insert → Insert Enclosure** and the **Enclosures** ribbon to work with covers, panels and cutouts. |
| Review connectivity | Under **Special**, check nets, run design rule checks and look for duplicate references. |
| Prepare reports | Under **Special**, create a parts list, export a symbol bill of materials (BOM) to CSV or export wires. |
| Pass connections to another tool | Use **Special → Create PCB Net List** or **Create Spice Net List** to export connectivity for PCB layout or simulation. |

## Troubleshooting

**TyCAD cannot find SQLite or a library will not open.** Close TyCAD and check that `sqlite3.dll` is extracted beside the exact executable you launch. If you start TyCAD from a shortcut, check the shortcut’s target folder. Confirm the DLL and executable are both x64 or both x86, then restart TyCAD.

**The symbol panel is empty.** Open a `.TCLib` file through **Symbols → Open Symbol Libraries**. The SQLite DLL provides database access. The symbols themselves come from the library file.

**A command is greyed out.** Open a design and activate a sheet. Commands that edit an object become available when you select a suitable object.

**A wire looks connected but the net is wrong.** Zoom in, check that the wire ends at the pin and inspect junctions at crossings. Run **Special → Check Nets** again after editing.

## Project background

TyCAD is a Free Pascal and Lazarus port of TinyCAD, originally developed by Matt Pyne (copyright 1994–2019). The project retains the **GNU Lesser General Public License, version 2.1 or later**.

For implementation details, file formats and test instructions, see the [developer notes](DEVELOPMENT.md). These notes include historical porting information and older build names. The current Lazarus project is [tycad.lpi](tycad.lpi).
