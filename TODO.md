# TODO

Open items for later. Done work is in the Git history. Tester reports are stored on the
machine that ran the app, in `<data_dir>/feedback/` (locally `~/.local/share/ost_astro_arcade/feedback/`,
on the kiosk fetched with `kiosk/fetch_feedback.sh`).

## Memory

- [ ] **Review the fact texts** in `godot/assets/data/memory/facts.json` (51 motives, de/en/es,
  shown in the bar under the board after each found pair). Written without a scientific review;
  please check facts and child-friendly wording. Least certain: `ost` (deliberately vague: "the
  observatory of the University of Potsdam"), `sh2_174` and `ngc6946` (no exact supernova count).
- [ ] **Review the self-chosen motive names** in `tools/memory/memory_gallery.json`, e.g.
  "Valentinsrosen-Nebel", "Schalengalaxie NGC 474", "Nebulosa de la Haltera". After changes run
  `uv run memory/build_memory.py` in `tools/`.
- [x] **Duel result showed "%d zu %d · %d Paare"** (report `2026-12-12_02-03-46_0232`) — no longer
  happens with the current code (checked 2026-12-19 with scenario `mem_duel_result`).

## Constellations

- [ ] **Little Bear vs. Little Dipper** (report `2026-12-14_17-04-37_2898`, explorer, 2nd
  constellation): "Das ist nicht die kleine Bärin, sondern der kleine Wagen." The figure for `UMi`
  is the seven stars of the Little Dipper, but it is called "Kleiner Bär". Related naming issues
  in `godot/assets/data/constellations/sky.json` (names come from d3-celestial via
  `tools/constellations/build_constellations.py`):
  - `UMi`: de "Kleiner Bär", but en "Little Dipper" – inconsistent.
  - `UMa`: en "Big Dipper" for the whole Great Bear (the Big Dipper is the separate asterism `Dip`).
  - `UMa`: name "Großer Bär", fact text "Große Bärin".
  Decide on the naming (e.g. "Kleiner Wagen" as asterism like `Dip`, or keep the constellation
  and say in the fact that the figure is the Little Dipper) and fix the names in the build script.

## Older tester reports (status unclear)

- [ ] Puzzle, explorer: "Teil lockt an falschem Platz" (report `2026-11-02_17-14-40_0521`) –
  possibly fixed by `cbce16e` ("Bug fix in puzzel app"), please confirm.
- [ ] Galaxy, idea: highlight the button for the next component in yellow to guide the user
  (report `2026-11-06_23-21-06_5531`).
