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

- [x] **Little Bear vs. Little Dipper** (report `2026-12-14_17-04-37_2898`) — done (2026-12-19):
  the explorer target is now the asterism `LDp` "Kleiner Wagen" / "Little Dipper" / "Carro Menor"
  (part of Ursa Minor, like `Dip` for Ursa Major). English names of `UMa`/`UMi` fixed to
  "Great Bear"/"Little Bear" (d3-celestial gives the Dipper names), German facts consistently say
  "Großer/Kleiner Bär".

## Older tester reports (status unclear)

- [ ] Puzzle, explorer: "Teil lockt an falschem Platz" (report `2026-11-02_17-14-40_0521`) –
  possibly fixed by `cbce16e` ("Bug fix in puzzel app"), please confirm.
- [ ] Galaxy, idea: highlight the button for the next component in yellow to guide the user
  (report `2026-11-06_23-21-06_5531`).
