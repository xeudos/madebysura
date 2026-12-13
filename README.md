# Interval — Made by Sura

Native SwiftUI interval timer, gym companion and return-to-running plan. Version 3.8.0.

- **Interface**: Adaptive glass, a weekly activity ring and colour-coded interval timelines. Tap Training plan in Run to change steps. In Log, expand a workout to see its exercises.
- **Block timer builder**: Before (once) → Loop × rounds → After (once). Default loop: Get ready 5 s → Work → Rest; the last rest is skipped. Drag to reorder, swipe to remove, tap to edit, long-press to move between sections. Get ready blocks beep every second; work and rest end quietly. Beeps are the default cue; skip is instant.
- **Stretch**: 10 × 1:00 stretches with 5 s to switch position, at the start of gym and run sessions (skippable in one tap), and as a block for any timer.
- **Gym**: routines A, B, C and Back day with your weights and Lijnbaan weights; rehab (ankle inversions and single-leg calf raises) listed separately; no leg press for now. Pick how many exercises, rest follows reps, weight +/−, swap when a machine is taken, slide an exercise right to shuffle it within its muscle group, add from a library of ~60 exercises.
- **Run**: the return-to-running plan in 4 phases (13 steps). One "next run" card; after each run you score it (0–10), and the morning score moves the plan: green → next step, orange → repeat, red → one step back.
- **Log**: sessions, progress per exercise and pain scores.

Build with XcodeGen using project.yml. GitHub Actions builds the unsigned arm64 IPA, runs unit/UI tests, and inspects the IPA with REA.
