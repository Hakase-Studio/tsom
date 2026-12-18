# App icon

Draws Tsom's icon, an hourglass, as ASCII art in Hakase Studio's style: the
same characters (` .:-=+*#%@`), font, paper palette and field of dots as the
studio's other apps. Adapted from Hearken's `tools/icon`. Needs a Mac with
the Xcode command line tools.

```bash
swiftc -O -parse-as-library icon.swift solid.swift make.swift -o /tmp/tsom-icon
/tmp/tsom-icon hourglass ../.. ibm-plex-mono-latin-700-normal.woff2 [preview.png]
```

This writes every Android launcher size into `android/app/src/main/res`.
IBM Plex Mono is under the SIL Open Font License (`IBM-PLEX-LICENSE.txt`).
