# 0005: Keep human characters apart from pets

- Status: Accepted
- Date: 2026-12-29

## Context

Every character was an animal on four legs, made by one rig and one shader, with toys such as yarn and a plush fish. Nezha is the first human character, and more may follow. People stand upright, have hands and a face that shows a mood, and play other games.

## Decision

A person is a kind of character of its own (`person`), beside the animals. It has its own shapes (`Person`), moves, faces and games (`Moves`) and its own shader. What decides *when* something happens is shared: the overlay, the follower and the springs of the animator. In the settings, people are in the same list as the kinds of pets, but have their own items, and their own texts where the words differ (keys that end in `.person`).

## Consequences

- Pets look and move exactly as before, and a change to one side can't break the other.
- `windows/person.hlsl` is compiled while building, like the shader of the animals ([0003](0003-compile-shaders-while-building.md)).
- Drawing a person takes about twice as long as drawing a pet: about 2.5 ms instead of 1 on the built-in graphics of a laptop. The renderer tells the shader how far each shape reaches (`Reach`), so that it can pass over most of them. Without that it would take more than 4 ms.
- A new person with Nezha's build is only a style. Other hair or clothes need new shapes.
- Everything that is drawn exists twice for people as well: once for the Mac and once for Windows.
- A new move needs a pose for animals and one for people.
