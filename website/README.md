# IngUn Compress website

Static site, no build step. Serve this folder as it is.

- `release.js`: every fact about the app (published or not, downloads, sizes, formats). Update this first when the app changes.
- `index.html`, `manual.html`: page structure and Thai text. English text is in `text.js`, matched by `data-i`.
- `app.js`: hero zipper strip, compression sample, key sample. `common.js`: language and theme.
- `img/logo.png`: emblem cropped from the supplied logo. `img/logo-full.png`: emblem with wordmark.
- `img/app-*`, `img/keys-*`, `img/phone-*`: real app screenshots (light, dark), cropped from the project folder app-screenshots.
- Live at https://ingun-compress.vercel.app/ from branch `website`, folder `website/`. `og:image` and `og:url` are absolute; change them if the domain changes.
- `download/<version>/`: installers and SHA256SUMS.txt, only in the branch. For a new version add a folder, then update `release.js`.
- Font: Anuphan, SIL Open Font License, `fonts/OFL.txt`.
