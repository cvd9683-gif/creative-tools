# Derby · final presentation script (Tue Dec 8)

About 3 to 4 minutes, then questions and feedback (8 minutes in all). Read it in your own voice.
Lines in [brackets] are yours to fill in. Lines in (parentheses) are things to do, not say.
The same lines are in the deck's speaker notes (press N).

## 1. Derby

Hi, I'm Cathy. This is Derby, a small Mac app that answers one question: which AI chat is waiting on you?

## 2. Who rides?

It's for anyone with a few AI chats going at once. That's me: I keep Claude Code, the Claude app, Grok and ChatGPT going, often all at the same time.

And my friend Akhil Jagarlamudi, an AI startup founder. He builds with Claude a lot, across many terminals, uses ChatGPT, Gemini now and then, and has been trying Grok Bot. His schedule is busy, so his coding sessions get interrupted.

## 3. Which one's done?

Each chat takes a while, so I start another one. Then I spend my time checking, or an answer sits there done because I was looking somewhere else.

## 4. First prototype

In November I proposed a race. One lane per chat, the horse runs while the AI works, and at the finish it's your turn.

## 5. Round 1: using it myself

I used Derby every day while I built it, and that was my first round of testing. First: a browser extension only sees browser tabs, and my chats are also in Terminal and in desktop apps. So on November 25th it became a Mac app. I tried the notch, like the Dynamic Island, but it had too little room. So it became one small horse button at the top, and each chat is a dot running around its rim. Your turn glows yellow.

## 6. Round 2: Akhil

Then I sent it to Akhil to set up on his own Mac, without me there. That taught me the most. Installing was the hardest part: macOS called it damaged and he needed Terminal. His browser chats never showed, because the add-on is still a developer install. And the dropdown was too big: "i only want the small horse." Derby has to work the way other people use AI, not just the way I do. So now there's an installer with no Terminal, the Claude app connects, and chats you didn't touch stay off. Next, Akhil's dad tries it.

## 7. What I'm proudest of

Two things. When Claude Code asks permission, I answer from Derby, so I don't have to go back to Terminal. And when you end a chat, you get a receipt: where the tokens went, counted from Claude Code's own record, and tips like "hand off sooner". And nothing in Derby rewards you for sending more: no points, no streaks, no limits.

## 8. Open questions

Three questions I'd love your thoughts on. One: without paying Apple $99, macOS still makes you click Open Anyway. Is that OK for a student tool? Two: the Claude app stops sharing what's on screen when it's minimized or on another desktop. How else could Derby know? Three: Akhil's dad is trying it next. Would someone who isn't in tech want this at all?

## 9. And they're off!

Quickly, the real thing.

(Send a message in Claude Code. A horse runs.)

(It asks to run a command. Click Allow in Derby.)

(It finishes: the lane turns yellow and the bell rings.)

If live fails: skip it, you're short on time.

## 10. Thank you

On Thursday: Derby for iPhone. You can download the Mac app at this link. Thank you!

---

## Before class

- Install the newest Derby from the site (the installer).
- Open Derby, and Terminal with Claude Code (not in auto mode, so it asks permission). Sound on.
- Demo prompt: "Check which files changed in this project".
