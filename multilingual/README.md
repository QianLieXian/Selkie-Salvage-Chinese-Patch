# Selkie's Salvage & Co. community language packs

**Experimental secondary localizations.** Translations were written and reviewed in context against the repository's Simplified Chinese reference. The paid game's English script is not distributed here. These packs cover the 420 existing locators, 7 art overlays and 10 sound-cue descriptions; lines absent from that reference remain English. That is not a claim of exhaustive in-game coverage. Please report questionable wording, clipping, missing lines or a mistimed caption in [Issues](https://github.com/QianLieXian/Selkie-Salvage-Chinese-Patch/issues) with the language, Steam build, scene, and a screenshot if possible.

- **Simplified Chinese** remains the primary patch. Choose **1** for the byte-identical original Chinese patch. The [original Chinese release](https://github.com/QianLieXian/Selkie-Salvage-Chinese-Patch/releases/tag/v1.0.2) remains available and its files are not overwritten.
- **English** is provided by the game: choose **2** to restore original English.
- **New languages** are listed in the release assets and the BAT menu. The bundled OFL pixel font provides fallback glyphs for the released catalogs, including Traditional Chinese, Japanese, Korean and Cyrillic.

## Install or switch languages

1. Close the game. Download [`Selkie-Salvage-All-Languages.bat`](https://github.com/QianLieXian/Selkie-Salvage-Chinese-Patch/releases/tag/v0.2.0-i18n) from the unified multilingual release, then double-click.
2. Enter the language number and select the folder containing both **Selkie.exe** and **Selkie.pck**.
3. Start the game as usual. To remove the language overlay and restore English, run the BAT again, choose **2**, and select the same folder.

Requires Windows 10 or 11 and the Steam full game Build **26396432**. The installer verifies the exact game's PCK SHA-256; the free demo and newer builds do not pass this check. The original Chinese patch versions 1.0.0–1.0.2 are recognized when their untouched configuration points to the old directory beside the game. Switching replaces only that recognized configuration after saving a backup; the old Chinese directory stays untouched. Other modifications, unknown or moved configurations are refused. The EXE, PCK, saved games and existing Chinese patch directory are not modified.

## Coverage, verification and known limits

The overlay changes existing labels, menus, dialogue pools, dynamic notices, art text and matching sound cues. It does not add a new transcript for speech with no source text; indistinct radio content remains a sound cue. Pack and catalog tests check all existing IDs, format controls, layout span mapping and installer integrity. The engine test uses a small fixture, not the paid game. No legitimate full-build installation was available alongside the repository, so full-game UI overflow, every trigger, and live screenshots remain unverified.

## Build

Run from the repository root (Python 3.9 or newer, no packages required):

```sh
python multilingual/build.py
```

Output: `dist/Selkie-Salvage-Languages.bat`. It contains the installer, all locale data, overlay scripts including the original Chinese source unchanged, and the two already distributed OFL fonts; no original game program or resources. `translations/` uses the IDs/order of `src/zh-CN.json` and the span geometry of `src/art.json`. Preserve control tags and trailing spaces in dynamic fragments. The localized runtime is isolated under `Selkie-Languages` and generated from the separate source in this directory.
