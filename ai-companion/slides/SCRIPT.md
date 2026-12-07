# Derby · final presentation script

Read it in your own voice. Lines in [brackets] are yours to fill in. Lines in (parentheses) are things to do, not say.
The same lines are in the deck's speaker notes (press N).

## 1. Derby

Hi, I'm Cathy. This is Derby, a small Mac app that answers one question: which AI chat is waiting on you?

## 2. Who rides?

It's for anyone with a few AI chats going at once. That's me: Claude Code, Claude, Grok and ChatGPT, often all at the same time.

[NAME 2: who they are and which AI tools they keep open.]

[NAME 3: who they are and which AI tools they keep open.]

## 3. Which one's done?

Each chat takes a while to answer, so I start another one. Then I spend my time checking. Or an answer sits there, done, because I was looking somewhere else. And at the end, I have no idea what a long chat actually used.

## 4. First prototype

I started in November with a race. One lane per chat. The horse runs while the AI works, and when it reaches the finish, it's your turn. This is my first clickable prototype, with made-up chats. You end a chat and a receipt prints.

## 5. Kept, cut, changed

The idea held up. What changed was where it lives and what you get at the end. I cut the message limit, because a limit turns usage into a score, and I didn't want Derby to be a game. I cut Gemini, and on December 6th I cut projects: it was too much. The extension became a Mac app, the report became a receipt, and guessed tokens became counted ones for Claude Code.

## 6. It had to be a Mac app

The biggest decision was on November 25th. A browser extension only sees browser tabs, but my chats are also in Terminal and in desktop apps. So Derby became a button at the top of the screen. I tried the notch first, then a horse button, then five designs for it. I picked E: the rim is the track. Each chat runs around the edge, and your turn glows yellow.

## 7. Every app, its own gate

There's no single way to know if a chat is done, so every app needed its own way in. Claude Code has hooks. The Claude app and Grok I read through Accessibility, and when Grok is covered, through its files. ChatGPT comes through the extension. Everything meets on my Mac, and chat text stays there.

## 8. Click the horse

Click the horse and you get the race. One lane per chat, and yellow means your turn. When a lane should come and go took the most tries. A lane appears when you send a message, and it stays until 4 am. A chat that's still open keeps its lane, because, in my words, "when I type back in it, it has to come back."

## 9. Allow it from the horse

This is the one I use most. When Claude Code asks permission, I answer from Derby instead of going back to Terminal. My first version listed every choice. It was too ugly and too long. Now it's Allow and Deny, and the rest is under More.

## 10. End a chat, get a receipt

When you end a chat, it prints a receipt. It's about using tokens better next time: where they went, up to three tips, and a handoff for the next chat. These numbers are counted from one of my real Claude Code chats. Most of it was Claude re-reading the chat, which is why the first tip is to hand off sooner.

## 11. Honest numbers, no game

Two rules I held the whole way. No points, streaks or limits: nothing that rewards you for sending more. And every number says where it came from: counted, estimate, you said, or not available. Derby can't count tokens in ChatGPT or Grok, so those receipts say estimate. And it never shows "tokens left", because no app gives it that.

## 12. Built with Claude Code

I built it with Claude Code: 188 commits in two weeks. I made the product and design calls and kept a spec and a decision log. Claude Code wrote most of the code. The hardest part was performance: Derby was using 20 to 25 percent CPU, and I got it down to about 9.

## 13. Did it work?

I sent Derby to a friend to set up on their own Mac, without me there. The download was the hardest part: macOS called it damaged and they needed a Terminal command. Their browser chats never showed, because the add-on steps only appeared once. And they said the dropdown was too big: "i only want the small horse." So I made an installer, prepared the add-on for the Chrome Web Store, and fixed lanes showing up for chats you didn't touch. I also went through my own test plan: lanes, Allow and Deny, the bell, Grok when it's covered, and counted receipts all work.

## 14. And they're off!

Now the real thing.

(Send a message in Claude Code. A horse runs.)

(It asks to run a command. Click Allow in Derby.)

(It finishes: the lane turns yellow and the bell rings.)

(End the chat. The receipt prints.)

If live fails: play the backup video.

## 15. Thank you

On Thursday I'll show Derby for iPhone: your lanes in your pocket, and a buzz when it's your turn. You can download the Mac app at this link. Thank you!

---

## Before class

- Open Derby, and Terminal with Claude Code (not in auto mode, so it asks permission). Sound on.
- Demo prompt: "Check which files changed in this project".
- Have the backup video ready.
