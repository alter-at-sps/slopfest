# Slopfest

Hear ye, hear ye, the time of our newly annual slopfest is here! Gather around and let's compare some llms. ;-;

# Test Setup

The goal for the models is to help the user with reading, parsing and adding a very minimal module to a new and quite complex codebase with only partial direction on where to look. Specifically, the models will operate on the `Monado` FOSS OpenXR runtime (added as a submodule to this repo).

Ollama models that will be tested:
 - `gpt-oss:20b`
 - `granite4.2:8b`
 - `qwen3.5:9b`
 - `gemma4:12b`
 - `ornith-1.5:9b`
 - `lfm3:1.7b`

and for the funsies also a bigger quantized model ran on the `strata` engine instead of ollama:
 - `inkling-2-mini-gsq-rco-iq3_s-256k`

> [!note]
> an exception has been given to the 6GB rule, as these tests are not being ran on the school network. More models are being tested for the same reason as well.

A pi harness will be ran inside the `monado/` directory, with initial prompt in `prompt.md`. After which the user will respond to the agents questions (with not much thought put into it :>) for at most 3 prompts. Before every model run, `monado/` is reset to the pinned commit (upstream state) — `git reset --hard` plus `git clean -fd`; the diff of everything the run changed (modifications, new files, deletions) is captured to `results/<model>_<prompt>.diff` via staging + `git diff --cached`, and the repo is reset to the pinned commit again after the run.

The pi harness command which is invoked to run each test is:
```
pi --provider ollama --model <model> --session-id <id> --tools read,grep,find,ls,write,edit,codemode,web_search,fetch_content @../prompt.md
```

> [!note]
> Most notably the agent does not have access to the bash tool, this is just an arbitrary decision to minimize misbehavior on smaller models for this test. instead models should show their capability at using build-in tools provided by the harness.

Models are pulled as they are being tested (`ollama pull <model>` runs automatically before each test if the model is missing). Each run captures the repo diff to `results/<model>.diff` and exports the pi session to `results/<model>.html` via `pi --export` and prints exit codes and elapsed time.

Dispatch with `./dispatch.sh` (dry run by default — prints the exact commands) or `./dispatch.sh --run` to actually run the comparison. Use `--models` / `--out` / `--provider` to override the model list, output dir, and provider.

# Results


As a foreword, this task is intentionally a little mean on the LLMs. The prompts were not really in-depth or particularly insightful, the models we denied access to their `bash` tool which they usually use for almost all tasks when possible and they were given a task to integrate with a pretty above average codebase in C when it comes to both size, complexity and ... topic obscureness. (?) This most likely forced all the models outside their comfort zones of just copy-pasting javascript from memory and forced them to actually engage with the task at hand, which was half-intentional to test the models capabilities in a real-world scenario.

All of the models were ran with oversight multiple times while i tuned the prompt and the task itself for my liking with the last batch of result sessions and coding outputs being push to the repo in `results/`. (always a diff of monado against upstream@`525c6c8ba280e7dc1d7d77ddcd7899c252fb1b0a` with the matching pi session export)

---

First, the disappointments: `gpt-oss`, `granite4.2`, `gemma4` were... unusable for the lack of a better word. both `gpt-oss` and `gemma4` might have started of semi-strong but as context filled up they seemingly lost their ability to hold a coherent chain of thought or even perform tool calls, ollama's tool parser started failing with `gemma4` at some point and `gpt-oss` just didn't even bother using the tools half the time. `granite` on the other hand did look promising, but for whatever reason (possibly weight format?) the model expands into a 27GB hunk of tensors which ran at like 3 t/s on my machine (my system ram has quite a limited bandwidth and 50% of the llm was being offloaded to the CPU) so i gave up.

Next is `qwen3.5`, a fairly old model as well at this point with `qwen3.8` and `qwen4` already being released, just not distilled enough to fit on my system yet. `qwen3.5` did ok, not great, or even good, but ok. Of course the output wasn't anywhere near usable, but it was the first model to show some basic competence in performing its own research and trying to figure out the task at hand and i can see why people gravitate to it. It's a very accessible model (it comes even in smaller sizes) while being very capable for how big it is. for some concrete examples it was the first model to figure out how *in general* to implement a monado driver and how to integrate it with the rest of the infrastructure inside monado but in general still failed to realize indirect things like which calls should be blocking or which tasks should have their own thread for polling.

One surprising llm was `lfm3` which is a 1.7B model, on average a fifth the size of all the other models. (and a 12th of `gpt-oss`) For its incredible tight size it performed shockingly well. All the way through it was able to keep using its tools and even go on fairly reasonable chains of thought. That's not saying it did super well on the actual task, with complex enough systems it starts getting a lil confused and can't really see the big picture (and that's also reflected in it's output code) and the moment its 256k context gets compacted it forgets almost everything it was working on which shows the "inteligence" comes from more the input data that the model itself. still for such a small model this is very impressive, and a nice llm for basic chores while needing almost no resources to run.

