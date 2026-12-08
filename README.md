<div align="center">

# 🧶 navloom

**Record a mobile app once. Replay it forever. Know every screen it has.**

Drive, record and replay **Android** and **iOS** apps from the terminal, by *component*, never by pixel.<br>
Built for AI agents (Claude Code, Cursor) and for people who are tired of flaky UI scripts.

![bash](https://img.shields.io/badge/bash-3.2%2B-4EAA25?logo=gnubash&logoColor=white)
![awk](https://img.shields.io/badge/awk-BWK%20%7C%20gawk-555)
![jq](https://img.shields.io/badge/jq-1.6%2B-0A6E8A)
![Android](https://img.shields.io/badge/Android-adb-3DDC84?logo=android&logoColor=white)
![iOS](https://img.shields.io/badge/iOS-Simulator-000?logo=apple&logoColor=white)
![no python](https://img.shields.io/badge/python-not%20needed-lightgrey)
![license](https://img.shields.io/badge/license-MIT-blue)

</div>

---

```text
$ navloom rec start --name "check history"
GRAVANDO "check history" (agente): abrir o app do zero  →  TELA painel [NOVA]  "PAINEL"
$ navloom tap "HISTÓRICO"
painel (tap "HISTÓRICO")  →  TELA historico [NOVA]  "HISTÓRICO"
$ navloom scroll down
historico (rolar down)  →  TELA historico  "HISTÓRICO"
$ navloom back
historico (voltar)  →  TELA painel  "PAINEL"
$ navloom rec stop
FIM: 4 passos. Roteiro: flows/20261208-161027-check-history.md

$ navloom replay 20261208-161027-check-history
  [1/4] launch → painel
  [2/4] tap "HISTÓRICO" → historico
  [3/4] scroll "down" → historico
  [4/4] back → painel
REFEITO: 4 passos em 9s, terminou em painel
```

> The CLI talks Portuguese (pt-BR) for now. The code, the file formats and this page are in English.

## ✨ Why navloom

| | |
|---|---|
| 🎯 **Components, not pixels** | Every tap is stored as *the button "Medir agora"*, with its key, resource-id, tree path and ancestor classes. Replay finds it again on another screen size, after a layout change, or below a scroll. |
| 🧭 **It knows where it is** | Each capture is recognized as a known screen (Jaccard over a structural signature, gated by header and activity) or born as a new one. The tool keeps a graph of screens and the actions between them, so `navloom goto ajustes` walks there by itself. |
| 🎬 **Three ways to record** | The **agent** navigates and records; a **person** uses the phone and every touch is turned into steps; **replay** checks every screen and stops at the first divergence. |
| 📱 **Android and iOS** | Android over `adb` + `uiautomator`. iOS through a small XCUITest agent of its own (no Appium, no WebDriverAgent, no idb). Same commands, same files. |
| 📄 **Docs as a side effect** | One Markdown file per screen (YAML front matter + readable body + screenshot), one per flow, and a `MAP.md` with a mermaid graph. Diff-friendly, fit for git. |
| 🪶 **Tiny and dependency-free** | About 1.8k lines of bash, awk and jq. Nothing to `pip install`, nothing running in the background. |
| 🔐 **Secrets stay secrets** | Password fields are recorded by *name* (`--secret-env APP_PASSWORD`); the value never lands in a file. |

## 🚀 Quick start

```sh
git clone https://github.com/madmax-dev-br/nav-loom-cli && cd nav-loom-cli
./install.sh --claude          # navloom in ~/.local/bin, skills in ~/.cursor/skills and ~/.claude/skills

navloom devices                                   # emulators, phones, booted simulators
navloom init --device emulator-5554 --app com.example.app --map docs/screens
navloom observe                                   # what is on screen, what is clickable, where it leads
```

```text
TELA painel  "PAINEL"
  activity=Main  tipo=screen  teclado=não
CLICÁVEIS (? = não explorado, → = destino conhecido):
  e17  item   "Medir agora" (1 de 3 itens parecidos) → medicao
  e20  tab    "PAINEL" ?
  e21  tab    "HISTÓRICO" → historico
  e22  tab    "AJUSTES" ?
ROLAGEM:  e1 lista vertical
TEXTO (não clicável): PAINEL | GÁS RESTANTE · FAIXA 80% | ACABA EM | …
```

## 🎥 The three recordings

```mermaid
flowchart LR
  A["🤖 agent<br/>navloom rec start"] --> F[("flows/&lt;id&gt;.json<br/>+ .md")]
  P["🙋 person<br/>navloom watch start"] --> F
  F --> R["🔁 navloom replay"]
  A --> M[("screens/*.md<br/>MAP.md")]
  P --> M
  R --> M
```

### 🤖 Agent recording

The agent (or you) drives the app with plain commands. Every step lands in the flow with its source and destination screens.

```sh
navloom rec start --name "change the cylinder"
navloom tap "Troquei o botijão"            # by label, eN, #resource-id or x,y
navloom type "E-mail" "ana@test.com" --clear --submit
navloom type "Senha" --secret-env APP_PASSWORD
navloom scroll down --in e20               # inside a given container
navloom swipe left                         # carousel / pager
navloom tap "Item" --long                  # --double works too
navloom back
navloom rec stop
```

### 🙋 Person recording (Android)

You use the phone at your own pace. navloom restarts the app from zero, listens to the raw touchscreen (`getevent`) and keeps three staggered workers capturing the UI tree. When you stop, it rebuilds the flow offline:

- taps, long presses and double taps,
- scrolls and drags, with direction, distance and speed in screen fractions,
- pinches, back and home keys, edge-swipe back,
- each gesture tied to the component under the finger, as the screen was *before* the touch.

```sh
navloom watch start --name "how Ana pays a bill"
# ... use the phone ...
navloom watch stop
```

```text
  [1] abriu o app -> painel
  [2] painel tap AJUSTES -> ajustes
  [3] ajustes scroll down -> ajustes
  [4] ajustes scroll up -> ajustes
  [5] ajustes tap HISTÓRICO -> historico
  [6] historico drag right -> historico
  [7] historico tap PAINEL -> painel
```

### 🔁 Replay

```sh
navloom replay <flow-id>            # from scratch, screen checked at every step
navloom replay <flow-id> --from 7   # resume
```

The component is looked up by key → resource-id + label → resource-id → tree path of the same kind → label → list group. Pixel coordinates are a last resort, used only when no component was ever under the finger. Scrolls are replayed in screen fractions, so they work on any resolution.

## 🍎 iOS

navloom ships a tiny XCUITest "agent" (`ios/`), a UI test that never ends. It reads commands from a folder the Simulator shares with the Mac and writes back the accessibility tree in the same shape the Android parser reads.

```sh
navloom init --device <simulator-udid> --app com.example.app   # builds and starts the agent the first time
navloom ios-agent status | stop | rebuild
```

| | Android | iOS Simulator |
|---|---|---|
| observe / tap / long / double / type | ✅ | ✅ |
| scroll / swipe / back | ✅ | ✅ (back = edge swipe) |
| agent recording + replay | ✅ | ✅ |
| person recording | ✅ | 🚧 not yet |
| pinch replay | ❌ (adb has no two-finger gesture) | ❌ |

Needs Xcode. The agent builds into `~/.navloom/ios/build`.

## 🧩 Agent skills

Three skills sit on top of the CLI, for Claude Code and Cursor:

| skill | what it is for |
|---|---|
| [`navloom-record-agent`](skills/navloom-record-agent/SKILL.md) | The agent navigates the app (observe, tap, type, scroll) and records a replayable flow, plus one file per screen. |
| [`navloom-record-user`](skills/navloom-record-user/SKILL.md) | A person uses the phone and the tool records what they do. The app always starts from zero. |
| [`navloom-replay`](skills/navloom-replay/SKILL.md) | Replays a recorded flow on its own, checking each screen and stopping at the first divergence. |

```sh
./install.sh                    # skills in ~/.cursor/skills
./install.sh --claude           # also ~/.claude/skills
./install.sh --project ../app   # skills inside one project
```

## 🗺️ What you get on disk

```text
docs/screens/
├── MAP.md                 # screen table + mermaid graph of the whole app
├── screens.tsv            # id, kind, activity, header, name, visits
├── edges.tsv              # from, action, key, label, to, count
├── screens/
│   ├── painel.md          # YAML front matter + Markdown: clickables, scrolls, texts, exits, how to get here
│   ├── painel.jpg
│   └── painel.sig         # recognition signature
└── flows/
    ├── 20261208-161027-check-history.json   # one step per line
    └── 20261208-161027-check-history.md     # numbered, human-readable script
```

A flow step:

```json
{"n": 5, "from": "painel", "action": "tap", "via": "HISTÓRICO", "key": "button:histórico", "to": "historico",
 "target": {"key": "button:histórico", "label": "HISTÓRICO", "kind": "tab", "path": "0/0/0/0/0/0/4/1", "tree": "View/View/View/View"}}
{"n": 7, "from": "ajustes", "action": "scroll", "to": "ajustes", "start": [0.5, 0.8], "end": [0.5, 0.2], "ms": 400, "dir": "down",
 "in": {"key": "scroll:lista vertical", "kind": "scroll", "path": "0/0/0/0/0/0/1"}}
```

And the same flow, as a person reads it:

```markdown
1. Abrir o app do zero → **PAINEL**
2. Em **PAINEL**, tocar "HISTÓRICO" (tab, árvore 0/0/0/0/0/0/4/1) → **HISTÓRICO**
3. Em **HISTÓRICO**, rolar para baixo, de (50%, 80%) a (50%, 20%) da tela em 400 ms
4. Em **HISTÓRICO**, voltar → **PAINEL**
```

## ⚙️ How it works

| piece | file | job |
|---|---|---|
| screen reading | `lib/parse.awk` | Turns one capture into elements: kind, label, stable key, resource-id, tree path, ancestors. Finds the header, bottom tab bars, look-alike list rows and the signature. |
| recognition | `lib/identify.awk` | Jaccard similarity between signatures, gated by activity and header. A scroll keeps the screen, and its scrolled look is remembered as a variant. |
| component under the finger | `lib/find.awk`, `lib/build.awk` | The actionable element drawn on top (later and deeper in the tree), with a reach of 4% of the width. |
| touches | `lib/gestures.awk` | `getevent -lt` (multitouch protocol B) → gestures with positions, times and a second finger, on the wall clock. |
| person recording | `lib/build.awk` | After the session, ties each gesture to the capture before it and to its destination. Every capture counts as a time window, not a single instant, so a slow `uiautomator` never misplaces a step. |
| documents | `lib/screen-md.awk`, `lib/flow-md.jq` | Screen and flow Markdown with YAML front matter. |
| iOS | `ios/NavloomAgent/Agent.swift` | XCUITest command server: `tree`, `tap`, `swipe`, `text`, `launch`, `shot`… |

## 📋 Requirements

- `bash` 3.2+, `awk`, `jq`. macOS ships all three; on Linux, install `jq`.
- **Android:** `adb` (SDK platform-tools) and an emulator or a phone with USB debugging on.
- **iOS:** Xcode with a booted Simulator.

## 🧪 Tests

```sh
tests/run.sh
```

The tests run offline. They cover the awk pieces on real Android captures and the whole CLI against a fake `adb` (`tests/fake-adb`). `tests/inject-touches.sh` writes real touchscreen events into an emulator (root) to test person recording end to end.

---

<div align="center">
Made with bash, awk, jq and a lot of <code>uiautomator dump</code>. 🧶<br>
<a href="LICENSE">MIT License</a>
</div>
