# Midhearth dialogue and memory

A small Godot reference project extracted from the classic 3D build of **Midhearth**, an original medieval settlement simulation. Residents have their own beliefs and remember what particular people told them. A shared local model speaks from that context.

## Run the demo

1. Open `project.godot` in Godot 4.7 and press **F6** with the demo scene open, or **F5** from the project.
2. Ask **Mara** and **Tobin** what happened to the north bridge. Mara saw the damage. Tobin heard about a different problem at the mill.
3. With Ollama running locally, install `qwen3:4b` and reopen the demo. The label shows whether the selected model is available. Each reply identifies its source. The built-in replies work without Ollama.
4. Switch residents or relaunch to try conversation recall. Exact exchanges are stored per resident and visitor in the demo's local `user://memory.cfg`.

To choose a different installed preset from game/settings.gd, set `MIDHEARTH_DIALOGUE_MODEL` before starting Godot. The client sends requests to the local Ollama endpoint at `127.0.0.1:11434`.

## How it works

- **World beliefs.** `sim/sim_facts.gd` keeps a resident's version of each fact, including who passed it on and how many hops it traveled. Retrieval weighs recency, importance, and lexical relevance.
- **Conversation memory.** The demo adapter retains the original bounded exchange store and recall methods. Each resident recalls recent exchanges with this visitor plus older matches. The client sends those words separately from world beliefs.
- **Local voice and action grounding.** `game/mind.gd` is the original local client. In Midhearth it receives a resident dossier, relationship-dependent voice cues, and available commitments. When commitments exist it chooses from a constrained list, calls the game's resolver, then writes and reviews the grounded reply. The demo supplies a small dossier and leaves world actions unconfigured.
- **Classic integration.** The readable source under `reference/classic/` includes the original talk bar, speech dossier and fallback rules, voice appraisal, and commitment adapter. Those files reference the full game's world and UI types. There is no 3D terrain, character art, model weight, or real save data in this project.

The demo is single-player dialogue. It uses one shared model with separate character context. It has no custom trained checkpoint or tiny-model benchmark.

## Check the memory layer

After the editor's first import, run:

```sh
godot --headless --path . --script tools/memory_probe.gd
```
