# Tips and tricks

Habits that save debugging time. Symptom-first help is in `skills/luau/references/pitfalls.md`.

## Language

- `if a then b else c` is an expression. It replaces `a and b or c`, which breaks when `b` is false or nil.
- Backtick strings interpolate: `` `{player.Name} has {coins}` ``.
- `for key, value in t do` needs no `pairs`. `continue` skips to the next pass.
- `table.clone` is shallow and `table.freeze` is shallow. Deep copies need `TableUtil.deepCopy`.
- `table.create(n)` preallocates when the size is known.
- `x ~= x` is true only for NaN. Reject NaN and infinity from clients before doing math with them.
- `%` follows floor division, so `-1 % 5` is `4`. Handy for wrapping indexes: `(index % count) + 1`.
- `select("#", ...)` counts varargs including nils; `table.pack` keeps the count in `.n`.
- `error(message, 2)` points the error at the caller, which is the useful line for argument checks.

## Time

| Need | Use |
| --- | --- |
| Measure durations and cooldowns | `os.clock()` |
| Calendar time, daily rewards | `os.time()` (UTC seconds) |
| A clock both client and server agree on | `workspace:GetServerTimeNow()` |

For a shared countdown, set one attribute with the end time and let each client compute what remains. That replaces a remote every second.

## Instances

- Set `Parent` last, after the other properties.
- Server code checks with `FindFirstChild`; client code uses `WaitForChild` for replicated things.
- Attributes hold simple state without ValueObjects and replicate from server to client.
- A CollectionService tag plus one script beats a copied script inside every part (`TagBinder`).
- `Destroy()` disconnects the instance's connections. `Parent = nil` does not.
- Handle players and characters that already exist: connect the event, then loop over what is there.

## Networking

- Send intent ("swing at this"), not results ("deal 25 damage").
- Rate limit and validate every remote (`RemoteHandler`).
- Play feedback on the client immediately; let the server confirm the outcome.
- `UnreliableRemoteEvent` suits frequent cosmetic updates that may drop.
- State that late joiners need belongs in attributes or instances, not in a one-time remote.

## Physics and movement

- Unanchored NPCs stutter less when the server owns them: `root:SetNetworkOwner(nil)`.
- `Humanoid:MoveTo` gives up after 8 seconds. Call it again for long walks.
- `Touched` fires for every part and contact. Debounce per player, or query a zone with `GetPartBoundsInBox`.
- Tween anchored parts on the client for smooth motion; keep the authoritative state on the server.

## Performance

- Profile before optimizing: MicroProfiler (Ctrl+F6), with `debug.profilebegin("name")` and `debug.profileend()`.
- Connect to events instead of polling in loops.
- Cache services, and references you use every frame.
- Pool objects you create many times per second (`ObjectPool`).
- `--!native` helps math-heavy server code. It does not speed up time spent inside engine calls.

## Studio

- Test with two players (Test tab, Start server) before trusting anything networked.
- Run a one-off edit in the command bar inside a `ChangeHistoryService` recording, so one undo reverts it.
- `warn` with a `[System]` prefix makes the Output filterable.
- Keep secrets and server rules in `ServerScriptService` or `ServerStorage`; clients can read everything in `ReplicatedStorage`.
