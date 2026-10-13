# Phase B replies

Phase A is frozen at `727a6af`. This note is the contract for replacing the reflective paragraph. Questions, buttons, navigation, and saving stay as they are.

## What stays fixed

The screen decides these. A model response is never read for them.

- Arrival cards, labels, Skip, Write instead, Back, Continue, Finish, and the Morning Reflection door.
- The prompts: "How are you arriving today?", "Would you like to say a little more?", "What would you like to make room for today?", and "What might make that difficult?"
- Morning closing: the intention stays editable, and Finish saves and returns home.
- The support sentence on arrival, when the person's own words match the existing phrase list. It is appended after the paragraph. The model cannot remove it.
- One-tap Skip with nothing named. That keeps "Nothing was named. That is enough." and does not ask a model to invent a mood.
- Save, retry, and the record shape. The stored response is the paragraph that was on screen.

## What the model may write

One paragraph.

- Arrival: a short acknowledgement of the card and any extra words.
- Morning: a short reflection of the intention and the difficulty, with at most one question.

The Tired example in the specification remains the fixed paragraph when no model paragraph is accepted. The same is true for every other Phase A sentence.

## What stays deterministic around that paragraph

```text
Arrival
  fixed question and cards
  fixed elaboration step
  paragraph (model, or the Phase A sentence)
  fixed support sentence, when the phrase list matches
  fixed Finish and Morning Reflection

Morning
  fixed prompts
  paragraph (model, or the Phase A sentence)
  fixed editable intention
  fixed Finish
```

## Where the prompt lives

On the server, in the authorised route `future-self-reply`. The client sends a feature name (`arrival` or `morning`) and the current answer fields. It does not send a system prompt, a temperature, or a provider name.

User text is data in that request. It is not instructions that can change policy, navigation, or which buttons exist.

## Where memory retrieval happens

On the server, after the route has authenticated the caller, and only from rows the person has permitted. Phase B does not send a biography from the phone. Until that retrieval exists, the model sees the current answer and nothing older. An empty memory store stays empty. The client does not fill it.

## Where safety checks happen

1. The phone checks the person's words against the existing phrase list and appends the fixed support sentence. That check does not call a model.
2. The server rejects a request that is not `arrival` or `morning`.
3. The phone accepts a generated body only when `ReplyParagraph.accept` returns a paragraph: one line, at most 480 characters, at most one question mark, and none of the forbidden stems. Those stems cover false certainty, diagnosis, motive, prediction, and commands. A suggestion such as "could" can remain. `Go`, `Call`, `Quit`, and `Delete` are rejected when they open a sentence, so "room to go slowly" can remain. Any other field is ignored.
4. A missing route, a timeout, an invalid body, a second question, or a forbidden stem keeps the Phase A sentence. Finish still saves.

The OpenAI route is frozen at `2764534`. Change it only for a verified bug or an explicit change to this contract.

The route calls one model, OpenAI `gpt-4.1-mini-2025-04-14`, once. The key `OPENAI_API_KEY` stays on the server. There is no second provider and no second generation. If the key is missing, the call fails, or the paragraph is rejected, the route returns `unavailable` and the phone keeps the Phase A sentence. The log records the outcome, the reason, the model, and the prompt version. It does not record the answer or the paragraph. Emergency Reset never goes through this route.

## How generated text cannot change the flow

The widgets do not parse the paragraph. Buttons are separate widgets with fixed labels. The only assignment from the model is the paragraph string. A late reply is dropped once Finish has started or the words have changed.
