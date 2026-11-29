# Interval — Made by Sura

Native SwiftUI interval timer and gym companion. Version 2.0.0:

- **Redesign**: near-black canvas, one colour per phase, progress ring, rounded heavy numerals.
- **Get ready before every interval**: a Get ready countdown (default 10 s) runs before every work interval and before the cool down. Skip moves on instantly — the 3-second skip countdown is gone.
- **Gym**: routines A (legs), B (push), C (pull) and Back day with your weights, rehab listed separately. Pick how many exercises you do; rest between sets follows each exercise (90 s for 8 reps, 75 s for 10, 60 s for 12+), with a longer rest between exercises and an estimated session time. Tap *Set done* after each set, adjust weight with +/− (saved for next time), swap to an alternative when a machine is taken, and log reps.
- **Progression**: 12+ reps on the last set (or target + 2) suggests the next weight.
- **Log**: sessions, progress chart per exercise, and pain scores (0–10) for the run sessions, including next-morning scores.
- **Run sessions 2 and 3** as starter timers with warm-up, labels and cool down.
- Lijnbaan weights where machines differ.

Audio mixes with music and supports screen locking. Build with XcodeGen using project.yml. GitHub Actions builds the unsigned arm64 IPA, runs unit/UI tests, and inspects the IPA with REA.
