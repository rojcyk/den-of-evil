# Testing Den of Evil in Godot 4

Pick the cheapest check that can actually fail for the defect in question. Add a check at a second level when the risk lies in the connection between systems. The examples below apply only to features in scope. Use the project's versions, tuning values and supported controls.

## Choose the evidence

| Question | Exercise | Observe |
| --- | --- | --- |
| Is the rule correct? | Run the simulation with small fixtures and explicit actions. Test the boundary on both sides. | Public state and events, including effects that must never occur. |
| Do systems work together? | Instantiate the relevant scene or small map. Exercise real scene wiring, input, timers, transitions and teardown. | Which action won, affected objects, event order and count, and what remains after leaving and re-entering. |
| Can the player operate it? | Use a rendered build on the relevant layout and device. Repeat the goal with the supported gestures. | Actual hit targets, camera framing, legibility, latency, gestures consumed by UI and ability to recover. |
| Does the player understand it? | Give a representative player a goal without explaining the controls. Record the first attempt before offering help. | What they tried, where they hesitated and what they thought happened. Keep observations separate from interpretation. |
| Did the change affect performance? | Compare the same scene, build configuration, camera route, settings and hardware before and after. Warm up and repeat. | Frame-time distribution and spikes, physics cost and resource growth across repeated loads. Report measurements and any stated budget. |

