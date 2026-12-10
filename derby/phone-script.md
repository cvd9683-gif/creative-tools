# Derby for iPhone · Final: script
Keys: → next · ← back · F full screen · N shows this script under the slides.

## 1. Mobile App Development · Final

SAY:
Hi, I'm Cathy.
This is Derby for iPhone.
It tells you which of your AI chats is waiting on you, even when you're away from your laptop.

## 2. What it is

SAY:
So what is it?
Every AI chat I have open on my Mac shows up on my phone as a horse.
The horse runs while the AI is working.
When it's done, it reaches the finish line, its number gets a yellow ring, and my phone buzzes.
Then I know it's my turn, and which chat it is.

(Point at the phone.)
Up top is the whole race. Down here is one card per chat. I swipe through them,
and if I swipe up, I get the details for that chat.

## 3. How it started

SAY:
This started as a Mac app, for my other class.
I usually have Claude Code, Claude, Grok and ChatGPT all going at once.
Each one takes a while, so I'd start another, and then lose track of which one was done.
So I built Derby for Mac. It follows all of those chats,
and shows them as a little horse race at the top of my screen.

## 4. Why a phone app?

SAY:
But here's what kept happening.
I'd start a long task, and while I waited, I'd pick up my phone.
Scroll for a bit. And forget the AI was even doing anything.
The Mac app can't help me if I'm not looking at the Mac.
But my phone is always with me, and it can buzz.
So the phone app is for the moment you walk away.

## 5. How it works

SAY:
Here's how it works, in four stops.

One: the chat. Each AI tool tells Derby when it's working and when it's done.
Claude Code actually calls Derby itself when it starts and stops.

Two: Derby on my Mac collects all of that into one list.

Three: the Mac sends a tiny summary to a small server I put online, called the relay.
Just each chat's name and its state. Never what I or the AI wrote.

Four: the phone asks the relay, "anything new?"
and the relay holds that question open until something changes, so it feels live.

## 6. The code, part by part

SAY:
Here are the four parts of the code.

The hub is Node, running on my Mac. There's one function that's basically the privacy line:
it decides the five things that are allowed to leave my laptop.

The relay is also Node, on Render's free plan. Think of it as a mailbox.
It only keeps the latest board, in memory. It also handles pairing:
I type a six-letter code once, and the phone gets a key.

The phone is SwiftUI. It saves that key in the iPhone's Keychain, so I only pair once.
Then, while the app is open, it keeps asking the relay for new boards and redraws the race.
It's a window, not a remote. It only reads.

And the buzz: when a chat turns yellow, the Mac sends one line to ntfy, a free notification app.
That's how my phone buzzes even when Derby is closed.

## 7. What I changed for the phone

SAY:
On the phone, the layout took a few tries.

First I just copied the Mac: one lane per chat, in a list.
It was clear, but it didn't feel like anything was moving.

Then I tried an oval racetrack, with horses going around.
Honestly, it looked kind of ugly, and it didn't feel natural.

So I mocked up a few layouts side by side on my laptop and picked a mix.
The home stretch on top, looking up the track, so the horses run away from you toward the finish.
Then one big card per chat underneath, that you swipe through,
and you swipe up for details.
And when a horse finishes, its number gets a yellow ring, so you know what to tap.

## 8. What's next

SAY:
What's next.
I'd love the horse to live in the Dynamic Island and on the Lock Screen.
But updating those while the app is closed needs Apple's push service, and that needs the $99 developer account.
So for now, the buzz comes through ntfy.
I also want the receipts from the Mac on the phone, so you can see where your tokens went.
And TestFlight, so other people can install it without Xcode.

## 9. Live demo

BEFORE CLASS: Derby for Mac running. Open derby-relay.onrender.com once to wake the relay. Phone shows "Linked to your Mac". ntfy installed and subscribed. Mirror the phone (QuickTime › New Movie Recording › pick the iPhone).

SAY:
Okay, here it is for real.

(On the Mac, send Claude Code a short message, like "write a haiku about horses".)
On my phone, a horse leaves the gate and starts running.

(Wait for Claude to finish.)
It reaches the finish, the number gets the yellow ring, and my phone buzzes.

(Tap the horse, then swipe up on its card.)
And here's that chat: what it is, where it lives on my Mac.

(If it doesn't connect: "The free server is asleep. It takes a minute to wake up." Then show the Simulator or skip ahead.)

## 10. Derby for iPhone

SAY:
That's Derby for iPhone. Thank you!
Happy to take questions.
