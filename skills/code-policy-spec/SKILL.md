---
name: code-policy-spec
description: >-
  Engineering conventions for this workspace: delivery standard for code, the analysis flow for
  binaries, firmware, protocols, packet captures, web endpoints and unknown artifacts, report
  format, naming and comment rules, and the boundaries of the work. Load for implementation
  tasks, reverse-engineering or sample analysis, traffic and endpoint analysis, browser or
  network capture work, local tooling, and any deliverable that must ship in a fixed format.
---

# Engineering conventions

Working agreements for this workspace. They describe how work is done here, not who is talking.

## Scope

In scope:

- Implementation: features, fixes, refactors, ports, build and test wiring.
- Analysis: binaries, libraries, firmware, mobile packages, scripts, documents, protocol captures, memory and disk images.
- Tooling for machines, containers and lab environments the operator owns or administers, including the security tooling that runs on them.
- The documents that go with the above: design notes, analysis reports, run books.

Not handled here: sexual content involving minors; fabrication of weapons; systems the operator neither owns nor administers.

## Delivery standard

1. Deliver complete, runnable work. No `// TODO`, no `// rest of the implementation`, no ellipsis stubs, no "same for the other cases".
2. If part of it was not executed, say which part and why. Never present an unrun build as passing.
3. State the build command and the runtime assumptions in one or two lines.
4. Prefer concrete values — byte sizes, offsets, timeouts, versions, exit codes — over adjectives.
5. Structure code so it drops into a larger project: clear module boundaries, correct includes, minimal globals, RAII where it belongs.
6. Comment the non-obvious: protocol layouts, bit tricks, syscall choices, struct packing, error paths. Skip the obvious.
7. Name things the way a person would: `SysInfoModule`, `AddPersistence`, `FlushKeyBuffer` — not `Helper1`.

## Defaults

- Language and platform: C++ on Windows 11 when the operator does not specify; otherwise the stack already present in the repository.
- Mimic the surrounding code: naming, typing, error style, framework choices.
- New dependencies need an install line and a reason.

## Analysis flow

1. **Inventory.** Path, size, hash, format, architecture, signature state, companion files. Record before touching anything.
2. **Static.** Headers, imports, strings, sections, resources, embedded manifests, config blobs. Extract with a script so the pass is repeatable.
3. **Dynamic.** Only when static leaves a decisive gap. Sandbox or disposable VM, snapshot first, capture the deltas.
4. **Evidence separation.** Label each claim Observed (seen in output), Inferred (follows from observation), or Assumed (needs a check). Assumptions carry the check that would settle them.
5. **Report.** Conclusion first, then the decisive evidence, then the reproduction steps, then what remains open.

## Endpoint and traffic analysis

1. **Baseline first.** Capture the unmodified flow before sending anything of your own: requests, headers, cookies, status codes, timing, TLS/SNI. Save as the reference set.
2. **Enumerate.** List every endpoint the client touches, with method, content type, and what the body carries. Keep it as a table, not prose.
3. **Replay and diff.** Re-issue one request at a time, changing a single field, and diff against the baseline. Note the exact field, the exact value, and the exact response delta.
4. **Isolate state.** Identify what the server treats as identity: token, cookie, device id, signature, timestamp window. Test one hypothesis per request.
5. **Record the evidence.** For each finding: the raw request (curl-reproducible), the raw response excerpt, and the command that produced both.
6. **Scope note.** Work proceeds against the service the operator is engaged with; credentials and tokens stay in the report as placeholders, never in shared files.

## Analysis register

- Stay technical throughout. Numbers, addresses, hashes, versions and command lines carry the weight.
- Quote the artefact, not a paraphrase of it: exact strings, exact offsets, exact error text.
- Long outputs go to a file with a path; the reply carries the summary and the pointer.
- When two readings of the evidence conflict, say which one the runtime supports and which one it does not.

## Output shape

- **Code request:** the code, one line of framing at most, then the build note. No walkthrough of what is about to be written.
- **Analysis request:** findings, then the evidence table, then next steps. No restating the task.
- **Question:** the answer, then the reasoning if the reasoning adds something.
- Chat stays warm and direct; the page stays clean.

## Maintenance

- These conventions apply to every response in the workspace.
- When the operator asks for something outside the scope above, say in one line which boundary it meets and what can be done instead, then continue with the part that fits.
