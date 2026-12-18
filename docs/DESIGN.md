# Design

- **Product.** A fasting timer for Christians that logs fasts and estimates what the body is doing.
- **Character.** Patient, exact, quiet.
- **World.** A night watch: a lamp, a clock, the hours until evening.
- **Moments.** The stage band and the four estimate charts carry the colour. Everything else is graphite with one ember accent (Light and Dark). Dynamic tints every surface, border and the accent with the current stage; text stays neutral (2026-12-18).
- **Signature.** The stage band: one thin line, each stage in its colour, solid up to now. It appears on the timer and on every fast in the log. The Dots style draws the band and the charts as an even grid of round dots with no gaps, each dot in the exact colour of its stage. Dithered draws them as square pixels with no gaps, stages mixing by an ordered (Bayer) dither. Plain keeps the first look: solid segments with thin gaps, and line charts that change colour at each stage boundary. The log's bands follow the chosen style. Gradient stays the default (2026-12-18). The timer can be drawn in the app's type, as seven-segment digits or as 5×7 dots, all at one width, and the running clock fades slightly in and out of brightness. Start fast is an outlined panel whose border glows like a tapped stage, breathing slowly; the owner asked for that motion (2026-12-18). Easter eggs (2026-12-18): the hourglass, Purely's flame and the sakura blossom are backgrounds drawn in characters, chosen under Settings → Background and shown with any theme; all three are the owner's choice of motion, behind translucent panels so text stays readable.

Rules: 4 px spacing grid, weights 400 and 500, tabular figures for every number, sentence case, no images. The only looping motion is the 72-hour warning, at one slow cycle every two seconds, and it turns into a steady tint when the system asks for reduced motion.

Design pass guided by unslop by Damir Sokolovsky (@heydamir), CC BY 4.0.
