# Feature docs

How each user-facing feature behaves, written from the user's side.

## Conventions

- One file per feature, named after it: `picker.md`, `search.md`, `skin-tones.md`, `frequent.md`.
- Cover what the user does, what they see, the limits (sizes, counts, timeouts), and known compositor differences.
- Link to the matching [code doc](../code/README.md) for implementation details.
- Update the doc in the same commit that changes the behavior.

## Index

- [picker.md](picker.md) — Islands popup layout, controls, Recent cap, themes, and compositor geometry.
- [skin-tones.md](skin-tones.md) — Global skin-tone selector row, keyboard/mouse rules, persistence, and usage merging.
