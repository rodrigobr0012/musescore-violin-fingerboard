# Violin Fingerboard for MuseScore Studio

See **which string and which finger** to use for every note, on a 3D violin right next to your score. It follows the music as it plays.

![Neck, front and full views](docs/views.png)

## Install

### Windows

1. **[Download the Windows installer](https://github.com/rodrigobr0012/musescore-violin-fingerboard/releases/latest/download/ViolinFingerboard-Windows-Setup.exe)** and run it. It needs no administrator rights.
2. Open a score in MuseScore Studio and press **F3**.

F3 is only set up if you have never customized your MuseScore shortcuts. Otherwise, choose **Plugins → Violin Fingerboard**.

The installer is not code-signed, so Windows may show "Windows protected your PC". Click **More info → Run anyway**, or use the method below instead. To remove the plugin, use Windows Settings → Apps.

### macOS, Linux, or Windows without the installer

1. **[Download ViolinFingerboard.mext](https://github.com/rodrigobr0012/musescore-violin-fingerboard/releases/latest/download/ViolinFingerboard.mext)**
2. **Drag the file onto the MuseScore Studio window.**
3. Go to **Home → Plugins**, click **Violin Fingerboard** and enable it.

Then open a score and choose **Plugins → Violin Fingerboard**. The same Home → Plugins page lets you give it a keyboard shortcut.

Use the shortcut or the menu again to close the panel.

<details>
<summary>Dragging does not work?</summary>

Rename the file to `ViolinFingerboard.zip` and extract it into its own folder inside the MuseScore 4 `extensions` folder, then restart MuseScore Studio:

- **Windows:** `%LOCALAPPDATA%\MuseScore\MuseScore4\extensions\violin-fingerboard\`
- **macOS:** `~/Library/Application Support/MuseScore/MuseScore4/extensions/violin-fingerboard/`
- **Linux:** `~/.local/share/MuseScore/MuseScore4/extensions/violin-fingerboard/`
- **Linux (Flatpak):** `~/.var/app/org.musescore.MuseScore/data/MuseScore/MuseScore4/extensions/violin-fingerboard/`

`manifest.json` must end up directly inside that folder.
</details>

## What you see

- **Numbered circle:** where the finger goes now. The string being played lights up.
- **Whole string in green:** play the open string, no finger.
- **Yellow ring:** the next note. If it is an open string, the whole string gets a dashed yellow outline instead.
- **Rhythm:** while the music plays, the marker empties as the note runs out, so you can see when to change. The cuts are the beats: a half note has two parts, a whole note four. During a rest, the marker of the next note empties instead. Turn it off with **Rhythm**.
- **Coloured tapes 1 to 4:** the usual beginner tapes (first finger, high second, third and fourth). Turn them off with **Tapes**.
- **Small dots:** the other places this score uses.

Drag the violin to turn it, scroll to zoom, double-click to reset. **Neck**, **Front** and **Full** change the view. **50%** and **75%** slow the music down. **Undock** moves the panel to its own window. When the music is stopped, click any note to see where it is played.

![Open D string: coming next (left) and being played (right)](docs/open-strings.png)

Fingerings written in the score are used to choose between an open string and the fourth finger.

## Settings

Click the gear at the top of the panel.

- **Volume:** the voice, the instrument you are following, the metronome and everything together. Double-click a slider to go back to 100%. A slider shows "muted" when its sound is off; moving the one for the voice turns the voice on. Except for the voice, these are the volumes of MuseScore's own Mixer, so they are saved with the score.
- **Shortcuts:** they work while the panel is open. Click a key to change it. Keys that MuseScore already uses are refused.

| Action | Default key |
|---|---|
| Speed: 50, 75, 100% | F4 |
| Change the view | F5 |
| Tapes on or off | Shift+F3 |
| Rhythm on or off | Shift+F4 |
| Voice on or off | Shift+F5 |

- **Language:** English or Portuguese.

## Good to know

- Made for **MuseScore Studio 4.7**. It relies on internal parts of the program, so a future version may break it.
- **First position only.** Other notes are shown as "Outside first position".
- It follows the top note of voice 1, on the first staff or the staff of the note you last clicked.
- The panel and the voice are in **English or Portuguese**. It starts in Portuguese if MuseScore is in Portuguese, otherwise in English. You can change it in the settings, and your choice is remembered.
- **Voice** speaks the note names (C sharp, B flat... or Dó, Ré, Mi...). It needs a Qt audio module that the official Windows and AppImage downloads do not include, so the voice and its settings are hidden there. It is available in the Linux Flatpak.
- Going to the Home page closes the docked panel; open it again when you return to the score.
- The plugin never changes your notes. Only the Mixer volumes, if you move them in the settings, are saved with the score.

### Testing status

| | Status |
|---|---|
| Windows 11, official MuseScore Studio 4.7.8 | Tested with the installer: update from 1.2.0, panel, playback following, rhythm, settings, shortcuts, editing notes, uninstall |
| Windows 11, official MuseScore Studio 4.7.5 | Tested with an earlier build |
| Linux Flatpak, 4.7.5 | Developed there; tested with an earlier build |
| Official Linux AppImage, macOS | Not tested yet |
| Installing by dragging the `.mext` file | Not tested yet |

Please [open an issue](https://github.com/rodrigobr0012/musescore-violin-fingerboard/issues) to say whether it works for you.

## Build

Run `./build.sh` (needs `zip`). It packs `extension/` into `ViolinFingerboard.mext` and, if [NSIS 3](https://nsis.sourceforge.io) is installed, also builds the Windows installer from `windows/installer.nsi`.

## Credits and license

Code and 3D model: [MIT](LICENSE). The idea of a 3D violin view was inspired by Violin Toolkit; no code or assets from it are used.

The recordings in `extension/voice` are synthetic speech made with [Kyutai Pocket TTS](https://github.com/kyutai-labs/pocket-tts) (model licensed CC BY 4.0), trimmed and normalized. The English voice is "alba", by Alba MacKenna (CC BY 4.0, from [kyutai/tts-voices](https://huggingface.co/kyutai/tts-voices)); the Portuguese voice is "rafael".

This project is not affiliated with MuseScore.
