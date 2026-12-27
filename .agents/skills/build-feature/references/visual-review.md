# Visual review

Apply this when the change affects what a player sees, including camera response, movement, UI, animation, lighting and transitions. Pure data or audio changes with no visible effect can skip capture. A screenshot cannot verify sound.

## Reproduce the change

The coordinator names the scenario and visible success condition. The implementer supplies the launch path, starting state and any safe fixture. The test writer records the result locally before code review. If the test writer is unavailable, the coordinator captures it. Keep product files unchanged during capture. Use isolated test data and record only the game.

| Change | Useful evidence |
| --- | --- |
| Static state, layout or asset | Screenshots at the actual play distance or viewport. Match the baseline and changed view when the old build exists. Include the affected state, such as a menu open at the screen edge. |
| Motion, timing or input | A short clip or ordered frames showing the lead-in, action and recovery. For a redirect, include the old approach, new command and eventual destination. |
| Resize, rotation or camera | Show the same target before and after the change. Include the problem size or orientation and the action immediately following it. Distinguish desktop emulation from a physical device. |

Use the Mobile renderer with optional enhancements off for the baseline. Compare enhancements when relevant. Pick the smallest set of views that exposes the risk. Record build or working-tree state, platform, renderer, viewport, scene, starting state, inputs and any seed needed for a repeat. For a new feature with no prior version, show the setup and outcome in the same build.

## Capture

Prefer the project's existing capture or replay tools. Otherwise take game-window screenshots or a real-time game-only recording. For a scripted scenario, [Godot Movie Maker](https://docs.godotengine.org/en/stable/tutorials/animation/creating_movies.html) can produce an AVI or numbered PNG frames. Check the installed executable's [command-line options](https://docs.godotengine.org/en/stable/tutorials/editor/command_line_tutorial.html) first. For example, replace these paths with an existing project, a scene that exercises the change and a fresh output directory.

```text
godot --path "<project-dir>" --scene "res://<scenario>.tscn" --rendering-method mobile --write-movie "<output-dir>/review.avi" --fixed-fps 30 --quit-after 150
```

This example requests five seconds of simulated action. Use `review.png` instead for a bounded frame sequence. Adjust the frame rate and duration to the event, especially for fast attacks. The command records what the scene does. It does not generate input. If the scene requires manual interaction, drive it in a real-time session. Avoid headless mode for visual evidence. Fixed-rate movie output cannot establish real frame pacing, input latency or device performance.

Use a unique persistent local folder outside the game project for review media. Avoid overwriting earlier evidence or importing captures as game assets. Share only relevant, sanitized files within the authorized review scope. Keep original media local unless the user authorizes sharing. Provide a local link in the handoff.

## Inspect and close

1. Open the output. Verify the scene loaded, the action happened and the critical states are visible. Replace blank, clipped or irrelevant recordings. When video playback is unavailable, inspect representative decoded frames spanning the action and label the limits of that evidence.
2. The Codex reviewer inspects the actual captures against the expected result. In prototype mode the coordinator performs this check. For asset work use the relevant designer instructions and [Visual Design](../../../../skills/visual-design/SKILL.md). Look for occlusion, incorrect scale, clipped controls, unreadable attack cues, misleading feedback and discontinuities relevant to this feature.
3. Cite the file and frame, timestamp or screen region for a finding. Give the expected and observed behavior, impact and reproduction. Send confirmed issues to the owner. After any fix affecting the view, repeat the same scenario and inspect fresh evidence before reporting success.
4. Link representative final evidence and state what each capture demonstrates. For any missing or unviewable evidence, mark the affected check `not_checked`, explain why and give the exact remaining check. A required visual check stays open. Never substitute a mockup, a successful launch or a code inspection for a rendered result.
