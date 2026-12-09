![banner](docs/img/banner.png)

# 🔏 Sealed Calls

**A commit-reveal forecasting journal on the gno.land testnet.** Seal a probability on-chain before a question closes, reveal it afterwards, and get a Brier score once the question resolves. Nobody can copy your call, you can't rewrite it, and calls you hide are scored as the worst possible forecast.

| | |
|---|---|
| **Live app (gnoweb)** | https://onyx.testnets.gno.land/r/nym-brieffactory001/sealedcalls/v1 |
| **Realm path** | `gno.land/r/nym-brieffactory001/sealedcalls/v1` |
| **Chain** | onyx (`onyx-1`), RPC `https://rpc.onyx.testnets.gno.land:443` |
| **On-chain source** | https://onyx.testnets.gno.land/r/nym-brieffactory001/sealedcalls/v1$source |
| **Demo video** | [docs/demo.mp4](docs/demo.mp4) (about 2 minutes, captioned) |

> An earlier prototype of this realm is also on testnet at `gno.land/r/nym-brieffactory001/sealedcalls`. `v1` is the release (it fixes the forecaster count on the home page). Use `v1`.

## Why

Public forecasting records are easy to fake. People delete their misses, edit old posts, or only "reveal" the calls that came true. Prediction markets fix this with money, but most people just want to prove they're good at calling things without betting.

Sealed Calls makes a track record that can't be edited:

- **Hidden until close.** During the commit window only `sha256("sealedcalls:v1:<id>:<address>:<p>:<salt>")` is on-chain. Nobody can herd onto your number.
- **Bound to you.** Your address is inside the hash, so copying someone's commitment is useless: it would never verify for your address.
- **No cherry-picking.** A call that is sealed and never revealed is scored as 100% on the wrong side when the question is finalized, and shows up as 👻 *ghosted* on the leaderboard.
- **Proper scoring.** Every call gets a Brier score, which rewards calibration as well as being right, so a forecaster can't game it by always saying 99%.

## Screenshots

| While the commit window is open, only hashes are on-chain |
|---|
| ![While the commit window is open, only hashes are on-chain](docs/img/sealed.png) |

| After resolution: Brier scores, and the never-revealed call scored 1.0 |
|---|
| ![After resolution: Brier scores, and the never-revealed call scored 1.0](docs/img/scored.png) |

| Leaderboard ranked by edge over a coin flip |
|---|
| ![Leaderboard ranked by edge over a coin flip](docs/img/board.png) |

## Try it on testnet

