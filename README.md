# Pocket Notes

Study notes and formulas on a Garmin watch. Type them on your phone (with real math: stacked fractions, integrals, Greek letters), publish, then sync the watch once. After that the notes work with no phone.

- `index.html` is the phone editor. GitHub Pages serves it.
- `watch-app/` is the Connect IQ app.
- `notes/` is written by the editor when you hit Publish. The watch downloads from here.

## One-time setup

### 1. The repo
1. Create a **public** repo on GitHub named `pocket-notes`, with a README so it is not empty.
2. Upload `index.html`, `README.md` and the `watch-app` folder.
3. Settings → Pages → Source: **Deploy from a branch**, branch `main`, folder `/ (root)`.
   The editor will be at `https://andrewty8.github.io/pocket-notes/`.

### 2. A token for the editor
GitHub → Settings → Developer settings → Fine-grained tokens → Generate:
- Repository access: **Only select repositories** → `pocket-notes`
- Permissions → Repository → **Contents: Read and write**

Open the editor on your phone, tap ⚙, paste the token, tap **Test connection**, and pick your watch screen size.

### 3. The watch app
1. Open `watch-app` in VS Code with the Monkey C extension.
2. If your watch isn't in `manifest.xml`, run **Monkey C: Edit Products** and tick it.
3. **Monkey C: Build for Device** → choose your watch → you get a `.prg` file.
4. Plug in the watch and copy the `.prg` into `GARMIN/APPS` (on a Mac use OpenMTP).
5. Unplug. Pocket Notes is in your app list.

The username and repo are baked in through `resources/settings/properties.xml` (already set to `andrewty8` / `pocket-notes`).

## Everyday use
1. Phone: edit notes → **Publish**.
2. Watch: open Pocket Notes → **Sync now** (phone nearby, Garmin Connect running).
3. Pick a set and read.

| Button | Action |
| --- | --- |
| Down / swipe up | scroll down |
| Up / swipe down | scroll up |
| Start / tap | jump to the next page |
| Hold Up (menu) | jump back a page |
| Back | back to the set list |

## Writing notes
- `$\frac{1}{2}mv^2$` is inline math (shown in display style so fractions stack).
- A line `$$\int_a^b f(x)\,dx$$` is a big centered formula.
- `- ` bullet, `# ` heading, `**bold**`, `\$` for a literal dollar sign.
- **Photo** adds a picture. "Handwriting on paper" turns pencil on white paper into clean white-on-black ink and trims the margins.

## Limits
- Watch storage is small. Smooth text uses about 10 KB per page; Sharp uses about half. If sync says storage is full, switch to Sharp in Settings or sync fewer sets.
- The repo is public, so anyone with the link can see your notes.
- Changing the watch screen size re-renders everything on the next Publish.
