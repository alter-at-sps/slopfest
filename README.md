The time of our newly anual sloppetitions are here! ;-;

# Tests and Results

The task at hand will be more collaborative than automonous, the goal is to help the user with reading, parsing and extending a new codebase with only partial direction on where to look. Tasks operate on the `Monado` FOSS OpenXR runtime (added as a submodule to this repo).

Models that will be tested:
 - `gpt-oss:20b` (bigger, but older)
 - `granite4.2:8b`
 - `qwen3.5:9b`
 - `gemma4:12b`
 - `ornith-1.5:9b`
 - `lfm3:1.7b`

> [!note]
> an exception has been given to the 6GB rule, as this is not running on the school network.

Prompts live in `prompts/` and are executed in sorted order (`00_plan.md` then `01_code.md`). The pi harness command which is invoked to run each test is:

```
pi --provider ollama --model <model> --session-id <id> -p --tools read,grep,find,ls,write,edit,codemode @../prompts/<prompt>.md
```

(`-p` runs non-interactively so the run is scriptable and its output can be captured to a log; `<model>` is one of the models listed above. Tools are kept minimal: no `bash`, so models cannot run commands outside the repo or install anything globally. `write`/`edit` are enabled because `01_code.md` asks for an implementation.)

The pi harness runs inside the `monado/` directory, with prompts at `../prompts/...`. Before every prompt is run, `monado/` is reset to the pinned commit (upstream state) — `git reset --hard` plus `git clean -fd`; the diff of everything the run changed (modifications, new files, deletions) is captured to `results/<model>_<prompt>.diff` via staging + `git diff --cached`, and the repo is reset to the pinned commit again after the run. Each model runs each prompt in order, so 8 runs happen in total (4 models × 2 prompts). Sessions are created with deterministic `--session-id`s (`sloppetition-<model>-<prompt>`); any session with the same id from a previous run is deleted first, so reruns start fresh rather than resuming the previous transcript.

Models are pulled as they are being tested (`ollama pull <model>` runs automatically before each test if the model is missing). Each run captures stdout/stderr to `results/<model>.log`, then exports the session to `results/<model>.html` via `pi --export` and prints exit codes (plan / implementation), elapsed time and the diff path.

Dispatch with `./dispatch.sh` (dry run by default — prints the exact commands) or `./dispatch.sh --run` to actually run the comparison. Use `--models` / `--out` / `--provider` to override the model list, output dir, and provider.

# Inference Environment

The tasks are being ran entirely on a local machine with a basic pi harness.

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
