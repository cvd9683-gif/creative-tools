# User tests

Only what happened. Quotes are copied from the tester's own messages.

## Mon Dec 7 · a friend, on their own Mac

Tester: a friend (name: _to fill in_). Uses Claude Code inside the Claude app, Grok, and a browser.
How: downloaded Derby from the site on their own Mac, with only the steps on the site and my texts. I wasn't there.

| What they did | What happened | Their words | What I changed |
| --- | --- | --- | --- |
| Downloaded and opened Derby | macOS called the app "damaged". They needed a Terminal command to open it | "yeah download was hard" | The site now explains the message and gives the command (Dec 7). Next: an installer with no Terminal step |
| Used Claude Code inside the Claude app | No lane showed | "it's not connecting to my claude" | Open: check that Connect Claude Code covers Claude Code started inside the Claude app |
| Derby asked to restart the Claude app | The restart failed: their Claude app kept running in the background | "it said that it has to restart my app and that never worked bc my claude was always running the background" | Open: make the restart ask quieter, or drop it |
| Used Grok | Nothing showed | "like it tried but it didn't work" | Open: find out which Grok app they use. Derby reads the Grok Bot app |
| Used ChatGPT in the browser | Nothing showed. The steps to add the browser add-on show once, and they never got them | "it's not finding anything in my browser" | Right-click the horse: "See browser chats too…" reopens the steps (Dec 7). Next: a one-click add-on from the Chrome Web Store |
| Opened the dropdown | They wanted it smaller | "how do i remove the green bug box" · "i only want the small horse" · "the big one takes too much space" | Clicking the horse closes it. Open: a smaller dropdown |

## Mon Dec 7 · me, on my own Mac

| What happened | Why | What I changed |
| --- | --- | --- |
| No Claude app chat got a lane all day | Derby asked the Claude app to turn on its reading support 0.8 s after the app opened. The app was still starting, said no, and Derby never asked again | Derby keeps asking until the app says yes (Dec 7) |
| Grok bots I hadn't used for a week got lanes (frick, Yuh, scripty) | Grok synced three bots' files in the same second, and Derby counted up to three at once as replies | Several bots changing at once now counts as a sync, not replies (Dec 7) |
| Main Bot got a lane I didn't expect | It wrote twice, 3 s apart, with the window away | Open |

## What this test showed

- Installing is the hardest part for someone else: the "damaged" message, a Terminal command, and developer steps for the browser add-on.
- Derby has to work with the way other people use AI, like Claude Code inside the Claude app, not only the way I do.
- A lane for a chat you didn't touch makes Derby feel wrong.
