# SetWise final presentation

**Basil Wazwaz · ASE 456**
**15 minutes to present, then 5 minutes of Q&A**

## Set up before class

Open the slides and have SetWise running on both the Android emulator and Chrome. Put the Chrome window on Routines so you can switch to it during the cross-platform demo. Prepare each device separately because the data is saved per installation. Make a throwaway local account with a display name for class. Keep its recovery code somewhere you can refer to. In Settings, choose pounds, set the timer to 5 seconds, and load the labeled sample workouts. Stay signed out of your demo account until you're ready to show the sign-in screen.

## Demo order

| Time | What to cover |
| --- | --- |
| 0:00–1:20 | Introduce who SetWise is for and what was in the Week 10 build. |
| 1:20–4:00 | Show Sign in, Guest, and Forgot password. Sign in to the demo account. Open Push Day, show bench press photos, and log **185 lb × 3**, **205 lb × 1**, and **135 lb × 8**. Use the rest timer and finish the workout. |
| 4:00–6:10 | Reopen Push Day and expand **Progressive overload**. With Muscle selected, show the **135 lb × 9** target. Use the prefill, then cancel. Explain what would trigger a weight increase. |
| 6:10–8:00 | In History, choose **Push Day** and today's calendar date. Show the matching entry. In Progress, choose **Bench Press**, use a chart point or arrows, and switch the exact-rep record from 3 to 1. |
| 8:00–9:45 | Show the current streak and stats in Profile. Explain the visibility switch. Return to Routines on Android, then show the same screen in Chrome and point out how the layout adapts. |
| 9:45–10:40 | Give the tech stack. Name Flutter, Dart, local storage, exercise media packages, and the optional profile service. |
| 10:40–11:25 | Follow one set from the Flutter form to local storage and the coach. |
| 11:25–12:10 | Explain what stays on the device and what appears in a shared profile. |
| 12:10–12:55 | Cover actual test results, packaging, and platform limits. |
| 12:55–13:35 | Show the coach test. Explain what it expects after one and two sessions at the top of the rep range. |
| 13:35–14:25 | Explain one problem you solved and one thing you'd improve. |
| 14:25–15:00 | Give the individual contribution and open the repository link if time allows. |
| 15:00–20:00 | Q&A. |

If the emulator stops responding, continue live in Chrome and show the app at phone and desktop widths. The slides have screenshots you can use to recap an interrupted step. For a clean replay, discard any unfinished draft before starting and use a fresh demo account if the last workout already contains the same exercise.

## Questions to practice

- **Why exact reps?** A heavy single and a set of three answer different questions. Grouping by exercise and exact rep count keeps both records visible.
- **How does the coach decide?** It reads the last working sets for one exercise and uses the selected rep range. It adds a rep first and waits for repeated top-of-range performance before proposing more load.
- **Where is the data?** Workouts and accounts are local to an installation. If the optional service is configured, it receives only the display name and totals when a user chooses to publish them.
- **What happens when I switch to kilograms?** The saved value stays in pounds and the displayed number converts. The coach uses a small increment in the chosen unit.
