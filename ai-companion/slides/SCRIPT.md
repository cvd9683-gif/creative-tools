# Derby · what to say

About 3 to 4 minutes. Short lines, so you can glance down and keep going.
(Parentheses) are things to do, not say.

---

## 1. Derby

Hi, I'm Cathy.
This is Derby.
It's a little Mac app that tells you which AI chat is waiting on you.

## 2. Who rides?

So who's it for?
Anyone who has a bunch of AI chats going at once.
That's me. I usually have Claude Code, Claude, Grok and ChatGPT all open.
And my friend Akhil. He runs an AI startup.
He's in Claude all day, in a bunch of terminals,
and he gets pulled away a lot, so he loses track.

## 3. Which one's done?

Here's the problem.
Each chat takes a while, so I start another one.
And then I'm just clicking around, checking.
Or something finished ages ago and I didn't notice.

## 4. What I looked at

This is my moodboard from Pinterest.
Old racing posters, screen prints, a tarot card, patterns of little runners.
I wanted it to feel flat and printed, and fun to look at,
not like another dashboard.

## 5. First version

My first idea was a horse race.
Every chat gets a lane.
The horse runs while the AI is working,
and when it crosses the finish line, it's your turn.

## 6. Round 1: using it myself

I used it every day while I built it, and a lot broke.

First, I made it a browser extension.
But that only sees browser tabs, and half my chats are in Terminal and apps.
So it had to be a Mac app.

My first idea for the Mac was the notch, like the Dynamic Island on the iPhone.
It's always there, and it grows when something happens.
But on the Mac it had no room. One chat fit, not four.

So I tried a bunch of shapes, and landed on a little pill up top.
One horse, and every chat is a dot running around the edge.
When it's your turn, the dot glows yellow.
You can see everything at a glance, and it stays out of your way.

A couple smaller things:
it showed chats I never even opened, so now it only shows ones you use.
And one ChatGPT chat showed up twice. That's fixed too.

## 7. Round 2: Akhil

Then I gave it to Akhil, and I wasn't there to help.
That taught me the most.

Installing was the worst part.
His Mac said the app was damaged, and he had to use Terminal.
So I made a real installer. Now you just download it and click Open Anyway.

The Claude app didn't connect for him either.
Derby was checking too early, before the app was ready.
Now it waits.

Some things I haven't fixed yet.
His browser chats didn't show up, because the extension isn't in the Chrome store yet.
And he thought the menu was too big. So a smaller one is next.

Big lesson:
it has to work the way other people use AI, not just the way I do.

## 8. What I changed

So here's what changed after all that testing.

First, the look.
I made it feel like an old racing poster.
Every AI gets its own jockey. Claude is red with a star, ChatGPT is blue with stripes.

Second, it follows every chat now.
Claude Code in Terminal, the Claude and Grok apps,
and ChatGPT, Claude and Grok in the browser. All in one place.
And when Claude Code asks for permission, I can click Allow right from Derby.

Third, the receipt. That's the part I'm proudest of.
When you end a chat, it shows where your tokens went,
counted from Claude Code's own records.
And there's nothing that rewards you for using AI more. No points, no streaks.

## 9. Open questions

I have three questions for you.
One: without paying Apple $99, you still have to click Open Anyway. Is that okay for a student project?
Two: the Claude app stops sharing what's on screen when you minimize it. How else could Derby know?
Three: would someone who isn't in tech even want this?

## 10. And they're off!

Okay, real quick, here it is.

(Send a message in Claude Code. A horse starts running.)
(It asks to run a command. Click Allow in Derby.)
(It finishes. The dot turns yellow and the bell rings.)

Now I'm done with this chat, so I close it.

(Type /exit in Terminal and press Return.)
(Click the horse, then End session.)

And here's the receipt. It prints right out of the bottom.
This is where the tokens went, counted from Claude Code's own records.

(If it doesn't work, play the video, or just skip ahead.)

## 11. Thank you

You can download it at this link.
Thank you!

---

## Before class

- Install the newest Derby from the site.
- Open Derby and Terminal with Claude Code (not auto mode, so it asks permission). Sound on.
- Demo prompt: "Check which files changed in this project".

---

## If someone asks how it works

Derby has one small server running on your Mac (only your Mac can talk to it).
Three kinds of readers send it updates. Derby draws the horses from that.

**Terminal (Claude Code).**
Claude Code lets you run a little script at certain moments. These are called hooks.
Derby adds its hooks once, for every folder.
You send a message, and the horse starts running.
Claude runs a command or edits a file, and Derby shows the step, like "Running a command".
Claude needs permission, and Derby shows Allow and Deny. Claude waits for your answer.
Claude finishes, and it's your turn: yellow, plus the bell.
For the receipt, Derby reads the token counts that Claude Code already writes down for every chat. So those numbers are counted, not guessed.

**Browser (ChatGPT, Claude, Grok).**
A browser extension looks at the chat page.
While the AI is writing, the page shows a Stop button. Stop button = working. Gone = done.
It counts your messages so it knows you sent something.
It only reads. It never types or clicks anything.

**Desktop apps (the Claude app, Grok).**
The Mac has accessibility features that let an app read what's on screen, the same thing screen readers use.
Derby uses that to look for the Claude app's "Stop response" button, and for Grok's "Working" label next to each bot.
The catch: if the window is minimized or on another desktop, the Mac stops updating it.
So Derby says "Can't see this chat right now" instead of guessing.
For Grok, it also watches when Grok's chat files were last changed, just the times, never what's inside.
