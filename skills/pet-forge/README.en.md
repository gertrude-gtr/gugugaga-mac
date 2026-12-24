# PetForge　·　Desktop pets from pictures

[中文](README.md)　·　v0.2　·　[Animation breakdown](examples/pip/README.md)　·　[Noncommercial terms](LICENSE)

<img src="examples/pip/pip.gif" width="180" alt="Pip sneezes and a flower grows between the leaves on her head">

Pip has two leaves on her head. A sneeze makes them bloom. She looks up for half a second before breaking into a smile.

PetForge helps you find that kind of gesture in a reference picture. It includes a Codex skill, a set of prompts and a native Mac animation preview. You can start with a sketch, or preview your own transparent sprite sheet directly.

## Import a complete pet

With 咕咕嘎嘎 0.6.0, save [Pip.pet](examples/pip/Pip.pet). Right-click the pet and select **切换桌宠 → 导入角色包…**. Confirm the package details. Tap Pip to sneeze or pat her head for a smile. No compiler is needed to import a pet. See [the pack format and build command](references/packages.md) to create your own.

Starting in 0.9.0, the app verifies the distributed Pip example offline. The regular packer creates community pets. Use a new ID when adapting a signed character.

Version 0.10.0 adds an optional [`behavior` map](references/packages.md). Pick an existing clip for each outcome when the pet sneaks away, gets caught or welcomes you back. Existing packages use defaults.

## Meet Pip

On a Mac with Xcode or Command Line Tools, run the following from the repository root. Skip the first line if you are already in the skill folder. The demo runs locally without an API key, network connection or installed pet app.

```sh
cd skills/pet-forge
xcrun swift scripts/inspect.swift 4 3 --desktop --timing examples/pip/timing.json examples/pip/sneeze.png
```

**Click to replay, drag to move, right-click or Control-click to quit.** The floating window returns to the first pose and waits after each performance. The terminal prints a JSON report. On another platform, [watch the GIF](examples/pip/pip.gif).

## Bring a reference

Open the repository root in Codex and attach a picture you have permission to use. A relative link in the [Codex skill directory](https://developers.openai.com/codex/skills/) points to this folder. If your client does not list the skill, ask it to read `skills/pet-forge/SKILL.md` directly. Keep the folder intact if copying it elsewhere.

> Use $pet-forge on this photo of my cat. She's aloof until the cursor moves. Keep the notch in her left ear and her white paws. Give me a character card and three interactions in English, then storyboard the strongest one in two or three seconds.

Check what came from the picture and what the model inferred. Try the [prompt library](references/prompts.md) with an image tool or draw poses yourself. [Pip's case study](examples/pip/README.md) connects the reference, contact points and the timing of each pose.

## Inspect a sheet

Run from the skill folder. Substitute the actual column and row counts, followed by your static PNG. Pass several sheets with the same grid to compare in sync. Use `1 1` for a single pose.

```sh
out="$(mktemp -d)"
xcrun swift scripts/inspect.swift 4 3 --timing examples/pip/timing.json \
  --html "$out/proof.html" examples/pip/sneeze.png > "$out/report.json"
open "$out/proof.html"
```

- Supply one integer per tile in reading order, 20–10000 ms each. Omit `--timing` for 100 ms per frame. Choose **English** at the top to switch the interface. Use space to play or pause, arrow keys or thumbnails to step, and the top right toggle to compare light and dark backgrounds.
- Use a regular grid of up to 32 megapixels per static PNG. Visible bounds use alpha above 54. Review empty, edge-touching and fully opaque cells. A raised foot may be intentional.
- The HTML contains the original PNGs. Keep private proofs outside the repository. The tool refuses to overwrite HTML. With `--strict`, flagged cells cause exit code 1. Invalid input or output causes exit code 2.
- Image creation requires your own drawing or image tool. The inspector reads existing sheets. Desktop mode plays one sheet. New physics beyond the supported events require changes to the [macOS app](references/macos.md).

[Skill instructions](SKILL.md)　·　[Character card](assets/角色制作卡.md)　·　[License](LICENSE)