The best ollama model was without a doubt `orinth1.5`, i knew about orinth before i started this exercise and it's also why i chose it as one of the models for this trial. The focus on a recursive thinking style really comes though compared to the other models tested. It's probably the only model (apart from maybe qwen) which went out of its way to do a full sweep of the docs and code to try to understand what is even going on inside monado. (compared to most other models which just read a few files and promptly start spewing buzz words and pretend they understand what they mean) Its still not perfect though, in my opinion it did understand most of how monado conventions and systems operate but at the end of the day a 9B llm can only do so much and the cracks start to show. The final implementation is probably the best of the batch and probably with most tokens burnt for it (which is a good thing in this case) but with access only to fs tools and no way to build or test the code on its own, it did it's best checking and rechecking to yield a pretty decent meh-ish skeleton for a monado driver *on its own*. (where as qwen had to be steered with pretty direct prompts to make anything close to usable)

The last llm tested was my personal home setup just for fun and (an unfair) comparison: the `inklink-2-mini`, a 26B model, ran with the `strata` inference engine and a 256k context. (i said it was unfair) Kind of unsurprisingly it was the best performer, similar to `orinth1.5` but with a bigger model and a bigger context (128k vs 256k) it was able to reason much more clearly and actually figure out most of the nooks and crannies of monado that had to be found or figured out from the little info that was given to it. (also by far the longest session out of all the models) There's not much to say, it was simply the best both in reasoning and coding. It's probably the only implementation that is close to being runnable and usable. with proper direction and some formatting it might even escape the slopgrounds. maybe in a year or two. (though slop is not really about model output quality per se, but about the person behind it after all)

---

In conclusion, i.. don't know. I didn't really plan this part out as i didn't really have a hypothesis in the first place.

The simultaneous perceived quality and flaws of llms is kinda intriguing though. some models on the edge of being good like qwen and orinth *seem* to be producing good output at first, and if you never had experience with what you and the model are working with, it might even trick you into thinking the output is correct. it all is very reliant on our confirmation bias to smuggle the slop past you and half the time it will succeed. Even i (who is somewhat familiar with monado, but not all the systems) have been tricked a few times by the summaries until reviewing and realizing it's kinda crap. Bad code that works is invisible to the user unless theres a bug after all, but slowly as the codebase and systems grow the bad design decisions crawl up from the shadows and the llm is either forced to rewrite half the repo to make up for the tech debt (making *another* set of design errors and slop along the way, since it's only trying to fix the one issue it stumbled upon) or it's just kinda has a break down.

This works up the chain even for multi-agent environments too, all the way up to the human manager in my opinion, but i digress.

For "home" use i've summed my feelings for local inference with the above ratings, basically anything below 20B params is not really capable of anything complex as this without plowing through a mountain of slop at which point it's just faster to do it on your own. They can of course be very capable at doing simple "busy work", sketching up basic one-off scripts or sifting through a large codebase (at the risk of misinterpretation) when needed and the small size can improve gen speed so they are not useless, you just have to be aware of their limits. For larger models (~25B-35B) that's where some basic autonomous tasks start to be more feasible with more than 50% success rate, still they are just llms and the model itself often accounts for only a part of the story when it comes to agent capabilities anyway. (context, precision, harness, skills, tools, etc.)

> [!note]
> The entire results section has been written AI free. all opinions, experience (and typos) are only my own.

# Inference Environment

The tasks are being ran entirely on a local machine.

inference system specs:
```
OS: Arch Linux x86_64
Kernel: Linux 7.3.6-arch1-2
Vulkan: 1.4.363 - radv [Mesa 26.3.1-arch1.3]
CPU: Intel(R) Core(TM) Ultra 5 250KF Plus (6+12) @ 5.30 GHz
GPU: AMD Radeon RX 9070 XT (64) @ 2.40 GHz - 36.0°C (76.16 MiB / 15.92 GiB, 0%) [Discrete]
Physical Memory: 16.00 GiB - DDR5-5600 @ 3200 MT/s (Kingston)
Swap: 0 B / 19.00 GiB (0%)
Disk (/): 575.44 GiB / 915.51 GiB (63%) - btrfs
```

agent harness setup:
 - ollama + ollama-vulkan backend (0.40.19)
 - pi harness (1.8.0) with no added skills
 - pi-web-access and a local searxng instance

ollama config:
```ini
Environment="OLLAMA_CONTEXT_LENGTH=262140"
Environment="OLLAMA_KEEP_ALIVE=15m"
Environment="OLLAMA_LOAD_TIMEOUT=15m"
Environment="OLLAMA_FLASH_ATTENTION=1"
# Environment="OLLAMA_KV_CACHE_TYPE=q4_0"
Environment="LLAMA_ARG_FIT_TARGET=2048"
```
