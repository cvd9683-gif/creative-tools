# Derby illustration brief

A prompt to hand to another agent, an image tool or an illustrator. Attach Cathy's reference images with it (the screen-print horse head and the pattern of runners, plus the racing posters). The references aren't saved in this repo.

There are two versions. The **full brief** is for an agent that can plan, draw in layers and deliver files. The **short prompt** is for a text-to-image tool.

---

## Full brief (copy everything below this line)

You're illustrating the main artwork for **Derby**, a small Mac app that shows each AI chat a person has running as a horse in a race. When an AI is working, its horse gallops. When it's the person's turn to reply, the horse reaches the finish and a yellow bulb lights.

### The style

Make it look like a **mid-century screen-printed racing poster**, drawn by a hand that knows horses. The attached references are the target. Match their level of detail, not their exact pictures. Don't copy any existing artwork.

What makes it feel printed, not vector:
- **A few flat inks**, layered like separate screen-print plates. Each plate sits a little **off register** (1 to 3 px at 1024 px), so you see thin slivers of paper or overlap where colours meet.
- A **dark key plate** in deep brown `#3b1e10`. It draws the mane, the muscle hatching, the eye, the nostril, the tack and the hooves. Use **lines whose weight changes along the stroke**, like a brush or cut stencil. Don't put a uniform outline around the shapes.
- **Hatching and halftone** for shading: short parallel strokes on the neck, shoulder, haunch and belly; halftone dots for the shadow under the horse.
- **Paper grain** and slight ink texture over everything, with the edges a little rough.
- No gradients, no glossy highlights, no 3D render look, no soft airbrush.

What the current version gets wrong, so avoid it:
- Shapes that read as circles and ovals stacked together.
- Tube legs. Legs need knees, hocks, fetlocks and tapered cannons.
- A stiff, upright rider. That's the biggest problem.

### The horse

- A chestnut thoroughbred at **full gallop**, seen from the side, moving **left to right**. Body low and stretched, neck reaching forward, ears forward, nostril flared.
- Coat in two tones: `#b05a2c` near side, `#73361a` far legs and shadowed planes. Mane and tail `#3b1e10`, flying back.
- Anatomy you can feel: shoulder and haunch as separate masses, a visible ribcage line, tendons on the legs.
- Tack: bridle, noseband, reins, a cream saddle cloth `#f4ecd8` with a **number** on it, girth, stirrup.
- A cast shadow on the turf, long and low, falling back behind the horse.

### The jockey

- Racing crouch: **knees high and tucked**, seat lifted off the saddle, back flat and nearly level, head up and forward over the neck.
- Hands **up the horse's neck** on the reins, elbows bent.
- White breeches `#fbf7ee`, black boots.
- Silks in Claude red `#e2412d` with a **white star** on the back, and a matching red cap with a short peak.
- The same pose must still read when it's tiny, so keep the silhouette clear: rider and horse should separate against the sky.

### The scene (for the icon and the website hero)

- Sky `#9dcbea`, a far hill `#8fb34a`, chartreuse turf `#a6bf3c` with mown stripes `#b4cc4c`.
- A yellow bulb or sun `#f5c400` ahead of the horse, the finish.
- A few short white speed streaks behind the horse.
- Paper colour `#f3ebd8` can show through at the off-register edges.
- Only these colours, plus the ink `#24201a` and the key brown. Seven inks at most.

### Deliverables

Make all files on a transparent background unless noted.

1. **App icon**, 1024 × 1024 PNG. The full scene inside a macOS rounded-square tile (about 824 px tile, 100 px margin, corner radius about 185 px). Horse and rider fill most of the tile. It must still read at 32 px, so check a 32 px copy.
2. **Website hero**, about 2400 × 1200 PNG. The full scene, wider, with room on the left for a headline. Don't put any text in the image.
3. **Horse and rider, still**: the pair alone with the cast shadow. Both a PNG at 2048 px wide and an SVG.
4. **Four gallop frames** in the same style and size as the still, as SVG, for a looping animation. The rider stays in the crouch and only shifts slightly. The legs go through the gallop.
5. **The other silks**: the same still with only the silks and cap changed.
   - ChatGPT: cobalt `#3346b8` with white hoops.
   - Grok: ink `#24201a` with white diamonds.
   - Gemini: yellow `#f5c400` with dots.
   - Other: pink `#ef7fb0` with a white sash.

For the SVGs, keep each ink as its own named group (`coat`, `coat-far`, `key`, `cloth`, `silk`, `silk-pattern`, `breeches`, `shadow`, `grain`) so the silk colour can be swapped in code. Keep the SVGs under about 300 KB each. Put grain in a separate group so it can be turned off at small sizes.

### Rules

- Original work only. Use the references for style and detail level, not for copying.
- No text, no logos, no brand marks other than the star on the silks.
- Tell me which tool or model made each file. If it was generated, say so; it'll be credited that way.

---

## Short prompt (for a text-to-image tool)

> Mid-century screen-printed racing poster illustration of a chestnut thoroughbred at full gallop, side view, moving left to right, body low and stretched, mane and tail flying. A jockey in a tight racing crouch, knees high, back flat, hands forward up the horse's neck, red silks with a white star and a red peaked cap, white breeches, black boots. Cream saddle cloth with a number, bridle and noseband. Long low cast shadow in halftone dots on chartreuse striped turf, pale blue sky, a soft green hill, a yellow sun ahead, short white speed streaks behind. Limited palette of seven flat inks: chestnut #b05a2c, dark chestnut #73361a, deep brown key line #3b1e10, red #e2412d, chartreuse #a6bf3c, sky #9dcbea, yellow #f5c400, on cream paper #f3ebd8. Slight misregistration between colour layers, brush-like key lines with varied weight, hatching on the muscles, visible paper grain and ink texture. Anatomically correct legs with knees, hocks and tendons. No outlines around shapes, no gradients, no 3D, no text.

Then run the result through a vectorizer (for example the SVG.new plugin) and clean it up, keeping each ink on its own layer.