1. Get a key and some testnet GNOT from the [faucet](https://faucet.gno.land) (or use the Adena wallet).
2. Open the [app](https://onyx.testnets.gno.land/r/nym-brieffactory001/sealedcalls/v1) and pick an open question, or ask your own with the **Ask a question** form.
3. Compute your commitment offline:
   ```bash
   scripts/seal.sh <question-id> <your-g1-address> <probability 0-100> <secret-salt>
   ```
   (or use the in-app [commitment calculator](https://onyx.testnets.gno.land/r/nym-brieffactory001/sealedcalls/v1:hash) for practice).
4. Seal it:
   ```bash
   gnokey maketx call -pkgpath gno.land/r/nym-brieffactory001/sealedcalls/v1 -func Commit \
     -args <id> -args <commitment> \
     -gas-fee 100000ugnot -gas-wanted 30000000 -broadcast \
     -chainid onyx-1 -remote https://rpc.onyx.testnets.gno.land:443 <your-key>
   ```
5. After the commit window, reveal with `-func Reveal -args <id> -args <p> -args <salt>`. The realm recomputes the hash and only accepts an exact match.
6. When the asker resolves the question, every revealed call is scored and the [leaderboard](https://onyx.testnets.gno.land/r/nym-brieffactory001/sealedcalls/v1:board) updates.

## How it works

```mermaid
sequenceDiagram
    participant A as Asker
    participant F as Forecaster
    participant R as sealedcalls realm
    A->>R: Ask(text, commitBlocks, revealBlocks)
    F->>R: Commit(id, sha256(prefix:id:addr:p:salt))
    Note over R: commit window closes (block height)
    F->>R: Reveal(id, p, salt)
    R->>R: recompute hash, must match
    A->>R: Resolve(id, YES/NO)
    R->>R: Brier score every revealed call
    Note over R: reveal window closes
    F->>R: Finalize(id) (anyone)
    R->>R: unrevealed calls scored 1.0 (ghosted)
```

### Lifecycle and rules

| Phase | Blocks | Allowed |
|---|---|---|
| Open | `created .. CommitUntil` | `Commit` (re-commit replaces your seal). The asker can't forecast on their own question. |
| Revealing | `CommitUntil+1 .. RevealUntil` | `Reveal`. `Resolve` by the asker (once). |
| Resolved | until `RevealUntil` | late `Reveal`s are scored immediately. |
| Final | after `RevealUntil`, via `Finalize` | nothing; ghosted calls are scored as 10000 bp. |

Windows are measured in block heights, not wall-clock time, so tests are deterministic and there is nothing to spoof. Onyx makes a block about every 3.8 s (≈ 950 blocks per hour, ≈ 22,800 per day).

### Scoring

Brier score in basis points: `(p − o)²` with `p` in 0..100 and `o` = 100 for YES, 0 for NO. 0 is perfect, 2500 is a coin flip, 10000 is the worst.

**Edge** = `2500 − Brier`, summed over all scored calls, ranks the leaderboard. A coin flip earns 0 per call, a perfect call +0.25, a confident miss −0.75. Forecasters with no scored calls are listed last.

### Public API

| Function | Kind | Description |
|---|---|---|
| `Ask(cur, text string, commitBlocks, revealBlocks int64) uint64` | crossing | open a yes/no question; caller resolves it |
| `Commit(cur, id uint64, commitment string)` | crossing | seal or re-seal a 64-hex sha256 commitment |
| `Reveal(cur, id uint64, prob int, salt string)` | crossing | open your seal after the commit window |
| `Resolve(cur, id uint64, outcome bool)` | crossing | asker only, after the commit window, once |
| `Finalize(cur, id uint64)` | crossing | anyone, after the reveal window; scores ghosted calls |
| `HashCall(id, addr, prob, salt) string` | read | the exact commitment the realm expects |
| `Brier(prob int, outcome bool) int64` | read | score helper |
| `GetStats(addr) Stats`, `QuestionCount() int` | read | scoreboard data |

### gnoweb pages (`Render`)

| Path | Page |
|---|---|
| `:` | home: counters, questions, top forecasters, recent activity, **Ask** form |
| `:q/<id>` | a question: timeline, sealed/revealed calls, crowd mean, Commit/Reveal forms, Resolve and Finalize buttons |
| `:board` | full leaderboard |
| `:hash?id=&addr=&p=&salt=` | commitment calculator with a one-click "Seal it on-chain" transaction link |
| `:about` | rules and scoring |

All user text is passed through `gno.land/p/nt/markdown/sanitize/v0` before it is rendered.

### State

- `questions`: `avl.Tree` of zero-padded id → `*Question` (text, author, windows, outcome, per-forecaster `avl.Tree` of `*Forecast`, insertion order).
- `stats`: `avl.Tree` of address → `*Stats` (sealed, revealed, scored, ghosted, Brier sum, edge sum, questions asked). Scores are updated incrementally on `Reveal`, `Resolve` and `Finalize`, so rendering the leaderboard never re-scores history.

## Run and test locally

Requires the gno toolchain matching onyx (`v1.8.1-rc.1`).

```bash
# toolchain (prebuilt binaries)
for b in gno gnokey gnodev; do
  curl -sSLo $b https://github.com/gnolang/gno/releases/download/v1.8.1-rc.1/${b}_linux_amd64 && chmod +x $b
done
git clone --depth 1 --branch v1.8.1-rc.1 https://github.com/gnolang/gno gno-src
export GNOROOT=$PWD/gno-src

cd realm
gno test -v .      # unit tests: lifecycle, tampering, windows, scoring, rendering
gno lint .
gnodev local .     # local node + gnoweb on http://127.0.0.1:8888/r/nym-brieffactory001/sealedcalls/v1
```

The tests cover: the full ask → seal → reveal → resolve → finalize lifecycle, wrong-probability and wrong-salt reveals, reveals before and after the windows, resolving early or by a non-author, the author trying to forecast, re-sealing, late reveals after resolution, ghost scoring, input validation, leaderboard order and every Render route.

## Deploy

```bash
gnokey maketx addpkg -pkgdir realm -pkgpath gno.land/r/<your-namespace>/sealedcalls \
  -gas-fee 100000ugnot -gas-wanted 90000000 -broadcast \
  -chainid onyx-1 -remote https://rpc.onyx.testnets.gno.land:443 <key>
```

Onyx parks new packages until its package approver enables them (in our deploys this took one to two minutes). Check with `gnokey query vm/qpkgmeta_json --data gno.land/r/<ns>/sealedcalls`.

## Limits and next steps

- The asker is trusted to resolve honestly. Next: optional multi-resolver questions (2-of-3) and a dispute window.
- Commitments are computed client-side; the calculator page is a convenience and shows a warning because the gnoweb server sees the salt.
- Ideas: calibration chart per forecaster, question categories, importing questions from other realms.

## Layout

```
realm/
  gnomod.toml            module gno.land/r/nym-brieffactory001/sealedcalls/v1
  sealedcalls.gno        state + crossing API + scoring
  render.gno             gnoweb pages
  sealedcalls_test.gno   tests
scripts/seal.sh          offline commitment helper
```

## License

MIT © Brief Factory. Built for the Gnome Tavern hackathon with AI-assisted tooling.