Use [Factorio's small-map integration tests](https://www.factorio.com/blog/post/fff-60) to isolate world interactions. Follow [Riot's automated gameplay testing](https://www.riotgames.com/en/news/automated-testing-league-legends) by issuing real commands and inspecting consequences. Keep startup checks distinct from functional assertions. For human playtests, apply [Steve Bromley's guidance on observer bias](https://www.stevebromley.com/blog/2014/07/09/dont-playtest-your-game/). An agent's walkthrough cannot establish what a first-time player understands.

## Performance budgets

Use the [game's frame rate targets](../../../../docs/graphics.md#frame-rate-targets). Check the stable 60 FPS minimum on Windows, macOS and iOS. On Windows and macOS also check the stable 120 FPS goal. Evaluate each against its own frame interval (1000 divided by FPS, approximately 16.67 ms and 8.33 ms respectively).

1. **Record the test setup.** Identify the device, active display refresh rate, viewport, resolution and quality settings. Use a display running at 120 Hz or higher to check 120 FPS presentation. If the test display or an external cap prevents verification, mark that target `not_checked` and explain the limitation. Flag a cap imposed by the game itself if it prevents reaching the target. Keep the simulation step unchanged.
2. **Choose repeatable scenes.** Use representative workloads such as a crowded fight with drops, a traversal route through a busy settlement and repeated dungeon entry and exit. Specify actor and effect counts, player inputs, camera, seed and duration. Measure loading separately from steady play. A prototype can identify risks without defining a shipping budget.
3. **Measure a baseline before changing the feature.** Use a release-like build on each available target with the Mobile renderer and optional enhancements off. Record build, device, resolution, frame cap and sync settings. Warm up and repeat the same route. Include a sustained run on physical iOS hardware to expose thermal throttling. Measure the changed build under the same conditions. Compare enhanced settings separately. Disable recording, fixed movie FPS and intrusive instrumentation during timing runs.
4. **Inspect slow frames and memory.** Report median, 95th and 99th percentile frame times, missed frame deadlines and the worst spikes with their triggers. Track peak memory and whether usage recovers across repeated visits. Distinguish frame presentation intervals from active CPU and GPU work. Profile bottlenecks in separate runs using the [Godot profiler](https://docs.godotengine.org/en/stable/tutorials/scripting/debug/the_profiler.html) or [Apple Instruments](https://developer.apple.com/documentation/xcode/analyzing-the-performance-of-your-metal-app). CPU and GPU work can overlap. Do not add their durations or infer spare capacity from capped FPS.
5. **Assess sustained performance.** Report the 60 FPS minimum and the applicable desktop goal separately. Identify recurring late frames, consecutive misses and sustained drops, even when average FPS is high. A steady 90 FPS desktop run clears the minimum but misses the desktop goal. Distinguish an existing shortfall from a new regression. Do not invent tolerances for missed frames, mandatory headroom or memory limits.

Report baseline, new measurement, difference and applicable limit for each measured case. Repeat noisy comparisons before attributing a regression. If a target device or baseline is missing, name the gap. A desktop window at phone dimensions cannot demonstrate iPhone performance. See [visual review](visual-review.md) for recording runs.

## Game feel

The user decides whether the result feels right. Run available checks first. For example, measure the delay between a command and the first visible response when a rendered build is available. Compare the simulation's hit tick to the animation contact and sound onset. Name the evidence you actually have. A simulation trace alone says nothing about display or speaker latency.

When tuning feedback, [isolate the layers](https://www.youtube.com/watch?v=Fy0aCDmgnxg&t=514s). Repeat the same action from the same state and camera at normal speed. Use existing switches or matched recordings to compare the baseline, the cue in question and the combined result. For example, mute the impact or remove the dust while keeping the swing identical. Check what still communicates the result and whether the next action stays clear on rapid repeats. Confirm timing and outcomes stay the same. Use the separate performance run to judge cost. A comparison needs no new settings menu.

For a perceptible change, give the user one short scenario in the handoff. For example, “At the training target, make a single heavy attack, then attack twice in quick succession. How does the recovery between swings feel?” Adapt the starting point to the playable build. If the build is unavailable, state what needs to exist first. Keep feedback pending until the user supplies it. A preference is not a failed regression test.

## A reproducible interruption test

For the interaction rules in `docs/navigation.md` and `docs/interactions.md`, build a short walk to a chest with a single legal approach and add an alternate destination. Use an existing interaction target with the same contract if appropriate.

1. **Control.** Start outside range and request Open. Confirm an approach begins, no opening occurs early, and one opening occurs on valid arrival. Capture the arrival tick.
2. **Interruption.** Reset. Send the same command, then redirect between tile centers before arrival. Confirm the new destination wins and the old action stops being pending immediately. Advance past the control's arrival and the new route's completion with a bounded timeout. Assert zero openings, no pickup or reward from that canceled action and a legal final tile.
3. **Recovery.** Request Open again and verify exactly one successful opening. This catches a fix that disables the interaction permanently.
4. **Variation.** If the change spans timing, repeat at a different render cadence while issuing commands on the same simulation ticks. If it spans doors, compare unlocked passage with stopping on the near side of a locked door. Keep each variant independently reproducible.

Record the build, map or fixture, initial state, seed when relevant, ordered commands with tick numbers, expected outcome and first divergent tick. Minimize a failure to the shortest repeatable sequence and retain it as a regression case.

## Control time, inputs and state

- Use fixed simulation steps for gameplay time. Advance to a known tick or wait for a specific event with a finite timeout. Place observers before the action. Catch both missing and duplicate events. Avoid sleeps and frame counts tied to rendering. See [physics processing](https://docs.godotengine.org/en/stable/tutorials/physics/physics_introduction.html).
- Use a local seeded random source when the feature supports one. Record the engine version and starting state. Compare legal outcomes and invariants where ordering or tie-breaking is unspecified. A seed alone cannot ensure identical physics across machines.
- Start each case with clean nodes, input state, timers, pause state, globals and isolated temporary saves. Release synthetic inputs, disconnect listeners and allow queued frees to complete. Never overwrite a player's profile. Repeat in isolation and in the suite to detect leaked state.
- Exercise command mapping separately from command execution. A synthesized tap can test routing. Confirm physical touch, sound quality, visual readability and device performance on appropriate hardware. Distinguish emulation, an actual device run and a human playtest.

## Select relevant risks

| Changed system | Useful checks |
| --- | --- |
| Grid and movement | Rotate an irregular footprint and its approach points. Try blocked diagonals, separate bridge surfaces and an NPC entering the route. Running and the character collision override must still respect walls and locked boundaries. |
| Combat and pause | Replace an attack just before and just after resolution. Preserve a resolved hit. Check costs, cooldown and death events occur once. Open Settings across a pending event, then resume. Inventory keeps time running. [Signals can still fire while paused](https://docs.godotengine.org/en/stable/tutorials/scripting/pausing_games.html). |
| Loot and saves | Drop onto an occupied ground slot. Preserve the existing drop, keep one object per tile and accept any equally near valid destination. Check conservation on rejected transfers and, where supported, across save and reload. |
| Input and camera | Compare click and tap on the same target. Release a camera gesture or select a menu action without walking. Resize a narrow Windows or macOS window and rotate iOS both ways mid-action. Check selection and pending state. |
| Feedback and cost | Compare the Mobile renderer baseline to available enhancements, or mute audio during a fight. Compare confirmed hits, timing and drops. Check missing or repeated cues with real output. For performance use the [Godot profiler](https://docs.godotengine.org/en/stable/tutorials/scripting/debug/the_profiler.html) and relevant physical devices. |

## Run and interpret checks

Find `project.godot`, the installed engine, CI commands and the existing runner first. Use the project's runner and conventions. For example, an existing [GdUnit4 scene runner](https://godot-gdunit-labs.github.io/gdUnit4/latest/advanced_testing/sceneRunner/) can drive scenes and input. This workflow requires no particular add-on. If no runner exists, prefer a small compatible test script when it can exercise the feature without introducing a framework.

These [Godot CLI](https://docs.godotengine.org/en/stable/tutorials/editor/command_line_tutorial.html) examples use placeholders. Resolve the actual executable and paths and check supported flags before running.

```text
<editor> --headless --path <project-directory> --import
<godot> --headless --path <project-directory> --script res://<existing-test-entrypoint>.gd
```

Import only when necessary. It prepares resources. A script entry point must be executable by the engine, such as a test runner extending `SceneTree`. For a custom runner, report the executed cases and [quit with a failing exit code](https://docs.godotengine.org/en/stable/classes/class_scenetree.html#class-scenetree-method-quit) on failure. Check both exit status and output for script errors, skipped tests or missing cases. Headless mode uses dummy audio and cannot establish rendered or audible results.

When a required check cannot run, mark it `not_checked`. Give the missing prerequisite and a concrete setup, action and expected observation. A suggested procedure is distinct from a result.
